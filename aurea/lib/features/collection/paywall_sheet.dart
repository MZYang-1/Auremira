import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../core/widgets/aurea_button.dart';
import '../../domain/models/object_spec.dart';
import '../../platform/haptics.dart';
import '../../platform/store_kit.dart';
import '../onboarding/object_preview.dart';

/// 付费墙 Sheet（前端详细设计 §9 S9）。
///
/// **绝不自动弹出**：只由收藏架点未解锁灵物触发。
/// 购买动作走 [purchaseHandler] 回调（生产由 `purchaseServiceProvider` 注入）；
/// 未注入时按钮禁用并展示说明，避免"点了没反应"的假交互。
class PaywallSheet extends ConsumerStatefulWidget {
  const PaywallSheet({super.key, required this.object, this.purchaseHandler});

  final ObjectSpec object;

  /// 由 StoreKit 2 购买服务注入；返回 true 表示购买/恢复成功。
  final Future<bool> Function(ObjectSpec object, {required bool restore})?
  purchaseHandler;

  @override
  ConsumerState<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends ConsumerState<PaywallSheet> {
  bool _busy = false;
  String? _message;

  Future<void> _purchase({required bool restore}) async {
    final handler = widget.purchaseHandler;
    if (handler == null || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final ok = await handler(widget.object, restore: restore);
      if (!mounted) return;
      if (ok) {
        await ref.read(hapticsProvider).impact(AureaImpact.medium);
        if (mounted) Navigator.of(context).pop(true);
        return;
      }

      // 取消静默；Ask to Buy 待批准单独说明；其余给可重试的统一失败文案。
      final state = ref.read(purchaseServiceProvider).lastState;
      String? message;
      if (state == StorePurchaseState.cancelled) {
        message = null;
      } else if (state == StorePurchaseState.pending ||
          state == StorePurchaseState.deferred) {
        message = 'Waiting for approval.';
      } else {
        message = 'Purchase could not be completed.';
      }
      setState(() => _message = message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Purchase could not be completed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final object = widget.object;
    final canPurchase = widget.purchaseHandler != null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AureaSpace.pageInset,
          AureaSpace.s4,
          AureaSpace.pageInset,
          AureaSpace.s6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AureaColors.lineStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: AureaSpace.s6),
            ObjectPreview(objectId: object.id, seed: 0, size: 180, glow: true),
            const SizedBox(height: AureaSpace.s5),
            Text(object.name.toUpperCase(), style: AureaType.cardName),
            const SizedBox(height: AureaSpace.s3),
            Text(
              object.description,
              textAlign: TextAlign.center,
              style: AureaType.uiSmall,
            ),
            const SizedBox(height: AureaSpace.s8),
            SizedBox(
              width: double.infinity,
              child: AureaButton(
                label: 'Unlock · ${object.priceLabel}',
                onPressed: canPurchase && !_busy
                    ? () => unawaited(_purchase(restore: false))
                    : null,
              ),
            ),
            const SizedBox(height: AureaSpace.s2),
            TextButton(
              onPressed: canPurchase && !_busy
                  ? () => unawaited(_purchase(restore: true))
                  : null,
              child: const Text('Restore purchases', style: AureaType.uiSmall),
            ),
            if (!canPurchase)
              const Padding(
                padding: EdgeInsets.only(top: AureaSpace.s2),
                child: Text(
                  'Purchases are not available in this build.',
                  textAlign: TextAlign.center,
                  style: AureaType.caption,
                ),
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: AureaSpace.s3),
                child: Text(
                  _message!,
                  textAlign: TextAlign.center,
                  style: AureaType.caption.copyWith(
                    color: AureaColors.stateError,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
