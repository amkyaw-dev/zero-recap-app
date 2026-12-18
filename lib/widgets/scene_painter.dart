import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

Future<ui.Image?> loadUiImage(String? path) async {
  if (path == null || path.isEmpty) return null;
  try {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  } catch (_) {
    return null;
  }
}

TextStyle _sceneStyle({
  required String family,
  required double size,
  required Color color,
  bool shadow = false,
  bool bold = false,
}) {
  return TextStyle(
    fontFamily: fontFamily(family),
    fontFamilyFallback: const ['NotoSansMyanmar', 'InstrumentSans'],
    fontSize: size,
    height: 1.18,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
    color: color,
    shadows: shadow
        ? [
            Shadow(
              color: Colors.black.withOpacity(0.55),
              blurRadius: size * 0.12,
              offset: Offset(0, size * 0.04),
            ),
          ]
        : null,
  );
}

class ScenePainter extends CustomPainter {
  final Scene scene;
  final SceneStyle style;
  final ImageStyle imageStyle;
  final double localT;
  final int sceneIndex;
  final int sceneCount;
  final String? subtitleText;
  final ui.Image? image;
  final bool showChrome;

  ScenePainter({
    required this.scene,
    required this.style,
    required this.imageStyle,
    required this.localT,
    required this.sceneIndex,
    required this.sceneCount,
    this.subtitleText,
    this.image,
    this.showChrome = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final look = lookFor(scene.look);
    final rect = Offset.zero & size;
    final scaleUnit = size.width / 1280.0;

    // Background gradient.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [look.bg1, look.bg2],
        ).createShader(rect),
    );

    // Transition-in animation (first 0.65s of the scene).
    final t = (localT / 0.65).clamp(0.0, 1.0);
    final eased = Curves.easeOutCubic.transform(t);
    var opacity = 1.0;
    var dx = 0.0;
    var dy = 0.0;
    var scale = 1.0;
    var wipe = 1.0;
    var flash = 0.0;
    switch (scene.transition) {
      case 'fade':
        opacity = t;
        break;
      case 'slide':
        dx = (1 - eased) * size.width * 0.35;
        break;
      case 'zoom':
        scale = 1 + (1 - eased) * 0.12;
        break;
      case 'wipe':
        wipe = eased;
        break;
      case 'rise':
        dy = (1 - eased) * size.height * 0.25;
        opacity = t;
        break;
      case 'flash':
        flash = 1 - t;
        break;
      case 'push':
        dx = (1 - eased) * size.width * 0.5;
        break;
      case 'cut':
      default:
        break;
    }

    canvas.save();
    if (wipe < 1) {
      canvas.clipRect(Rect.fromLTWH(0, 0, size.width * wipe, size.height));
    }
    if (opacity < 1) {
      canvas.saveLayer(
          rect, Paint()..color = Colors.white.withOpacity(opacity));
    }
    canvas.save();
    canvas.translate(size.width / 2 + dx, size.height / 2 + dy);
    canvas.scale(scale);
    canvas.translate(-size.width / 2, -size.height / 2);

