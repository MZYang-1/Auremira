import '../models/enums.dart';

/// 解析实际生效的 Reduce Motion（前端详细设计 §14）。
///
/// - `system`：跟随系统 [systemDisableAnimations]
/// - `on`：强制开（无论系统）
/// - `off`：强制关（无论系统）
///
/// 纯函数、零 Flutter 依赖，便于单测三档覆盖。
bool resolveReduceMotion({
  required bool systemDisableAnimations,
  required ReduceMotionMode override,
}) {
  return switch (override) {
    ReduceMotionMode.system => systemDisableAnimations,
    ReduceMotionMode.on => true,
    ReduceMotionMode.off => false,
  };
}
