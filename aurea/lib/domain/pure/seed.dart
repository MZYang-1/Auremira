import 'dart:math';

import 'fnv.dart';

/// 生日 → 灵物种子。
///
/// ⚠️⚠️ **发布后永不修改。**
/// 改了算法，所有老用户的灵物色调与结构都会变，"这是我的"感瞬间崩塌。
/// 需要新算法时，只能新增 `seedFromBirthdayV2` 并保留 V1 给老用户。
int seedFromBirthday(String birthday) {
  // 加版本前缀，避免与其他用途的哈希撞车
  final raw = fnv1a64('aurea.seed.v1:$birthday');
  return raw & 0x7FFFFFFF;
}

/// 无生日用户：首次启动时随机生成并持久化（**不是**每次启动随机）。
int seedFromRandom(Random rng) => rng.nextInt(0x7FFFFFFF);

/// 灵物变体的稳定标识（0–4），用于色调与结构分档。
int variantOfSeed(int seed) => seed % 5;
