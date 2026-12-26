import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import '../utils/app_logger.dart';
import '../widgets/fajr_mark.dart';
import 'share_background.dart';
import 'share_painters.dart';
import 'share_palette.dart';
import 'share_photos.dart';
import 'share_style.dart';

/// Which part of a card to draw.
///
/// A still image draws [all]. A video draws the [background] once, moves it
/// slowly, and lays the [content] frames over it, so the type never swims.
enum ShareLayer { all, background, content }

/// What the content of a card needs to know about the card it sits on.
class ShareCardTheme {
  const ShareCardTheme({required this.style, required this.canvas});

  final ShareStyle style;
  final Size canvas;

  ShareInkColors get ink => style.colours;
  String get fontFamily => style.font.family;

  /// Short edge: sizes that should look the same on a story and a square
  /// scale off this.
  double get unit => math.min(canvas.width, canvas.height);
}

class ShareCardScope extends InheritedWidget {
  const ShareCardScope({super.key, required this.theme, required super.child});

  final ShareCardTheme theme;

  static ShareCardTheme of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ShareCardScope>();
    assert(scope != null, 'ShareCardScope missing above ${context.widget}');
    return scope!.theme;
  }

  @override
  bool updateShouldNotify(ShareCardScope old) =>
      old.theme.style != theme.style || old.theme.canvas != theme.canvas;
}

/// The room the body of a composed card has, in canvas pixels.
///
/// A body that can reflow (a list of azkar) sizes its type from this so it
/// fills the card's width, instead of being drawn large and shrunk whole into
/// a narrow column.
class ShareBodyArea extends InheritedWidget {
  const ShareBodyArea({super.key, required this.size, required super.child});

  final Size size;

  static Size? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShareBodyArea>()?.size;

  @override
  bool updateShouldNotify(ShareBodyArea old) => old.size != size;
}

/// The largest type size between [min] and [max] whose [measure]d height fits
/// in [height]. Below [min] the caller's `FittedBox` takes over.
double fitTypeSize({
  required double max,
  required double min,
  required double height,
  required double Function(double size) measure,
}) {
  if (!height.isFinite || measure(max) <= height) {
    return max;
  }
  if (measure(min) > height) {
    return min;
  }
  var lo = min;
  var hi = max;
  for (var i = 0; i < 10; i++) {
    final mid = (lo + hi) / 2;
    if (measure(mid) <= height) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return lo.floorToDouble();
}

/// The rectangle of the frosted panel in the framed layout.
Rect framedPanel(Size canvas, ShareRatio ratio) {
  final m = canvas.width > canvas.height ? 96.0 : 76.0;
  if (ratio == ShareRatio.story) {
    return Rect.fromLTRB(m, 150, canvas.width - m, canvas.height - 150);
  }
  return Rect.fromLTRB(m, m, canvas.width - m, canvas.height - m);
}

/// A card: its background, its scrim, and the content on top, at export size.
///
/// Draw it at [size] (default: the style's ratio) and let a `FittedBox` shrink
/// it for the screen; what is previewed is then exactly what is exported. With
/// [naturalHeight] only the width is fixed and the card grows with its content
/// (the month poster).
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.style,
    required this.child,
    this.size,
    this.naturalHeight = false,
    this.layer = ShareLayer.all,
  });

  /// A card laid out in one of the four [ShareLayout]s from a header, a body
  /// that shrinks to fit, and the mark.
  ShareCard.composed({
    Key? key,
    required ShareStyle style,
    Widget? header,
    required Widget body,
    String? footerSub,
    Widget? footer,
    Size? size,
    ShareLayer layer = ShareLayer.all,
  }) : this(
         key: key,
         style: style,
         size: size,
         layer: layer,
         child: _ComposedLayout(
           style: style,
           size: size ?? style.ratio.size,
           header: header,
           body: body,
           footer:
               footer ?? (style.showMark ? ShareFooter(sub: footerSub) : null),
         ),
       );

  final ShareStyle style;
  final Widget child;
  final Size? size;
  final bool naturalHeight;
  final ShareLayer layer;

  @override
  Widget build(BuildContext context) {
    final canvas = size ?? style.ratio.size;
    final theme = ShareCardTheme(style: style, canvas: canvas);
    final drawBackground = layer != ShareLayer.content;
    final drawContent = layer != ShareLayer.background;

    // The picture is the same whatever the phone's text size: a card drawn at
    // 1.3x would no longer be the card that was designed (or that fits).
    final media = (MediaQuery.maybeOf(context) ?? const MediaQueryData())
        .copyWith(textScaler: TextScaler.noScaling);

    final content = ShareCardScope(
      theme: theme,
      child: MediaQuery(
        data: media,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Theme(
            // A card looks the same whatever theme the app was in.
            data: ThemeData(
              extensions: <ThemeExtension<dynamic>>[AppTokens.light],
            ),
            child: DefaultTextStyle(
              style: TextStyle(color: theme.ink.text, fontFamily: 'Cairo'),
              child: child,
            ),
          ),
        ),
      ),
    );

    final background =
        drawBackground
            ? Positioned.fill(
              child: ShareBackgroundLayer(
                style: style,
                canvas: canvas,
                panel:
                    style.layout == ShareLayout.framed
                        ? framedPanel(canvas, style.ratio)
                        : null,
              ),
            )
            : null;

    final stack = Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        if (background != null) background,
        if (drawContent)
          naturalHeight ? content : Positioned.fill(child: content),
      ],
    );

    return SizedBox(
      width: canvas.width,
      height: naturalHeight ? null : canvas.height,
      child: stack,
    );
  }
}

