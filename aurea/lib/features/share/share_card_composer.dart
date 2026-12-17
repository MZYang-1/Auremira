import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Card, Orientation;

import '../../core/text/line_breaker.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_type.dart';
import '../../domain/models/card.dart';
import '../../domain/models/card_copy.dart';
import '../../domain/models/draw.dart';
import '../../domain/models/enums.dart';
import '../reading/card_art.dart';

/// 分享卡片合成器（前端详细设计 §12 / 设计规范 §8）。
///
/// 纯 Flutter Canvas 离屏绘制，`PictureRecorder` 输出 **2160×3840**（9:16），
/// 逻辑画布 720×1280、`canvas.scale(3)`。
///
/// 关键约束：
/// - **字节输入**：舞台快照是 `Uint8List`，不走 `RepaintBoundary.toImage`
///   （平台视图抓不到）。快照失败 → 回退到灵物静态主视觉（本实现用程序化
///   柔和光晕占位，素材入包后替换为静帧 WebP）。
/// - **断行共用**：主文案走 [LineBreaker]，与阅读页完全同一套（§8.6）。
/// - **超长降级**：≤5 行 28pt；6 行降 26pt/38；>6 行截断 + 省略号并记录
///   `copy_overflow`（内容缺陷，设计 §8）。
/// - **安全区**：所有文字落在逻辑 y ∈ [100, 1150]，避开 IG Story 上下 UI。
class ShareCardComposer {
  ShareCardComposer({
    Future<ui.Image> Function(Uint8List bytes)? imageDecoder,
    this.scale = 3,
    this.onCopyOverflow,
  }) : _imageDecoder = imageDecoder ?? _defaultDecoder;

  static const int outputWidth = 2160;
  static const int outputHeight = 3840;
  static const double logicalWidth = 720;
  static const double logicalHeight = 1280;

  /// 主文案版式（设计规范 §8）
  static const double copyTop = 706;
  static const double copyMaxWidth = 560;
  static const double copyLeft = 80;
  static const int copyMaxLines = 5;

  final Future<ui.Image> Function(Uint8List bytes) _imageDecoder;
  final double scale;

  /// >6 行截断时的回调（内容为缺陷，测试与遥测可据此断言）。
  /// 参数为原始行数。
  final void Function(int lineCount)? onCopyOverflow;

