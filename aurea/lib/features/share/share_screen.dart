import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../core/widgets/aurea_button.dart';
import 'share_actions.dart';
import 'share_provider.dart';

/// 分享卡片预览页（前端详细设计 §9 S7）。
///
/// 全屏预览 + 底部三个动作：`Save to Photos`（主）/ `Share…` / `Done`。
/// **不做** IG Story 直连与二维码（§23 决策 24 / PRD）。
class ShareScreen extends ConsumerStatefulWidget {
  const ShareScreen({super.key});

  @override
  ConsumerState<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends ConsumerState<ShareScreen> {
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    // 合成在 initState 触发：进入分享页即开始，避免用户再点一次
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(shareCardProvider.notifier).compose());
    });
  }

  void _track(String event) {
    final draw = ref.read(ritualProvider).todayDraw;
    ref.read(analyticsProvider).track(
      event,
      properties: {
        if (draw != null) 'copy_id': draw.copyId,
        if (draw != null) 'copy_revision': draw.copyRevision,
        if (draw != null) 'content_version': draw.contentVersion,
      },
    );
  }

  Future<void> _save(Uint8List png) async {
    _track('share_saved');
    final ok = await ref.read(shareActionsProvider).saveToPhotos(png);
    if (!mounted) return;
    setState(() => _saved = ok);
  }

  Future<void> _share(Uint8List png) async {
    _track('share_sheet_opened');
    await ref
        .read(shareActionsProvider)
        .openShareSheet(png, text: kShareCaption);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(shareCardProvider);

    return Scaffold(
      backgroundColor: AureaColors.bgVoid,
      appBar: AppBar(
        backgroundColor: AureaColors.bgVoid,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AureaColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Done',
        ),
        centerTitle: true,
        title: Text('Your card', style: AureaType.title),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _preview(state)),
            // 底部固定操作区：预览可滚动，按钮始终可见
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AureaSpace.pageInset,
                AureaSpace.s3,
                AureaSpace.pageInset,
                AureaSpace.s5,
              ),
              child: Column(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: AureaButton(
                      label: 'Save to Photos',
                      onPressed:
                          state.isReady ? () => unawaited(_save(state.png!)) : null,
                    ),
                  ),
                  const SizedBox(height: AureaSpace.s2),
                  if (_saved)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AureaSpace.s2),
                      child: Text(
                        'Saved.',
                        style: AureaType.caption.copyWith(
                          color: AureaColors.stateSuccess,
                        ),
                      ),
                    ),
                  AureaButton(
                    label: 'Share…',
                    variant: AureaButtonVariant.secondary,
                    onPressed:
                        state.isReady ? () => unawaited(_share(state.png!)) : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(ShareCardState state) {
    switch (state.status) {
      case ShareStatus.composing:
      case ShareStatus.idle:
        return const Center(
          child: CircularProgressIndicator(color: AureaColors.goldCore),
        );
      case ShareStatus.failure:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AureaSpace.s5),
            child: Text(
              state.errorMessage ?? 'Could not create the card.',
              textAlign: TextAlign.center,
              style: AureaType.uiSmall.copyWith(color: AureaColors.stateError),
            ),
          ),
        );
      case ShareStatus.ready:
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AureaSpace.s5),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AureaRadius.group),
            child: Image.memory(
              state.png!,
              fit: BoxFit.contain,
              semanticLabel: 'Your daily card',
              filterQuality: FilterQuality.high,
            ),
          ),
        );
    }
  }
}

/// 供测试/调用方在分享前局部分支用的状态读取。
bool shareIsReady(ShareCardState state) => state.isReady;
