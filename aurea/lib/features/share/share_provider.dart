import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import 'share_card_composer.dart';

/// 分享卡片状态（前端详细设计 §3 provider 表 / §9 S7）。
enum ShareStatus {
  idle,
  composing,
  ready,
  failure,
}

@immutable
class ShareCardState {
  const ShareCardState({
    this.status = ShareStatus.idle,
    this.png,
    this.errorMessage,
  });

  final ShareStatus status;
  final Uint8List? png;
  final String? errorMessage;

  bool get isReady => status == ShareStatus.ready && png != null;
}

/// 分享卡片合成状态机。
///
/// 时序（§9 S7 / §17）：
/// 1. 合成成功 → `share_created`（含 A/B 聚合键 + `is_first_view_today`）→ markShared
/// 2. 快照失败 → 合成器自动降级到灵物占位，仍算 share_created
/// 3. 合成彻底失败 → failure 状态，UI 提示"无法生成卡片"
class ShareCardNotifier extends Notifier<ShareCardState> {
  @override
  ShareCardState build() => const ShareCardState();

  Future<void> compose() async {
    state = const ShareCardState(status: ShareStatus.composing);
    try {
      final ritualState = ref.read(ritualProvider);
      final draw = ritualState.todayDraw;
      if (draw == null) {
        throw const ShareCardException('今日尚无抽牌记录');
      }

      final deckAsync = await ref.read(deckProvider.future);
      final card = deckAsync.cardById(draw.cardId);
      final copy = deckAsync.copyById(draw.copyId);
      if (card == null || copy == null) {
        throw const ShareCardException('牌面或文案缺失');
      }

      // 舞台快照：失败时合成器会用灵物占位降级，不阻断分享
      Uint8List? snapshot;
      try {
        snapshot = await ref.read(stageProvider).captureSnapshot(
          width: ShareCardComposer.outputWidth,
          height: ShareCardComposer.outputHeight,
        );
      } catch (_) {
        snapshot = null;
      }

      final png = await ref.read(shareCardComposerProvider).compose(
        card: card,
        copy: copy,
        draw: draw,
        snapshot: snapshot,
        dateLabel: formatShareDateLabel(draw.localDate),
      );

      // 埋点：A/B 分享率的分子（§8.5 / §17）。生日、灵物名、完整日期一律不报。
      final isFirstView = draw.sharedAtMs == null;
      ref.read(analyticsProvider).track(
        'share_created',
        properties: {
          'copy_id': draw.copyId,
          'copy_revision': draw.copyRevision,
          'content_version': draw.contentVersion,
          'card_id': draw.cardId,
          'orientation': draw.orientation.name,
          'register': draw.register.name,
          'object_id': draw.objectId,
          'is_first_view_today': isFirstView,
        },
      );

      // 落库：成功生成分享卡片的时间（§7.1 sharedAtMs）
      await ref.read(ritualRepositoryProvider).markShared(
        localDate: draw.localDate,
        sharedAtMs: ref.read(clockProvider).now().millisecondsSinceEpoch,
      );

      state = ShareCardState(status: ShareStatus.ready, png: png);
    } on ShareCardException catch (e) {
      state = ShareCardState(
        status: ShareStatus.failure,
        errorMessage: e.message,
      );
    } catch (e) {
      state = ShareCardState(
        status: ShareStatus.failure,
        errorMessage: '$e',
      );
    }
  }
}
