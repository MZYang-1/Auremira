import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/tokens/aurea_type.dart';
import 'router.dart';
import 'theme.dart';

class AureaApp extends ConsumerWidget {
  const AureaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Aurelight',
      debugShowCheckedModeBanner: false,
      theme: buildAureaTheme(),
      routerConfig: router,
      builder: (context, child) {
        // 动态字号上限 1.4×（设计规范 §3.3）
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 1.0,
              maxScaleFactor: AureaType.maxScale,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
