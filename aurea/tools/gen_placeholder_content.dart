// 生成开发期占位内容资产。
//
// 用法：
//   dart run tools/gen_placeholder_content.dart            # 文件不存在时才生成
//   dart run tools/gen_placeholder_content.dart --force    # 强制覆盖（会毁掉真实文案！）
//
// ⚠️ 生成的 288 条文案里，只有 8 张样稿牌（来自《Aurea-文案体系-v0.1.md》§5）
//    的 Upright/Shadow 是真实文案，其余全部标记 `notes: PLACEHOLDER`。
//    `tools/check_content.dart` 的 R24 会把它们标为警告，`--strict` 下阻断，
//    因此占位内容不可能被打进发版包。
import 'dart:convert';
import 'dart:io';

const String today = '2026-12-08';

/// 48 张牌：State 16 / Action 12 / Relation 10 / Shift 10
const Map<String, List<String>> cardsByCategory = {
  'state': [
    'Stillness', 'Drift', 'Surge', 'Settle', 'Hush', 'Friction', 'Clarity',
    'Weight', 'Spark', 'Fog', 'Overflow', 'Ease', 'Tension', 'Glow',
    'Hollow', 'Ground',
  ],
  'action': [
    'Release', 'Reach', 'Wait', 'Hold', 'Speak', 'Rest', 'Cut', 'Build',
    'Ask', 'Forgive', 'Choose', 'Begin',
  ],
  'relation': [
    'Mirror', 'Boundary', 'Bridge', 'Distance', 'Anchor', 'Echo', 'Tether',
    'Room', 'Signal', 'Debt',
  ],
  'shift': [
    'Threshold', 'Eclipse', 'Return', 'Turn', 'Crossing', 'Fade', 'Unfold',
    'Break', 'Mend', 'Season',
  ],
};

/// 8 张样稿牌的真实文案（文案体系 §5）。寄存器按 blunt 归类。
const Map<String, Map<String, Object>> sampleCards = {
  'stillness': {
    'upright':
        'Nothing is wrong. You are just early. Stop treating the quiet like a warning.',
    'shadow':
        'You have been calling it peace. It is actually avoidance, and you have known for a while.',
    'actions': [
      'Leave one thing unfinished today, on purpose.',
      'Say no to the next invitation, without explaining why.',
      'Sit with the discomfort for five minutes without trying to fix it.',
    ],
  },
  'drift': {
    'upright':
        'You are not lost. You are between. A map would not have helped you today anyway.',
    'shadow':
        'You keep waiting to feel ready. Readiness was never a feeling. It was always a decision.',
    'actions': [
      'Pick the smallest unfinished thing and close it before noon.',
      'Write down the three things you have been avoiding. Just the list.',
      'Stop asking for advice from people who have never done it.',
    ],
  },
  'surge': {
    'upright':
        'You have more in you than you think. Point it at one thing, not five.',
    'shadow':
        'You are moving fast because you do not want to feel what you would feel if you stopped.',
    'actions': [
      'Start the hard thing before noon.',
      'Cut one commitment from this week. Any one.',
      'Name what you are running from, out loud, once.',
    ],
  },
  'release': {
    'upright':
        'You are allowed to stop carrying what was never yours to carry.',
    'shadow':
        'You say you have let it go. You still bring it up every time you are tired.',
    'actions': [
      'Delete the draft you keep rereading.',
      'Stop explaining yourself to people who decided already.',
      'Write the whole thing down. Then do not send it.',
    ],
  },
  'reach': {
    'upright':
        'Ask. The worst answer is a sentence you have already survived once.',
    'shadow':
        'You want the thing, but you want to be chosen without asking. That is not how this works.',
    'actions': [
      'Send the message you have been drafting.',
      'Say your number out loud, once, and do not walk it back.',
      'Ask one person for one specific thing today.',
    ],
  },
  'wait': {
    'upright': 'Not yet is not no. It is only not yet.',
    'shadow': 'You are calling it patience. It is fear with better branding.',
    'actions': [
      'Give it a date. If nothing has moved by then, move yourself.',
      'Do one thing today that makes the waiting unnecessary.',
      'Tell one person what you are actually waiting for.',
    ],
  },
  'mirror': {
    'upright':
        'What annoys you in them is the part of you that has never been given room.',
    'shadow':
        'You are keeping score in a game the other person stopped playing a long time ago.',
    'actions': [
      'Say the thing without the sarcasm.',
      'Ask what they meant before you decide what they meant.',
      'Notice whose approval you were actually chasing.',
    ],
  },
  'threshold': {
    'upright':
        'You are already on the other side. You are just still introducing yourself as the old you.',
    'shadow': 'You keep reopening a door you already walked through.',
    'actions': [
      'Tell someone about the change you have made.',
      'Stop apologizing for a version of you that no longer exists.',
      'Do one thing today as the person you are becoming.',
    ],
  },
};