    // Ambient accent rings.
    final ringCenter = Offset(size.width * 0.72, size.height * 0.42);
    final ringRadius = size.shortestSide * 0.30;
    canvas.drawCircle(
      ringCenter,
      ringRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, size.shortestSide * 0.005)
        ..color = look.accent.withOpacity(0.30),
    );
    canvas.drawCircle(
      ringCenter,
      size.shortestSide * 0.035,
      Paint()..color = look.accent,
    );
    canvas.drawCircle(
      ringCenter,
      ringRadius * 0.55,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, size.shortestSide * 0.003)
        ..color = look.accent.withOpacity(0.14),
    );

    // Optional scene image.
    if (image != null) {
      _paintImage(canvas, size, image!);
    }

    // Background tint layer (style.background + opacity).
    canvas.drawRect(
      rect,
      Paint()
        ..color = style.background
            .withOpacity((style.backgroundOpacity * 0.55).clamp(0.0, 0.85)),
    );

    // Title.
    final title = scene.title.trim();
    if (title.isNotEmpty) {
      final titleSize =
          (style.titleSize * scaleUnit).clamp(18.0, size.width * 0.11);
      final tp = TextPainter(
        text: TextSpan(
          text: title,
          style: _sceneStyle(
            family: style.titleFont,
            size: titleSize,
            color: style.titleColor,
            shadow: style.titleShadow,
            bold: true,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 3,
        ellipsis: '…',
      )..layout(maxWidth: size.width * 0.80);
      tp.paint(
        canvas,
        Offset((size.width - tp.width) / 2, size.height * 0.31),
      );
    }

    // Caption / live subtitle card.
    final cardText = (subtitleText ?? scene.caption).trim();
    if (cardText.isNotEmpty) {
      final subSize =
          (style.subtitleSize * scaleUnit).clamp(13.0, size.width * 0.045);
      final tp = TextPainter(
        text: TextSpan(
          text: cardText,
          style: _sceneStyle(
            family: style.subtitleFont,
            size: subSize,
            color: style.subtitleColor,
            shadow: style.subtitleShadow,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 3,
        ellipsis: '…',
      )..layout(maxWidth: size.width * 0.56);
      final pad = size.width * 0.022;
      final cardRect = Rect.fromLTWH(
        size.width * 0.06,
        size.height * 0.66 - pad,
        tp.width + pad * 2 + size.width * 0.012,
        tp.height + pad * 2,
      );
      final rr = RRect.fromRectAndRadius(
          cardRect, Radius.circular(size.width * 0.012));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = style.background
              .withOpacity((style.backgroundOpacity + 0.1).clamp(0.0, 0.95)),
      );
      if (style.borderWidth > 0) {
        canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = style.borderWidth * scaleUnit
            ..color = style.borderColor,
        );
      }
      canvas.drawRect(
        Rect.fromLTWH(
            cardRect.left, cardRect.top, size.width * 0.004, cardRect.height),
        Paint()..color = look.accent,
      );
      tp.paint(
        canvas,
        Offset(cardRect.left + pad + size.width * 0.008, cardRect.top + pad),
      );
    }

    canvas.restore(); // transform
    if (opacity < 1) canvas.restore(); // layer

    // Flash overlay.
    if (flash > 0.01) {
      canvas.drawRect(
          rect, Paint()..color = Colors.white.withOpacity(flash * 0.6));
    }

    // Chrome: badges + progress.
    if (showChrome) {
      _paintBadge(canvas, size, 'ZERO RECAP', look.accent,
          Offset(size.width * 0.035, size.height * 0.055), false);
      _paintBadge(
        canvas,
        size,
        'SCENE ${sceneIndex.toString().padLeft(2, '0')} / ${sceneCount.toString().padLeft(2, '0')}',
        look.text.withOpacity(0.75),
        Offset(size.width * 0.965, size.height * 0.055),
        true,
      );
      // Progress bar.
      final barY = size.height * 0.92;
      final barLeft = size.width * 0.06;
      final barWidth = size.width * 0.88;
      final barPaint = Paint()
        ..color = look.text.withOpacity(0.18)
        ..strokeWidth = math.max(2.0, size.height * 0.006)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(barLeft, barY), Offset(barLeft + barWidth, barY), barPaint);
      final progress =
          scene.duration <= 0 ? 0.0 : (localT / scene.duration).clamp(0.0, 1.0);
      canvas.drawLine(
        Offset(barLeft, barY),
        Offset(barLeft + barWidth * progress, barY),
        Paint()
          ..color = look.accent
          ..strokeWidth = math.max(2.0, size.height * 0.006)
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore(); // wipe clip
  }

  void _paintImage(Canvas canvas, Size size, ui.Image image) {
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    Rect dst;
    var radius = 0.0;
    switch (imageStyle.frame) {
      case 'inset':
        dst = Rect.fromLTWH(
          size.width * 0.12,
          size.height * 0.12,
          size.width * 0.76,
          size.height * 0.76,
        );
        radius = size.width * 0.018;
        break;
      case 'full':
      case 'none':
      default:
        dst = Offset.zero & size;
        break;
    }
    // Cover-fit crop.
    final dstAspect = dst.width / dst.height;
    final imgAspect = image.width / image.height;
    Rect cropSrc = src;
    if (imgAspect > dstAspect) {
      final w = image.height * dstAspect;
      cropSrc =
          Rect.fromLTWH((image.width - w) / 2, 0, w, image.height.toDouble());
    } else {
      final h = image.width / dstAspect;
      cropSrc =
          Rect.fromLTWH(0, (image.height - h) / 2, image.width.toDouble(), h);
    }

    canvas.save();
    final rrect = RRect.fromRectAndRadius(dst, Radius.circular(radius));
    canvas.clipRRect(rrect);
    if (imageStyle.shadow > 0.01) {
      canvas.drawRRect(
        rrect.shift(Offset(0, size.height * 0.012)),
        Paint()
          ..color = Colors.black.withOpacity(imageStyle.shadow * 0.6)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.02),
      );
    }
    canvas.drawImageRect(
      image,
      cropSrc,
      dst,
      Paint()
        ..color = Colors.white.withOpacity(imageStyle.opacity.clamp(0.05, 1.0)),
    );
    canvas.restore();

    if (imageStyle.borderWidth > 0) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth =
              imageStyle.borderWidth * (size.width / 1280).clamp(0.6, 2.5)
          ..color = imageStyle.borderColor,
      );
    }
  }

  void _paintBadge(
    Canvas canvas,
    Size size,
    String text,
    Color color,
    Offset anchor,
    bool alignRight,
  ) {
    final fontSize = (size.width * 0.011).clamp(8.0, 16.0);
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'PlexMono',
          fontFamilyFallback: const ['NotoSansMyanmar'],
          fontSize: fontSize,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final x = alignRight ? anchor.dx - tp.width : anchor.dx;
    if (!alignRight) {
      canvas.drawRect(
        Rect.fromLTWH(anchor.dx, anchor.dy + 1, fontSize * 0.5, fontSize * 0.5),
        Paint()..color = color,
      );
    }
    tp.paint(
        canvas, Offset(alignRight ? x : anchor.dx + fontSize * 1.1, anchor.dy));
  }

  @override
  bool shouldRepaint(covariant ScenePainter oldDelegate) => true;
}

class SceneStage extends StatelessWidget {
  final Scene? scene;
  final SceneStyle style;
  final ImageStyle imageStyle;
  final double localT;
  final int sceneIndex;
  final int sceneCount;
  final String? subtitleText;
  final ui.Image? image;
  final bool showChrome;
  final double aspectRatio;

  const SceneStage({
    super.key,
    required this.scene,
    required this.style,
    required this.imageStyle,
    required this.localT,
    required this.sceneIndex,
    required this.sceneCount,
    this.subtitleText,
    this.image,
    this.showChrome = true,
    this.aspectRatio = 16 / 9,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: scene == null
            ? Container(
                color: AppColors.ink,
                alignment: Alignment.center,
                child: const Text(
                  '0 / 0',
                  style: TextStyle(
                      fontFamily: 'PlexMono', color: AppColors.textFaint),
                ),
              )
            : CustomPaint(
                painter: ScenePainter(
                  scene: scene!,
                  style: style,
                  imageStyle: imageStyle,
                  localT: localT,
                  sceneIndex: sceneIndex,
                  sceneCount: sceneCount,
                  subtitleText: subtitleText,
                  image: image,
                  showChrome: showChrome,
                ),
              ),
      ),
    );
  }
}
