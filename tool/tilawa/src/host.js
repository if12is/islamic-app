// Runs inside the app's WebView and talks to Dart over the `TilawaChannel`
// JavaScript channel. Everything the page sends is one JSON string:
//   {t: 'progress'|'ready'|'listening'|'level'|'position'|'checker'|'done'|'error', ...}
// Dart calls the functions on `window.host`.
import { createTilawa } from "@tilawa/core/web";
import { MicrophoneError, SessionEndedError } from "@tilawa/core";

const post = (message) => {
  try {
    TilawaChannel.postMessage(JSON.stringify(message));
  } catch (_) {
    /* the page outlived the app's channel; nothing to tell */
  }
};

const fail = (stage, e) =>
  post({ t: "error", stage, name: (e && e.name) || "Error", message: String((e && e.message) || e) });

let tilawa = null;
let session = null;
let mic = null;
let unsubscribe = null;

// Models are already on disk behind the local mirror, so the Cache API would
// only hold a second copy.
const memoryStorage = () => ({
  get: async () => null,
  put: async () => {},
  delete: async () => {},
  keys: async () => [],
});

// Measured on the v3 lite model with 138 takes, 104 minutes: Alafasy, Husary's
// teaching Mushaf and a low-quality Minshawy, clean, noisy and cut to a
// phone's band, 90 of them with a word left out, swapped or a verse skipped.
// No false warning on any correct take, 74 of the 90 caught, and shown about
// two seconds after the slip. The first generation's lite model caught the same
// 74 but took twelve seconds (its full model caught 82, as slowly); waiting a
// fixed delay, or a 0.75 floor, catches 65 to 69. Pronunciation Mode stays off:
// it flagged 11 of 12 clean takes by professional reciters.
const POLICY = { confirm: { after: "next-word" }, minConfidence: 0.6 };

// ---------------------------------------------------------------------------
// Listening, made light enough for a mid-range phone.
//
// `tilawa.listen()` does the same job, but on a phone it spends the page's one
// thread on things that have nothing to do with recognising a word:
//   * the audio worklet posted every 128-frame block to the page (about 375 a
//     second at 48 kHz), and each one went through the resampler and queued
//     its own call into the engine;
//   * the resampler, a windowed-sinc filter, called Math.sin and Math.cos for
//     every tap of every output sample: roughly three million trigonometric
//     calls for each second of speech, on the thread that also runs the model.
// That thread falling behind is the freeze. Here the worklet hands over about
// 43 ms at a time, and the filter's weights are worked out once.
// ---------------------------------------------------------------------------

/** The library's resampler (same filter, same output), with a weight table. */
class FastResampler {
  constructor(from, to) {
    this.from = from;
    this.to = to;
    this.ratio = from / to;
    this.cutoff = Math.min(1, to / from) * 0.95;
    this.taps = Math.ceil(16 / this.cutoff);
    this.history = new Float32Array(0);
    this.pos = 0;
    if (from === to) return;
    const n = 2 * this.taps;
    const phases = 1024;
    this.phases = phases;
    this.table = new Float32Array((phases + 1) * n);
    this.norm = new Float32Array(phases + 1);
    for (let ph = 0; ph <= phases; ph++) {
      const f = ph / phases;
      let norm = 0;
      for (let j = 0; j < n; j++) {
        const d = j - this.taps + 1 - f;
        const x = d * this.cutoff;
        const w = 0.5 + 0.5 * Math.cos((Math.PI * d) / (this.taps + 1));
        const h = (x === 0 ? 1 : Math.sin(Math.PI * x) / (Math.PI * x)) * w;
        this.table[ph * n + j] = h;
        norm += h;
      }
      this.norm[ph] = norm;
    }
  }

