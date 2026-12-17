import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/domain/pure/reduce_motion.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reduce Motion 三档覆盖解析（前端详细设计 §14）。
void main() {
  test('system 跟随系统', () {
    expect(
      resolveReduceMotion(
        systemDisableAnimations: true,
        override: ReduceMotionMode.system,
      ),
      isTrue,
    );
    expect(
      resolveReduceMotion(
        systemDisableAnimations: false,
        override: ReduceMotionMode.system,
      ),
      isFalse,
    );
  });

  test('on 强制开，即使系统未开', () {
    expect(
      resolveReduceMotion(
        systemDisableAnimations: false,
        override: ReduceMotionMode.on,
      ),
      isTrue,
    );
  });

  test('off 强制关，即使系统已开', () {
    expect(
      resolveReduceMotion(
        systemDisableAnimations: true,
        override: ReduceMotionMode.off,
      ),
      isFalse,
    );
  });

  test('fromWire 默认值与未知值回退到 system', () {
    expect(ReduceMotionMode.fromWire('on'), ReduceMotionMode.on);
    expect(ReduceMotionMode.fromWire('off'), ReduceMotionMode.off);
    expect(ReduceMotionMode.fromWire(null), ReduceMotionMode.system);
    expect(ReduceMotionMode.fromWire('bogus'), ReduceMotionMode.system);
  });
}
