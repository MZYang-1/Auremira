import 'package:aurea/features/onboarding/object_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('灵物形态由 objectId 区分，8 个灵物不是全同', () {
    final ids = [
      'ember',
      'tide',
      'orbit',
      'prism',
      'bloom',
      'monolith',
      'lattice',
      'halo',
    ];
    final variants = ids.map((id) => objectVariant(id, 12345)).toSet();
    expect(
      variants.length,
      greaterThan(3),
      reason: '收藏架 8 个灵物必须呈现不同形态，不能都长一样',
    );
  });

  test('同一 objectId + seed 的形态稳定（跨启动不变）', () {
    expect(objectVariant('ember', 12345), objectVariant('ember', 12345));
    expect(objectVariant('tide', 999), objectVariant('tide', 999));
  });
}
