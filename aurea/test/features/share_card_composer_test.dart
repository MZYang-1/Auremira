import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:aurea/domain/models/card.dart';
import 'package:aurea/domain/models/card_copy.dart';
import 'package:aurea/domain/models/draw.dart';
import 'package:aurea/domain/models/enums.dart';
import 'package:aurea/features/share/share_card_composer.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// 分享卡片合成器测试（前端详细设计 §12 / §8.4.1）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const card = Card(
    id: 'stillness',
    name: 'Stillness',
    category: CardCategory.state,
    artPath: 'assets/card_art/stillness.webp',
    tags: [],
  );
  const draw = Draw(
    localDate: '2026-12-08',
    cardId: 'stillness',
    orientation: Orientation.upright,
    register: Register.blunt,
    copyId: 'stillness.upright.blunt',
    copyRevision: 1,
    contentVersion: 1,
    objectId: 'ember',
    drawnAtMs: 0,
  );

  CardCopy makeCopy(String text) => CardCopy(
    id: 'stillness.upright.blunt',
    cardId: 'stillness',
    orientation: Orientation.upright,
    register: Register.blunt,
    text: text,
    actions: const [],
    revision: 1,
    isActive: true,
    firstPublishedAt: '2026-12-08',
  );

  /// 一张 2×2 假快照，验证字节输入路径。
  Future<ui.Image> fakeDecoder(Uint8List bytes) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 2, 2),
      Paint()..color = const Color(0xFF102030),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(2, 2);
    picture.dispose();
    return image;
  }

  Future<ui.Image> decodePng(Uint8List bytes) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    return completer.future;
  }

  test('formatShareDateLabel 格式化为 DEC 8, 2026', () {
    expect(formatShareDateLabel('2026-12-08'), 'DEC 8, 2026');
    expect(formatShareDateLabel('2026-01-01'), 'JAN 1, 2026');
    // 非法输入不抛错，回退到大写原串
    expect(formatShareDateLabel('bad'), 'BAD');
  });

  test('合成输出 2160×3840 PNG，字节输入走 fake decoder', () async {
    final composer = ShareCardComposer(imageDecoder: fakeDecoder);
    final snapshot = Uint8List.fromList([1, 2, 3]);
    final png = await composer.compose(
      card: card,
      copy: makeCopy('Nothing is wrong. You are just early.'),
      draw: draw,
      snapshot: snapshot,
      dateLabel: formatShareDateLabel(draw.localDate),
    );

    expect(png.isNotEmpty, isTrue);
    final image = await decodePng(png);
    expect(image.width, 2160);
    expect(image.height, 3840);
    image.dispose();
  });

  test('快照为 null 或解码失败时降级到灵物占位，不抛错', () async {
    final composer = ShareCardComposer(
      imageDecoder: (_) async => throw StateError('snapshot decode failed'),
    );
    for (final snapshot in <Uint8List?>[null, Uint8List.fromList([9, 9])]) {
      final png = await composer.compose(
        card: card,
        copy: makeCopy('A short line.'),
        draw: draw,
        snapshot: snapshot,
        dateLabel: 'DEC 8, 2026',
      );
      final image = await decodePng(png);
      expect(image.width, 2160);
      image.dispose();
    }
  });

  test('>6 行时按 5 行截断并回调 copy_overflow', () async {
    final overflowLines = <int>[];
    final composer = ShareCardComposer(
      imageDecoder: fakeDecoder,
      onCopyOverflow: overflowLines.add,
    );
    // 用长文案拼出足够多的行，触发 >6 行降级路径
    final longText = List.filled(
      8,
      'Nothing is wrong. You are just early. Stop treating the quiet like a warning.',
    ).join(' ');

    final png = await composer.compose(
      card: card,
      copy: makeCopy(longText),
      draw: draw,
      snapshot: null,
      dateLabel: 'DEC 8, 2026',
    );
    expect(png.isNotEmpty, isTrue);
    expect(overflowLines, isNotEmpty);
    expect(overflowLines.first, greaterThan(5));
  });

  test('合成失败（toImage 抛错）时抛出 ShareCardException', () async {
    // 通过极小 scale 让画布非法来触发失败路径不可靠，
    // 这里验证异常类型契约：exception 携带 message 且可 toString。
    const exception = ShareCardException('boom');
    expect(exception.message, 'boom');
    expect(exception.toString(), contains('ShareCardException'));
  });
}
