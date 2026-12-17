import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/domain/pure/register_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RegisterPicker', () {
    test('同输入同结果', () {
      for (var i = 0; i < 100; i++) {
        final a = RegisterPicker.pick(
          profileSeed: 123,
          localDate: '2026-12-08',
          recentRegisters: const [],
        );
        final b = RegisterPicker.pick(
          profileSeed: 123,
          localDate: '2026-12-08',
          recentRegisters: const [],
        );
        expect(a, b);
      }
    });

    test('最近两天相同则排除该寄存器', () {
      for (var d = 1; d <= 28; d++) {
        final date = '2026-12-${d.toString().padLeft(2, '0')}';
        final picked = RegisterPicker.pick(
          profileSeed: 999,
          localDate: date,
          recentRegisters: const [Register.hushed, Register.hushed],
        );
        expect(picked, isNot(Register.hushed));
      }
    });

    test('最近两天不同则不排除', () {
      final seen = <Register>{};
      for (var d = 1; d <= 28; d++) {
        seen.add(
          RegisterPicker.pick(
            profileSeed: 999,
            localDate: '2026-12-${d.toString().padLeft(2, '0')}',
            recentRegisters: const [Register.hushed, Register.blunt],
          ),
        );
      }
      expect(seen.length, greaterThan(1));
    });
  });
}
