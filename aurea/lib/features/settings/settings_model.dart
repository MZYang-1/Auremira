import 'package:flutter/foundation.dart';

import '../../domain/models/enums.dart';

/// 体验设置（§7.3 Settings 键清单）。
@immutable
class ExperienceSettings {
  const ExperienceSettings({
    this.hapticsEnabled = true,
    this.soundEnabled = true,
    this.reduceMotionMode = ReduceMotionMode.system,
  });

  final bool hapticsEnabled;
  final bool soundEnabled;
  final ReduceMotionMode reduceMotionMode;

  ExperienceSettings copyWith({
    bool? hapticsEnabled,
    bool? soundEnabled,
    ReduceMotionMode? reduceMotionMode,
  }) {
    return ExperienceSettings(
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      reduceMotionMode: reduceMotionMode ?? this.reduceMotionMode,
    );
  }
}

/// 法务文案（静态 JSON 资产 `assets/content/legal_en.json`）。
@immutable
class LegalCopy {
  const LegalCopy({
    required this.disclaimer,
    required this.privacyPolicy,
    required this.terms,
  });

  final String disclaimer;
  final String privacyPolicy;
  final String terms;
}