  /// 合成一张卡片，返回 PNG 字节。
  ///
  /// [snapshot] 为舞台 `captureSnapshot(2160, 3840)` 的结果；传 null 或
  /// 解码失败时走灵物占位，不抛错。只有连占位都画不出来（Canvas 本身失败）
  /// 才抛出 [ShareCardException]，由 UI 提示"无法生成卡片"。
  Future<Uint8List> compose({
    required Card card,
    required CardCopy copy,
    required Draw draw,
    required Uint8List? snapshot,
    required String dateLabel,
    String? objectName,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);

    try {
      _drawBackground(canvas);
      await _drawObject(canvas, snapshot);

      final orientation = draw.orientation;
      final accent = orientation == Orientation.shadow
          ? AureaColors.accentShadow
          : AureaColors.accentUpright;

      // 牌面 260×390，中心 x=360，顶 y=174（设计规范 §8）
      const cardRect = Rect.fromLTWH(250, 174, 260, 390);
      _drawCard(canvas, cardRect, card, orientation, accent);

      _drawCenteredText(
        canvas,
        orientation.label,
        centerY: 596,
        style: AureaType.micro.copyWith(color: accent),
      );
      _drawCenteredText(
        canvas,
        card.name.toUpperCase(),
        centerY: 620,
        style: AureaType.display.copyWith(
          fontFamily: AureaType.serif,
          fontSize: 36,
          height: 44 / 36,
          letterSpacing: 1.2,
        ),
      );
      // 金线 80×1，60%
      canvas.drawRect(
        const Rect.fromLTWH(320, 678, 80, 1),
        Paint()..color = AureaColors.goldCore.withValues(alpha: 0.6),
      );

      _drawCopy(canvas, copy.text);

      // 分隔线 48×1，40%
      canvas.drawRect(
        const Rect.fromLTWH(336, 1090, 48, 1),
        Paint()..color = AureaColors.goldCore.withValues(alpha: 0.4),
      );
      _drawCenteredText(
        canvas,
        dateLabel,
        centerY: 1110,
        style: AureaType.caption,
      );
      _drawWordmark(canvas);

      final picture = recorder.endRecording();
      ui.Image? image;
      try {
        image = await picture.toImage(outputWidth, outputHeight);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          throw const ShareCardException('PNG 编码失败');
        }
        return byteData.buffer.asUint8List();
      } finally {
        image?.dispose();
        picture.dispose();
      }
    } on ShareCardException {
      rethrow;
    } catch (e) {
      throw ShareCardException('卡片合成失败：$e');
    }
  }

  void _drawBackground(Canvas canvas) {
    // 径向渐变 #0B0B0E 中心 → #030304 边缘（设计规范 §8）
    final rect = const Rect.fromLTWH(0, 0, logicalWidth, logicalHeight);
    final center = Offset(logicalWidth / 2, logicalHeight * 0.42);
    final radius = logicalHeight * 0.78;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(
            (center.dx / logicalWidth) * 2 - 1,
            (center.dy / logicalHeight) * 2 - 1,
          ),
          radius: radius / logicalHeight,
          colors: const [Color(0xFF0B0B0E), Color(0xFF030304)],
        ).createShader(rect),
    );
    // 四角暗角：再叠一层由中心透明的黑色渐变
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.16),
          radius: 0.85,
          colors: const [Color(0x00000000), Color(0x99000000)],
        ).createShader(rect),
    );
  }

  Future<void> _drawObject(Canvas canvas, Uint8List? snapshot) async {
    ui.Image? objectImage;
    if (snapshot != null && snapshot.isNotEmpty) {
      try {
        objectImage = await _imageDecoder(snapshot);
      } catch (_) {
        objectImage = null; // 快照失败 → 回退占位
      }
    }

    if (objectImage != null) {
      try {
        // 全幅居中、垂直中心偏上 40%，加色混合、透明度 0.9
        final src = objectImage;
        final scaleX = logicalWidth / src.width;
        final scaleY = logicalHeight / src.height;
        canvas.save();
        canvas.translate(0, -logicalHeight * 0.1);
        canvas.scale(scaleX, scaleY);
        canvas.drawImage(
          src,
          Offset.zero,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xE6FFFFFF),
        );
        canvas.restore();
      } finally {
        objectImage.dispose();
      }
      return;
    }

    // 灵物静态主视觉未入包的占位：柔和光晕，保证版式与明度关系可验证
    final glow = RadialGradient(
      center: const Alignment(0, -0.16),
      radius: 0.42,
      colors: const [
        Color(0x40E6C27A),
        Color(0x0A9A7B3F),
        Color(0x00000000),
      ],
    ).createShader(
      const Rect.fromLTWH(0, 0, logicalWidth, logicalHeight),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, logicalWidth, logicalHeight),
      Paint()..shader = glow,
    );
  }

  void _drawCard(
    Canvas canvas,
    Rect rect,
    Card card,
    Orientation orientation,
    Color accent,
  ) {
    // 圆角 16 + 1pt 描边 30%
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(16));
    canvas.save();
    canvas.clipRRect(rrect);
    // 程序化牌面几何（与阅读页共用）
    paintCardArt(
      canvas,
      rect,
      category: card.category,
      shadow: orientation == Orientation.shadow,
      accent: accent,
    );
    canvas.restore();
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = accent.withValues(alpha: 0.3)
        ..strokeWidth = 1,
    );
  }

  /// 断行 ≤5 行正常，6 行降字号，>6 行截断并上报 copy_overflow。
  void _drawCopy(Canvas canvas, String text) {
    var fontSize = 28.0;
    var height = 40.0;
    var style = _copyStyle(fontSize, height);
    var lines = LineBreaker(style: style, maxWidth: copyMaxWidth).breakLines(text);

    if (lines.length == 6) {
      fontSize = 26;
      height = 38;
      style = _copyStyle(fontSize, height);
      lines = LineBreaker(style: style, maxWidth: copyMaxWidth).breakLines(text);
    }

    if (lines.length > copyMaxLines) {
      final originalLineCount = lines.length;
      lines = lines.sublist(0, copyMaxLines);
      final last = lines.last;
      lines[lines.length - 1] = '$last…';
      // 内容缺陷信号：只记录，不阻断分享（§8 文案超长处理）
      onCopyOverflow?.call(originalLineCount);
      _reportOverflow(text);
    }

    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      maxLines: lines.length,
    );
    for (var i = 0; i < lines.length; i++) {
      painter.text = TextSpan(text: lines[i], style: style);
      painter.layout(maxWidth: copyMaxWidth);
      painter.paint(
        canvas,
        Offset(
          copyLeft + (copyMaxWidth - painter.width) / 2,
          copyTop + i * height,
        ),
      );
    }
    painter.dispose();
  }

  TextStyle _copyStyle(double fontSize, double height) => TextStyle(
    fontFamily: AureaType.serif,
    fontSize: fontSize,
    height: height / fontSize,
    letterSpacing: -0.2,
    color: AureaColors.textPrimary,
  );

  /// 上报 copy_overflow。当前无后端，写入结构化日志供诊断；
  /// 遥测接入后由 analytics 层读取（M2）。
  void _reportOverflow(String text) {
    // ignore: avoid_print
    print(
      '{"event":"copy_overflow","copy_len":${text.length}}',
    );
  }

  void _drawCenteredText(
    Canvas canvas,
    String text, {
    required double centerY,
    required TextStyle style,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, Offset((logicalWidth - painter.width) / 2, centerY - painter.height / 2));
    painter.dispose();
  }

  /// AUREA 字标：字距 +6，居中（设计规范 §8）
  void _drawWordmark(Canvas canvas) {
    final style = AureaType.micro.copyWith(letterSpacing: 6);
    const word = 'AUREA';
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    // letterSpacing 会在末字后多加一个 6，居中时补偿一半
    final width = painter.width - 6;
    painter.paint(canvas, Offset((logicalWidth - width) / 2, 1150 - painter.height / 2));
    painter.dispose();
  }

  static Future<ui.Image> _defaultDecoder(Uint8List bytes) async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    return completer.future;
  }
}

/// 分享卡片合成失败（快照与占位都不可用时）。
class ShareCardException implements Exception {
  const ShareCardException(this.message);

  final String message;

  @override
  String toString() => 'ShareCardException: $message';
}

/// 把 `YYYY-MM-DD` 格式化为卡片用日期标签 `DEC 8, 2026`。
///
/// 纯函数、不依赖 intl，便于单测与离线构建。
String formatShareDateLabel(String localDate) {
  final parts = localDate.split('-');
  if (parts.length != 3) return localDate.toUpperCase();
  final monthIndex = int.tryParse(parts[1]) ?? 0;
  final day = int.tryParse(parts[2]) ?? 0;
  final year = parts[0];
  const months = [
    'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
    'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
  ];
  if (monthIndex < 1 || monthIndex > 12 || day < 1) return localDate.toUpperCase();
  return '${months[monthIndex - 1]} $day, $year';
}
