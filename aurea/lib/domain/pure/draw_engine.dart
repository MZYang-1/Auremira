import 'dart:math';

import '../models/deck.dart';
import '../models/draw.dart';
import '../models/enums.dart';
import 'fnv.dart';
import 'register_picker.dart';

/// 确定性抽牌（前端详细设计 §6）。
///
/// 同一 `(profileSeed, localDate, 历史)` 永远得到同一张牌：
/// 同一用户同一天重开 App 展示同一张牌，且 30 天内不重复。
abstract class DrawEngine {
  /// Shadow 面的概率（百分比）。约 60/40 的 Upright/Shadow 分布。
  static const int shadowPercent = 40;

  /// 去重窗口天数
  static const int noRepeatDays = 30;

  static Draw draw({
    required int profileSeed,
    required String localDate,
    required List<String> recentCardIds,
    required List<Register> recentRegisters,
    required String objectId,
    required int drawnAtMs,
    required Deck deck,
  }) {
    final rng = Random(fnv1a64('$profileSeed:$localDate'));

    // 1. 选牌：排除近 30 天已抽过的牌
    final pool = deck.cards
        .where((c) => !recentCardIds.contains(c.id))
        .toList(growable: false);
    final candidates = pool.isEmpty ? deck.cards : pool;
    final card = candidates[rng.nextInt(candidates.length)];

    // 2. 朝向
    final orientation = rng.nextInt(100) < shadowPercent
        ? Orientation.shadow
        : Orientation.upright;

    // 3. 寄存器
    final register = RegisterPicker.pick(
      profileSeed: profileSeed,
      localDate: localDate,
      recentRegisters: recentRegisters,
    );

    // 4. 取生效文案。缺失属于内容缺陷，降级到同牌同朝向的任意生效文案，
    //    并由 check_content 的 R03 保证这种情况不会发生。
    final copy = deck.activeCopyFor(
          cardId: card.id,
          orientation: orientation,
          register: register,
        ) ??
        deck.activeCopies.firstWhere(
          (c) => c.cardId == card.id && c.orientation == orientation,
        );

    return Draw(
      localDate: localDate,
      cardId: card.id,
      orientation: orientation,
      register: register,
      copyId: copy.id,
      copyRevision: copy.revision,
      contentVersion: deck.contentVersion,
      objectId: objectId,
      drawnAtMs: drawnAtMs,
    );
  }
}