  push(input) {
    if (this.from === this.to) return input;
    const { taps, ratio, phases, table, norm } = this;
    const n = 2 * taps;
    const kept = this.history.length;
    const buf = new Float32Array(kept + input.length);
    buf.set(this.history);
    buf.set(input, kept);
    const out = new Float32Array(Math.max(0, Math.ceil((buf.length - taps - this.pos) / ratio)));
    let count = 0;
    for (; this.pos + taps < buf.length; this.pos += ratio) {
      const c = Math.floor(this.pos);
      const scaled = (this.pos - c) * phases;
      const ph = Math.floor(scaled);
      const a = scaled - ph;
      const b = 1 - a;
      const row0 = ph * n;
      const row1 = row0 + n;
      const first = c - taps + 1;
      let s = 0;
      for (let j = 0; j < n; j++) {
        const k = first + j;
        if (k >= 0) s += buf[k] * (table[row0 + j] * b + table[row1 + j] * a);
      }
      out[count++] = s / (norm[ph] * b + norm[ph + 1] * a);
    }
    const keep = Math.max(0, Math.floor(this.pos) - taps);
    this.history = buf.slice(keep);
    this.pos -= keep;
    return count === out.length ? out : out.subarray(0, count);
  }
}

// Hands the page about 43 ms of audio per message instead of 2.7 ms.
const WORKLET = `registerProcessor("tilawa-tap", class extends AudioWorkletProcessor {
  constructor() { super(); this.block = new Float32Array(2048); this.n = 0; }
  process(inputs) {
    const c = inputs[0] && inputs[0][0];
    if (c) {
      for (let i = 0; i < c.length; i++) {
        this.block[this.n++] = c[i];
        if (this.n === this.block.length) { this.port.postMessage(this.block.slice(0)); this.n = 0; }
      }
    }
    return true;
  }
});`;

const microphoneError = (e) => {
  const name = e instanceof Error ? e.name : "";
  const message = e instanceof Error ? e.message : String(e);
  if (name === "NotAllowedError" || name === "PermissionDeniedError") return new MicrophoneError("denied", message, { cause: e });
  if (name === "SecurityError") return new MicrophoneError(globalThis.isSecureContext === false ? "insecure-context" : "denied", message, { cause: e });
  return new MicrophoneError("unavailable", message, { cause: e });
};

/** Microphone to session; resolves to `{ stop() }` like `tilawa.listen`. */
async function listen(session, { onLevel }) {
  const devices = navigator.mediaDevices;
  if (!devices || !devices.getUserMedia) {
    throw new MicrophoneError("unavailable", "No microphone API in this environment");
  }
  let stream;
  let ctx;
  try {
    stream = await devices.getUserMedia({
      audio: { channelCount: 1, echoCancellation: false, noiseSuppression: false, autoGainControl: false },
    });
    ctx = new AudioContext();
    if (ctx.state === "suspended") await ctx.resume().catch(() => {});
    const url = URL.createObjectURL(new Blob([WORKLET], { type: "application/javascript" }));
    await ctx.audioWorklet.addModule(url);
    URL.revokeObjectURL(url);
  } catch (e) {
    if (stream) stream.getTracks().forEach((t) => t.stop());
    if (ctx) await ctx.close().catch(() => {});
    throw e instanceof MicrophoneError ? e : microphoneError(e);
  }

  const source = ctx.createMediaStreamSource(stream);
  const tap = new AudioWorkletNode(ctx, "tilawa-tap");
  const resampler = new FastResampler(ctx.sampleRate, 16000);
  let pending = Promise.resolve();
  tap.port.onmessage = (ev) => {
    const raw = ev.data;
    let acc = 0;
    for (let i = 0; i < raw.length; i++) acc += raw[i] * raw[i];
    onLevel(10 * Math.log10(acc / raw.length + 1e-12));
    const pcm = resampler.push(raw);
    if (!pcm.length) return;
    pending = session.pushAudio(pcm, 16000).then(
      () => {},
      (e) => {
        if (!(e instanceof SessionEndedError)) console.error("audio push failed", e);
      },
    );
  };
  source.connect(tap);
  // A worklet is only pulled when it reaches the destination; a muted gain keeps it silent.
  const mute = ctx.createGain();
  mute.gain.value = 0;
  tap.connect(mute).connect(ctx.destination);

  let stopping = null;
  return {
    stop() {
      stopping ??= (async () => {
        tap.port.onmessage = null;
        stream.getTracks().forEach((t) => t.stop());
        await ctx.close().catch(() => {});
        await pending;
        return session.state === "disposed" ? [] : session.end();
      })();
      return stopping;
    },
  };
}