/// The ground of a card: photograph with its scrim, colour, or pattern.
class ShareBackgroundLayer extends StatelessWidget {
  const ShareBackgroundLayer({
    super.key,
    required this.style,
    required this.canvas,
    this.panel,
  });

  final ShareStyle style;
  final Size canvas;

  /// The frosted panel to paint over the ground, in canvas coordinates.
  final Rect? panel;

  @override
  Widget build(BuildContext context) {
    final background = style.background;
    final layers = <Widget>[];

    switch (background.kind) {
      case ShareBackgroundKind.photo:
        final photo = background.photo;
        layers.add(_PhotoLayer(photo: photo, style: style));
        layers.add(
          Positioned.fill(
            child: CustomPaint(
              painter: ShareScrimPainter(
                layout: style.layout,
                colour: style.colours.veil,
                alpha: style.scrimAlpha,
              ),
            ),
          ),
        );
      case ShareBackgroundKind.simple:
        final simple = background.simple;
        layers.add(
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: simple?.gradient,
                color: simple == null ? ShareInkColors.dark.text : null,
              ),
            ),
          ),
        );
      case ShareBackgroundKind.pattern:
        if (background.pattern == SharePattern.classic) {
          layers.add(
            const Positioned.fill(
              child: CustomPaint(painter: ShareClassicPainter()),
            ),
          );
        } else {
          final colourway = ShareColorwayStyle.of(background.colorway!);
          layers.add(
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: colourway.gradient),
              ),
            ),
          );
          layers.add(
            Positioned.fill(
              child: CustomPaint(
                painter: SharePatternPainter(
                  pattern: background.pattern!,
                  stroke: colourway.stroke,
                  opacity: colourway.opacity,
                ),
              ),
            ),
          );
        }
    }

    final panelRect = panel;
    if (panelRect != null) {
      layers.add(
        Positioned.fromRect(
          rect: panelRect,
          child: _GlassPanel(style: style, photoStrength: style.scrimAlpha),
        ),
      );
    }

    return Stack(fit: StackFit.expand, children: layers);
  }
}

class _PhotoLayer extends StatelessWidget {
  const _PhotoLayer({required this.photo, required this.style});

