import 'package:flutter/material.dart';

import '../tokens/aurea_colors.dart';
import '../tokens/aurea_space.dart';
import '../tokens/aurea_type.dart';

/// 按钮变体（设计规范 §6.1）。
enum AureaButtonVariant {
  /// 金色描边 1.5pt + 主文字，透明底；按下时底色 `gold/core` 12%。高 56，胶囊。
  primary,

  /// 无描边、次要文字。高 44。
  secondary,

  /// `gold/core` 文字，无框。高 32。
  textLink,
}

/// 按钮组件 —— 唯一来源：设计规范 §6.1。
///
/// **不使用实心金色大按钮**：实心金色会变成画面第二个光源，抢灵物的戏。
class AureaButton extends StatefulWidget {
  const AureaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AureaButtonVariant.primary,
    this.semanticLabel,
  });

  final String label;

  /// null 表示禁用（不响应、视觉降透明度）
  final VoidCallback? onPressed;

  final AureaButtonVariant variant;

  /// 读屏播报文案；缺省用 [label]
  final String? semanticLabel;

  @override
  State<AureaButton> createState() => _AureaButtonState();
}

class _AureaButtonState extends State<AureaButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final variant = widget.variant;

    final height = switch (variant) {
      AureaButtonVariant.primary => 56.0,
      AureaButtonVariant.secondary => 44.0,
      AureaButtonVariant.textLink => 32.0,
    };

    final textStyle = switch (variant) {
      AureaButtonVariant.primary => AureaType.ui,
      AureaButtonVariant.secondary =>
        AureaType.uiSmall.copyWith(color: AureaColors.textSecondary),
      AureaButtonVariant.textLink =>
        AureaType.uiSmall.copyWith(color: AureaColors.goldCore),
    };

    final borderRadius = BorderRadius.circular(AureaRadius.pill);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: AnimatedOpacity(
          duration: AureaMotion.short,
          opacity: enabled ? 1.0 : 0.35,
          child: AnimatedContainer(
            duration: AureaMotion.instant,
            height: height,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AureaSpace.s5),
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              color: variant == AureaButtonVariant.primary && _pressed
                  ? AureaColors.goldCore.withValues(alpha: 0.12)
                  : Colors.transparent,
              border: variant == AureaButtonVariant.primary
                  ? Border.all(color: AureaColors.goldCore, width: 1.5)
                  : null,
            ),
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              style: textStyle,
            ),
          ),
        ),
      ),
    );
  }
}
