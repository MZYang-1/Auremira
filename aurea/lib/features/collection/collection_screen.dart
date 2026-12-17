import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../domain/models/object_spec.dart';
import '../../domain/pure/seed.dart';
import '../../platform/haptics.dart';
import '../onboarding/object_preview.dart';
import 'paywall_sheet.dart';

/// 灵物收藏架（前端详细设计 §9 S8）。
///
/// **只起一个舞台**：当前灵物用真舞台；其余格子用 [ObjectPreview] 程序化预览，
/// 绝不为 8 个灵物同时起 8 个舞台实例（内存与发热）。
class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({super.key, this.purchaseHandler});

  final Future<bool> Function(ObjectSpec object, {required bool restore})?
  purchaseHandler;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final objectsAsync = ref.watch(objectsProvider);
    final profileAsync = ref.watch(profileProvider);
    final entitlements = ref.watch(entitlementsProvider);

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
        title: Text('Collection', style: AureaType.title),
        centerTitle: true,
      ),
      body: objectsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AureaColors.goldCore),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AureaSpace.s5),
            child: Text(
              'Collection could not be loaded. Please try again.',
              textAlign: TextAlign.center,
              style: AureaType.uiSmall.copyWith(color: AureaColors.stateError),
            ),
          ),
        ),
        data: (objects) {
          final profile = profileAsync.value;
          final currentId = profile?.objectId ?? 'ember';
          final seed = profile?.seed ?? 0;
          final unlocked = entitlements.value ?? const <String>{};

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(
              AureaSpace.pageInset,
              AureaSpace.s4,
              AureaSpace.pageInset,
              AureaSpace.s8,
            ),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AureaSpace.s5,
              crossAxisSpacing: AureaSpace.s4,
              childAspectRatio: 0.82,
            ),
            itemCount: objects.length,
            itemBuilder: (context, index) {
              final object = objects[index];
              final isCurrent = object.id == currentId;
              final isUnlocked =
                  object.isFree || unlocked.contains(object.sku);
              return _CollectionTile(
                object: object,
                seed: seed,
                isCurrent: isCurrent,
                isUnlocked: isUnlocked,
                onTap: isCurrent
                    ? null
                    : isUnlocked
                    ? () => _switch(context, ref, object, seed)
                    : () => _openPaywall(context, object),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _switch(
    BuildContext context,
    WidgetRef ref,
    ObjectSpec object,
    int seed,
  ) async {
    await ref.read(profileProvider.notifier).setObjectId(object.id);
    // 切换灵物 → 舞台重载；seed 不变（生日决定变体，与灵物无关）
    final stage = ref.read(stageProvider);
    await stage.setObject(object.id, seed: variantOfSeed(seed));
    await ref.read(hapticsProvider).impact(AureaImpact.light);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _openPaywall(BuildContext context, ObjectSpec object) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AureaColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AureaRadius.sheet),
        ),
      ),
      builder: (_) => PaywallSheet(
        object: object,
        purchaseHandler: purchaseHandler,
      ),
    );
    if (result == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }
}

class _CollectionTile extends StatelessWidget {
  const _CollectionTile({
    required this.object,
    required this.seed,
    required this.isCurrent,
    required this.isUnlocked,
    required this.onTap,
  });

  final ObjectSpec object;
  final int seed;
  final bool isCurrent;
  final bool isUnlocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '${object.name}, ${isCurrent ? 'current' : isUnlocked ? 'unlocked' : 'locked'}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AureaRadius.group),
        child: Container(
          decoration: BoxDecoration(
            color: AureaColors.bgSurface,
            borderRadius: BorderRadius.circular(AureaRadius.group),
            border: isCurrent
                ? Border.all(color: AureaColors.goldCore, width: 1)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: isUnlocked ? 1 : 0.35,
                    child: ObjectPreview(
                      objectId: object.id,
                      seed: seed,
                      size: 110,
                      glow: isCurrent,
                    ),
                  ),
                  if (!isUnlocked)
                    const Icon(
                      Icons.lock_outline,
                      color: AureaColors.textSecondary,
                      size: 20,
                    ),
                ],
              ),
              const SizedBox(height: AureaSpace.s3),
              Text(
                object.name.toUpperCase(),
                style: AureaType.cardName,
              ),
              const SizedBox(height: AureaSpace.s1),
              if (isCurrent)
                const Text('CURRENT', style: AureaType.micro)
              else if (!isUnlocked)
                Text(object.priceLabel, style: AureaType.caption),
            ],
          ),
        ),
      ),
    );
  }
}
