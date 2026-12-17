import 'dart:math';

import '../models/enums.dart';
import 'fnv.dart';

/// 语气寄存器分配（文案体系 §2）。
///
/// 规则：按 `seed + 日期` 确定性选取；**避免连续三天同一寄存器**。
/// register 面向不同用户群，因此 A/B 只在同一 register 内部排名
/// （前端详细设计 §8.5.2）。
abstract class RegisterPicker {
  static Register pick({
    required int profileSeed,
    required String localDate,
    required List<Register> recentRegisters,
  }) {
    final rng = Random(fnv1a64('$profileSeed:register:$localDate'));

    // recentRegisters 为最近 2 天（时间正序），若两天相同则排除该寄存器
    final excluded = <Register>{};
    if (recentRegisters.length >= 2) {
      final a = recentRegisters[recentRegisters.length - 1];
      final b = recentRegisters[recentRegisters.length - 2];
      if (a == b) excluded.add(a);
    }

    final pool = Register.values.where((r) => !excluded.contains(r)).toList();
    final candidates = pool.isEmpty ? Register.values : pool;
    return candidates[rng.nextInt(candidates.length)];
  }
}