const slimWord = (w) => (w ? { s: w.surah, a: w.ayah, w: w.word } : null);

const onEvent = (e) => {
  if (e.type === "position") {
    post({
      t: "position",
      state: e.state,
      expected: slimWord(e.expected),
      // Words shown as recited that the tracker has taken back: the reciter
      // turned out to be somewhere else in the passage.
      withdrawn: (e.withdrawn || []).map(slimWord),
      observed: e.observed.slice(0, 1).map((o) => ({
        word: slimWord(o.word),
        // The words the engine currently believes were recited, first to last.
        span: { start: slimWord(o.span.start), end: slimWord(o.span.end) },
        confidence: o.confidence,
      })),
    });
  } else if (e.type === "checker") {
    post({
      t: "checker",
      id: e.id,
      state: e.state,
      errorClass: e.errorClass,
      location: slimWord(e.location),
      confidence: e.confidence,
      // An omission the reciter has already read on past: shown at once as a
      // word still owed, and taken down if they go back for it.
      due: e.due === true,
    });
  }
};

window.host = {
  /**
   * Warm the model. `assetBase` is the app's local mirror of
   * https://tilawa.dev/v1/ (the Dart side downloaded it beforehand); when it
   * is given nothing is cached a second time in the WebView.
   * `tier` is "auto" | "full" | "lite".
   */
  async load(tier, assetBase) {
    try {
      tilawa = await createTilawa({
        tier: tier || "auto",
        ...(assetBase ? { assetBase, storage: memoryStorage() } : {}),
        threads: 1,
        // The CPU only. The library tries WebGPU first, and a WebView that
        // offers it then runs the model on the same GPU that draws the app:
        // the interface stops while a window is being computed, and on a phone
        // short of graphics memory the whole app goes with it.
        providers: ["wasm"],
        // The library reports anonymous usage counts to its authors unless
        // told not to. The app promises that nothing leaves the phone.
        telemetry: false,
        // Only Pronunciation Mode uses the word verifier, and it is not on.
        wordVerifier: false,
        onProgress: (p) => post({ t: "progress", stage: p.stage, fraction: p.fraction, fromCache: p.fromCache }),
      });
      post({ t: "ready", tier: tilawa.model.tier, backend: tilawa.model.backend });
    } catch (e) {
      fail("load", e);
    }
  },

  /**
   * `passage` is null for free recitation, or {surah, fromAyah, toAyah} for a
   * known passage.
   */
  async start(passage) {
    try {
      await this.stop(true);
      session = passage
        ? tilawa.startMemorization(passage, POLICY)
        : tilawa.startFreeRecitation(POLICY);
      unsubscribe = session.subscribe(onEvent);
      // Level and lag, ten times a second at most (the engine calls back every
      // 20 ms and every message crosses the JavaScript channel). Lag is how far
      // behind real time the engine is: wall-clock since listening began minus
      // the audio it has been fed. A phone that cannot keep up shows it here.
      const live = session;
      let startedAt = 0;
      let lastPost = 0;
      const options = {
        onLevel: (db) => {
          const now = performance.now();
          if (!startedAt) startedAt = now;
          if (now - lastPost < 100) return;
          lastPost = now;
          post({ t: "level", db, lagMs: Math.max(0, Math.round(now - startedAt - live.now())) });
        },
      };
      mic = await listen(session, options);
      post({ t: "listening" });
    } catch (e) {
      fail("microphone", e);
    }
  },

  /** Closes the microphone, then the session, and reports the confirmed mistakes. */
  async stop(silent) {
    const current = session;
    try {
      if (mic) await mic.stop();
    } catch (e) {
      if (!silent) fail("stop", e);
    }
    mic = null;
    if (unsubscribe) unsubscribe();
    unsubscribe = null;
    session = null;
    if (!current) return;
    const mistakes = current.mistakes().map((m) => ({
      id: m.id,
      errorClass: m.errorClass,
      location: slimWord(m.location),
    }));
    try {
      current.dispose();
    } catch (_) {}
    if (!silent) post({ t: "done", mistakes });
  },

  async dispose() {
    await this.stop(true);
    if (tilawa) await tilawa.dispose();
    tilawa = null;
  },
};

post({ t: "booted" });
