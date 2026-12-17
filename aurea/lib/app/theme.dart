import 'package:flutter/material.dart';

import '../core/tokens/aurea_colors.dart';
import '../core/tokens/aurea_type.dart';

/// 主题装配。所有数值来自 token，不在此处写字面量。
ThemeData buildAureaTheme() {
  const colorScheme = ColorScheme.dark(
    primary: AureaColors.goldCore,
    onPrimary: AureaColors.textOnGold,
    secondary: AureaColors.goldBright,
    onSecondary: AureaColors.textOnGold,
    surface: AureaColors.bgVoid,
    onSurface: AureaColors.textPrimary,
    error: AureaColors.stateError,
    onError: AureaColors.textPrimary,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AureaColors.bgVoid,
    dividerColor: AureaColors.lineHairline,
    textTheme: const TextTheme(
      displaySmall: AureaType.display,
      headlineSmall: AureaType.title,
      bodyLarge: AureaType.reading,
      bodyMedium: AureaType.action,
      labelLarge: AureaType.ui,
      labelMedium: AureaType.uiSmall,
      bodySmall: AureaType.caption,
    ),
    // 暗场克制：不要 Material 水波纹，它会成为第二个"发光体"
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}