const List<String> registers = ['blunt', 'hushed', 'bright'];
const List<String> orientations = ['upright', 'shadow'];

const List<Map<String, Object?>> objects = [
  {
    'id': 'ember',
    'name': 'Ember',
    'sku': null,
    'unlockType': 'free',
    'priceTier': 'Free',
    'sortOrder': 1,
    'description': 'A cluster of slow-burning crystal. Warm light, long exhale.',
  },
  {
    'id': 'tide',
    'name': 'Tide',
    'sku': 'aurea.object.tide',
    'unlockType': 'paid',
    'priceTier': r'$2.99',
    'sortOrder': 2,
    'description': 'A liquid sphere that never quite settles.',
  },
  {
    'id': 'orbit',
    'name': 'Orbit',
    'sku': 'aurea.object.orbit',
    'unlockType': 'paid',
    'priceTier': r'$2.99',
    'sortOrder': 3,
    'description': 'Concentric rings and a few small lights in motion.',
  },
  {
    'id': 'prism',
    'name': 'Prism',
    'sku': 'aurea.object.prism',
    'unlockType': 'paid',
    'priceTier': r'$3.99',
    'sortOrder': 4,
    'description': 'A faceted prism that splits the light it is given.',
  },
  {
    'id': 'bloom',
    'name': 'Bloom',
    'sku': 'aurea.object.bloom',
    'unlockType': 'paid',
    'priceTier': r'$3.99',
    'sortOrder': 5,
    'description': 'Geometric petals that open and close with your breath.',
  },
  {
    'id': 'monolith',
    'name': 'Monolith',
    'sku': 'aurea.object.monolith',
    'unlockType': 'paid',
    'priceTier': r'$4.99',
    'sortOrder': 6,
    'description': 'A dark slab with light only at the edges.',
  },
  {
    'id': 'lattice',
    'name': 'Lattice',
    'sku': 'aurea.object.lattice',
    'unlockType': 'paid',
    'priceTier': r'$4.99',
    'sortOrder': 7,
    'description': 'A cubic lattice with light moving through it.',
  },
  {
    'id': 'halo',
    'name': 'Halo',
    'sku': 'aurea.object.halo',
    'unlockType': 'paid',
    'priceTier': r'$5.99',
    'sortOrder': 8,
    'description': 'A ring of light and the dust inside it.',
  },
];

/// 通知文案候选（前端详细设计 §15：不涉状态、不承诺、不催促）。
const List<String> notificationLines = [
  'Your thirty seconds are here.',
  'It is still dark out. Good time to light something.',
  'One card. Then you get on with it.',
  'The object is waiting.',
  'Same time. Same place. Thirty seconds.',
  'Nothing to do here except one small thing.',
  'A card is ready when you are.',
  'Thirty seconds, then the day starts.',
  'Light it and see what today says.',
  'You do not have to be ready for this one.',
  'One quiet minute before the noise.',
  'Your object has been dark all night.',
  'Today has one sentence for you.',
  'It takes less time than the walk to the kettle.',
  'Read one thing. Keep it or leave it.',
  'The day can wait thirty seconds.',
  'Something small is waiting to be lit.',
  'No rush. It stays until you get here.',
  'One card, one line, one breath.',
  'This is the part of the day that is yours.',
  'Light it. Read it. Move on.',
  'A short pause, right here.',
  'Your card for today is ready.',
  'Thirty seconds of quiet, if you want it.',
  'The object does not mind if you are late.',
  'One sentence, then the rest of the day.',
  'Here when you are.',
  'It is a good moment to stop for a breath.',
  'Light something small before the day gets loud.',
  'Your ritual is ready.',
];

