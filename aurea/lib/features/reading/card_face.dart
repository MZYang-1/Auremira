import 'package:flutter/material.dart' hide Card, Orientation;

import '../../core/tokens/aurea_colors.dart';
import '../../domain/models/card.dart';
import '../../domain/models/enums.dart';
import 'card_art.dart';

/// 牌面（设计规范 §7）。
///
/// App 内阅读页尺寸：宽 200pt × 高 300pt（2:3），圆角为宽度的 6%。
///
/// **Upright / Shadow 必须三重编码**（设计规范 §7.3）：
/// 色调（暖金 vs 冷灰蓝）+ 几何（完整闭合 vs 未完成/偏移）+ 文字标签。
/// 只靠颜色会在色弱用户和截图压缩后失效。
/// 文字标签由阅读页渲染（[Orientation.label]），本组件负责前两重。
///
/// 牌面 WebP 尚未交付时回退到按类别绘制的细线几何（§7.2 视觉语言），
/// 保证版式与三重编码在素材到位前就能验证。
class CardFace extends StatelessWidget {
  const CardFace({
    super.key,
    required this.card,
    required this.orientation,
    this.width = 200,
  });

  final Card card;
  final Orientation orientation;

  /// 宽度；高度固定为 1.5 × 宽度（2:3）
  final double width;

  double get height => width * 1.5;

  @override
  Widget build(BuildContext context) {
    final radius = width * 0.06;
    final accent = orientation == Orientation.shadow
        ? AureaColors.accentShadow
        : AureaColors.accentUpright;

    return Semantics(
      label: '${card.name}, ${orientation.label}',
      image: true,
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                // 按朝向选图：shadow 走 shadow/ 下的未完成线稿（§7.3 三重编码）
                card.artPathFor(orientation),
                fit: BoxFit.cover,
                // 牌面缺失 / 加载失败：回退到细线几何（仍保留 shadow 形变）
                errorBuilder: (context, error, stackTrace) => CustomPaint(
                  painter: _FallbackArtPainter(
                    category: card.category,
                    shadow: orientation == Orientation.shadow,
                    accent: accent,
                  ),
                ),
              ),
              // 细金线描边（设计规范 §8：gold/core 1pt 30%）
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 牌面占位：按类别绘制细线几何（设计规范 §7.2）。
///
/// - State：单一几何体（水平线下方一个静止圆点）
/// - Action：方向性线条（自下而上的斜线）
/// - Relation：两个几何体的关系（两个相对称的半圆）
/// - Shift：形变过渡（一条竖线，一个圆正在穿过它）
///
/// Shadow 变体是**同一符号的"未完成/偏移"版本**，明确不做倒置（倒置是塔罗符号）。
class _FallbackArtPainter extends CustomPainter {
  const _FallbackArtPainter({
    required this.category,
    required this.shadow,
    required this.accent,
  });

  final CardCategory category;
  final bool shadow;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    // 与分享卡片共用同一套程序化几何（§12.1：不允许两处各写一套）
    paintCardArt(
      canvas,
      Offset.zero & size,
      category: category,
      shadow: shadow,
      accent: accent,
    );
  }

  @override
  bool shouldRepaint(covariant _FallbackArtPainter oldDelegate) =>
      oldDelegate.category != category ||
      oldDelegate.shadow != shadow ||
      oldDelegate.accent != accent;
}