  final SharePhoto? photo;
  final ShareStyle style;

  @override
  Widget build(BuildContext context) {
    final p = photo;
    if (p == null) {
      return ColoredBox(color: ShareInkColors.dark.text);
    }
    final alignment = Alignment(style.photoX, style.photoY);
    Widget image = Image(
      image: p.image,
      fit: BoxFit.cover,
      alignment: alignment,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, error, _) {
        AppLogger.warning('Share photograph ${p.code} did not load: $error');
        return ColoredBox(color: p.averageColour);
      },
    );
    var scale = style.photoZoom;
    if (style.blur > 0) {
      image = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: style.blur,
          sigmaY: style.blur,
          tileMode: TileMode.mirror,
        ),
        child: image,
      );
      // Hides the soft edge a blur leaves.
      scale = math.max(scale, 1.06);
    }
    if (scale != 1) {
      image = Transform.scale(scale: scale, alignment: alignment, child: image);
    }
    return ClipRect(
      child: ColoredBox(
        color: p.averageColour,
        child: SizedBox.expand(child: image),
      ),
    );
  }
}

/// The frosted card of the framed layout: the picture behind it blurred and
/// tinted, a hairline just inside the edge.
class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.style, required this.photoStrength});

  final ShareStyle style;
  final double photoStrength;

  @override
  Widget build(BuildContext context) {
    final ink = style.colours;
    final isPhoto = style.background.isPhoto;
    // Over a photograph the tint is the larger of the design's own and what
    // the legibility maths asked for, so the panel keeps contrast by itself.
    final tint =
        isPhoto
            ? ink.glass.withValues(
              alpha: math.max(ink.glass.a, math.min(0.9, photoStrength)),
            )
            : ink.glass;
    return ClipRRect(
      borderRadius: BorderRadius.circular(52),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(52),
            border: Border.all(color: ink.edge, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: ink.line, width: 1.5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Header, body and footer placed by [ShareLayout].
class _ComposedLayout extends StatelessWidget {
  const _ComposedLayout({
    required this.style,
    required this.size,
    required this.header,
    required this.body,
    required this.footer,
  });

  final ShareStyle style;
  final Size size;
  final Widget? header;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final ratio = style.ratio;
    final wide = size.width > size.height;
    final padX = wide ? 200.0 : 96.0;
    final padT = ratio == ShareRatio.story ? 168.0 : (wide ? 84.0 : 92.0);
    final padB = ratio == ShareRatio.story ? 176.0 : (wide ? 76.0 : 84.0);

    // The body is told how much room it has, so it can size its type to fill
    // the width; shrinking it whole is only the last resort.
    Widget fitted(Widget child) => LayoutBuilder(
      builder:
          (context, constraints) => ShareBodyArea(
            size: constraints.biggest,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: constraints.maxWidth, child: child),
            ),
          ),
    );

    switch (style.layout) {
      case ShareLayout.framed:
        final panel = framedPanel(size, ratio);
        return Stack(
          children: [
            Positioned.fromRect(
              rect: panel,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(70, 64, 70, 50),
                child: Column(
                  children: [
                    if (header != null) header!,
                    Expanded(child: Center(child: fitted(body))),
                    if (footer != null) footer!,
                  ],
                ),
              ),
            ),
          ],
        );
      case ShareLayout.bottom:
        return Padding(
          padding: EdgeInsets.fromLTRB(padX, padT, padX, padB),
          child: Column(
            children: [
              if (header != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: header,
                ),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: size.height * 0.56),
                    child: fitted(body),
                  ),
                ),
              ),
              const SizedBox(height: 34),
              if (footer != null) footer!,
            ],
          ),
        );
      case ShareLayout.minimal:
        return Padding(
          padding: EdgeInsets.fromLTRB(padX, padT, padX, padB),
          child: Column(
            children: [
              Expanded(child: Center(child: fitted(body))),
              if (footer != null) footer!,
            ],
          ),
        );
      case ShareLayout.centred:
        return Padding(
          padding: EdgeInsets.fromLTRB(padX, padT, padX, padB),
          child: Column(
            children: [
              if (header != null) header!,
              Expanded(child: Center(child: fitted(body))),
              if (footer != null) footer!,
            ],
          ),
        );
    }
  }
}

