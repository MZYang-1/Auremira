import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';

/// 启动页（前端详细设计 §9 S0）。
///
/// 职责：加载内容资产 → 初始化仪式状态 → 进入主场景。
/// 目标 <1.2s；内容加载失败属阻断级错误，提示更新 App。
class LaunchScreen extends ConsumerStatefulWidget {
  const LaunchScreen({super.key});

  @override
  ConsumerState<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends ConsumerState<LaunchScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    try {
      // 预热内容资产（失败会抛，落到 catch）
      await ref.read(deckProvider.future);
      final done = await ref
          .read(ritualRepositoryProvider)
          .onboardingCompleted();
      if (!mounted) return;
      if (!done) {
        context.go('/onboarding');
        return;
      }
      await ref.read(ritualProvider.notifier).initialize();
      if (!mounted) return;
      context.go('/ritual');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: _error == null
            ? const Text('AUREA', style: AureaType.micro)
            : Padding(
                padding: const EdgeInsets.all(AureaSpace.s5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('AUREA', style: AureaType.micro),
                    const SizedBox(height: AureaSpace.s5),
                    Text(
                      'Aurelight could not load its content. '
                      'Please update the app and try again.',
                      textAlign: TextAlign.center,
                      style: AureaType.uiSmall.copyWith(
                        color: AureaColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AureaSpace.s3),
                    Text(
                      'content_load_failed · $_error',
                      textAlign: TextAlign.center,
                      style: AureaType.caption,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
