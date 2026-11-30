#!/usr/bin/env python3
"""Image helpers for tool/web_check/site_shots.cjs (needs Pillow with WebP).

  site_img.py webp  IN.png OUT.webp [quality] [WxH]    encode (optionally resize)
  site_img.py jpg   IN.png OUT.jpg  [quality] [WxH]
  site_img.py end   IN.png DSF TOP_PAD BOTTOM_ZONE     last row (CSS px) holding content
  site_img.py diff  A.png B.png                        mean abs difference (0-255)
  site_img.py sane  IN.png                             exit 0 when the shot is a real screen
"""
import sys

from PIL import Image, ImageFilter, ImageStat


def _open(path):
    im = Image.open(path)
    return im.convert("RGB")


def _resize(im, size):
    if not size:
        return im
    w, h = (int(v) for v in size.lower().split("x"))
    if im.size == (w, h):
        return im
    return im.resize((w, h), Image.LANCZOS)


def cmd_webp(argv):
    src, dst = argv[0], argv[1]
    q = int(argv[2]) if len(argv) > 2 else 82
    im = _resize(_open(src), argv[3] if len(argv) > 3 else None)
    im.save(dst, "WEBP", quality=q, method=6)
    print(im.size[0], im.size[1])


def cmd_jpg(argv):
    src, dst = argv[0], argv[1]
    q = int(argv[2]) if len(argv) > 2 else 84
    im = _resize(_open(src), argv[3] if len(argv) > 3 else None)
    im.save(dst, "JPEG", quality=q, optimize=True, progressive=True)
    print(im.size[0], im.size[1])


def cmd_end(argv):
    """Last CSS row above the bottom zone that carries content.

    The page background is a slow gradient: it has almost no horizontal
    structure. Text, icons and card edges do. So the rows that matter are the
    ones whose horizontal gradient energy stands out from the background's.
    """
    src, dsf, top_pad, bottom_zone = argv[0], float(argv[1]), int(argv[2]), int(argv[3])
    im = _open(src).convert("L")
    w, h = im.size
    edges = im.filter(ImageFilter.FIND_EDGES).point(lambda v: 255 if v > 28 else 0)
    px = edges.load()
    last = 0
    limit = int(h - bottom_zone * dsf)
    for y in range(int(top_pad * dsf), limit):
        hits = 0
        for x in range(0, w, 2):
            if px[x, y]:
                hits += 1
        if hits >= 6:
            last = y
    print(int(last / dsf))


def cmd_diff(argv):
    """Mean absolute difference (0-255) between two screenshots, on a small grey copy."""
    a = _open(argv[0]).convert("L").resize((130, 280))
    b = _open(argv[1]).convert("L").resize((130, 280))
    pa, pb = a.load(), b.load()
    total = 0
    for y in range(280):
        for x in range(130):
            total += abs(pa[x, y] - pb[x, y])
    print(round(total / (130 * 280), 3))


def cmd_sane(argv):
    im = _open(argv[0])
    small = im.resize((96, 208))
    stat = ImageStat.Stat(small.convert("L"))
    # A splash or a blank canvas has almost no spread; a screen has plenty.
    sys.exit(0 if stat.stddev[0] > 14 else 1)


if __name__ == "__main__":
    cmds = {"webp": cmd_webp, "jpg": cmd_jpg, "end": cmd_end, "sane": cmd_sane, "diff": cmd_diff}
    if len(sys.argv) < 2 or sys.argv[1] not in cmds:
        sys.exit(__doc__)
    cmds[sys.argv[1]](sys.argv[2:])