// ---------------------------------------------------------------- pieces

/// The pill at the head of a card: a title and, optionally, a second part.
class ShareChip extends StatelessWidget {
  const ShareChip(this.title, {super.key, this.sub});

  final String title;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final t = ShareCardScope.of(context);
    final ink = t.ink;
    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 8),
      decoration: BoxDecoration(
        color: ink.chip,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ink.accent, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'ReemKufi',
                fontSize: 40,
                height: 1.5,
                color: ink.accent,
              ),
            ),
          ),
          if (sub != null && sub!.isNotEmpty) ...[
            const SizedBox(width: 18),
            Container(
              padding: const EdgeInsetsDirectional.only(start: 18),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: ink.line, width: 1.5),
                ),
              ),
              child: Text(
                sub!,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 26,
                  color: ink.muted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A hairline, an eight-point star, a hairline.
class ShareOrnament extends StatelessWidget {
  const ShareOrnament({super.key, this.width = 300});

  final double width;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    Widget line(bool fade) => Expanded(
      child: Container(
        height: 1.5,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors:
                fade
                    ? [ink.accent.withValues(alpha: 0), ink.accent]
                    : [ink.accent, ink.accent.withValues(alpha: 0)],
          ),
        ),
      ),
    );
    return SizedBox(
      width: width,
      child: Row(
        children: [
          line(true),
          const SizedBox(width: 16),
          CustomPaint(
            size: const Size(22, 22),
            painter: _StarPainter(ink.accent),
          ),
          const SizedBox(width: 16),
          line(false),
        ],
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  const _StarPainter(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      eightPointStar(size.center(Offset.zero), size.width * 0.43),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.colour != colour;
}

/// The line under a card's text: `سورة الشرح · ٥–٦`, or a hadith source.
class ShareSourceLine extends StatelessWidget {
  const ShareSourceLine(this.text, {super.key, this.size = 27});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: size,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.4,
        color: ink.muted,
      ),
    );
  }
}

/// The pill that says how many times: `×١٠٠ مرة`.
class ShareCountBadge extends StatelessWidget {
  const ShareCountBadge({
    super.key,
    required this.number,
    required this.unit,
    this.size = 34,
  });

  final String number;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.9,
        vertical: size * 0.1,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ink.accent, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            number,
            style: TextStyle(
              fontFamily: 'ReemKufi',
              fontSize: size * 1.5,
              height: 1.3,
              color: ink.accent,
            ),
          ),
          SizedBox(width: size * 0.5),
          Text(
            unit,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: size,
              color: ink.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The mark and the name, at the foot of every card.
class ShareFooter extends StatelessWidget {
  const ShareFooter({super.key, this.sub});

  final String? sub;

  @override
  Widget build(BuildContext context) {
    final ink = ShareCardScope.of(context).ink;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FajrMark(size: 46, book: ink.text, sun: ink.accent),
            const SizedBox(width: 14),
            Text(
              'فجر المسلم',
              style: TextStyle(
                fontFamily: 'ReemKufi',
                fontSize: 36,
                height: 1,
                color: ink.text,
              ),
            ),
            if (sub != null && sub!.isNotEmpty) ...[
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsetsDirectional.only(start: 14),
                decoration: BoxDecoration(
                  border: BorderDirectional(
                    start: BorderSide(color: ink.line, width: 1.5),
                  ),
                ),
                child: Text(
                  sub!,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 26,
                    height: 1,
                    color: ink.muted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