String idOf(String name) => name.toLowerCase();

void main(List<String> args) {
  final force = args.contains('--force');
  final contentDir = Directory('assets/content');
  if (!contentDir.existsSync()) contentDir.createSync(recursive: true);

  final copyFile = File('assets/content/copy_en.json');
  if (copyFile.existsSync() && !force) {
    stderr.writeln(
      'assets/content/copy_en.json 已存在。确认要覆盖真实文案请加 --force。',
    );
    exit(3);
  }

  _writeJson('assets/content/deck.json', _buildDeck());
  _writeJson('assets/content/copy_en.json', _buildCopy());
  _writeJson('assets/content/objects.json', _buildObjects());
  _writeJson('assets/content/notifications_en.json', {
    'version': 1,
    'locale': 'en',
    'lines': notificationLines,
  });

  stdout.writeln('已生成占位内容资产（48 牌 / 288 条文案 / 8 灵物 / 30 通知）。');
  stdout.writeln('注意：除 8 张样稿牌外，其余文案均标记 PLACEHOLDER。');
}

Map<String, Object> _buildDeck() {
  final cards = <Map<String, Object>>[];
  cardsByCategory.forEach((category, names) {
    for (final name in names) {
      final id = idOf(name);
      cards.add({
        'id': id,
        'name': name,
        'category': category,
        'art': 'assets/card_art/$id.webp',
        // 占位标签：每张牌唯一，避免 R19 的标签频次警告
        'tags': [category, '$id-a', '$id-b'],
      });
    }
  });
  return {'version': 1, 'cards': cards};
}

Map<String, Object> _buildCopy() {
  final copies = <Map<String, Object>>[];
  cardsByCategory.forEach((category, names) {
    for (final name in names) {
      final id = idOf(name);
      final sample = sampleCards[id];
      for (final orientation in orientations) {
        for (final register in registers) {
          final isReal = sample != null && register == 'blunt';
          copies.add({
            'id': '$id.$orientation.$register',
            'cardId': id,
            'orientation': orientation,
            'register': register,
            'text': isReal
                ? sample[orientation] as String
                : 'Placeholder $orientation line for $name in the $register '
                      'register. Replace this before release.',
            'actions': isReal
                ? (sample['actions'] as List<Object>)
                : [
                    'Placeholder action one for $name.',
                    'Placeholder action two for $name.',
                    'Placeholder action three for $name.',
                  ],
            'revision': 1,
            'status': 'active',
            'firstPublishedAt': today,
            'notes': isReal
                ? '样稿来源：《Aurea-文案体系-v0.1.md》§5'
                : 'PLACEHOLDER · 待撰写（文案体系 §10）',
          });
        }
      }
    }
  });
  return {
    'contentVersion': 1,
    'locale': 'en',
    'deckVersion': 1,
    'generatedAt': today,
    'copies': copies,
  };
}

Map<String, Object?> _buildObjects() {
  return {
    'version': 1,
    'objects': [
      for (final o in objects)
        {
          ...o,
          'assets': {
            'preview': 'assets/objects/${o['id']}_preview.webp',
            'dormant': 'assets/video/${o['id']}_dormant.mp4',
            'lit': 'assets/video/${o['id']}_lit.mp4',
            'bloom': 'assets/video/${o['id']}_bloom.mp4',
          },
        },
    ],
  };
}

void _writeJson(String path, Map<String, Object?> data) {
  const encoder = JsonEncoder.withIndent('  ');
  File(path).writeAsStringSync('${encoder.convert(data)}\n');
}
