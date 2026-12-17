import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../domain/pure/birthday.dart';
import '../../platform/notifications.dart';
import '../../core/widgets/aurea_button.dart';
import 'object_preview.dart';

/// Onboarding 四步（前端详细设计 §9 S1–S4）。
///
/// 步骤状态只在本 widget 内存里，不进数据库——中途退出下次从头开始，
/// 只有最后一步完成才写 `onboarding_completed`。
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  int _step = 0;

  // S2 生日
  late final int _startYear;
  late final FixedExtentScrollController _yearScroll;
  late final FixedExtentScrollController _monthScroll;
  late final FixedExtentScrollController _dayScroll;
  // 滚轮离开页面后 controller 会失去 position，selectedItem 不可再读。
  // 选中值必须独立保存在 State 中，由 onSelectedItemChanged 回填。
  int _yearIndex = 0;
  int _monthIndex = 0;
  int _dayIndex = 0;
  bool _birthdaySkipped = false;

  // S3 命名
  final _nameController = TextEditingController();
  bool _generating = false;
  bool _generated = false;

  // S4 通知
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _startYear = BirthdayValidation.minYear;
    final suggested = BirthdayValidation.suggested;
    _yearScroll = FixedExtentScrollController(
      initialItem: suggested.year - _startYear,
    );
    _monthScroll = FixedExtentScrollController(initialItem: suggested.month - 1);
    _dayScroll = FixedExtentScrollController(initialItem: suggested.day - 1);
    _yearIndex = suggested.year - _startYear;
    _monthIndex = suggested.month - 1;
    _dayIndex = suggested.day - 1;
  }

  @override
  void dispose() {
    _page.dispose();
    _yearScroll.dispose();
    _monthScroll.dispose();
    _dayScroll.dispose();
    _nameController.dispose();
    super.dispose();
  }

  DateTime get _selectedBirthday {
    final now = ref.read(clockProvider).now();
    var year = _startYear + _yearIndex;
    var month = _monthIndex + 1;
    var day = _dayIndex + 1;
    // 钳制到当月实际天数（避免 2 月 31 日）
    final daysInMonth = DateTime(year, month + 1, 0).day;
    if (day > daysInMonth) day = daysInMonth;
    // 钳制到今天
    final candidate = DateTime(year, month, day);
    if (candidate.isAfter(now)) {
      year = now.year;
      month = now.month;
      day = now.day;
    }
    return DateTime(year, month, day);
  }

  Future<void> _next() async {
    if (_step < 3) {
      if (_step == 2 && !_generated) {
        await _generate();
        return;
      }
      _page.animateToPage(
        _step + 1,
        duration: AureaMotion.medium,
        curve: Curves.easeOut,
      );
      return;
    }
    await _finish(remind: false);
  }

  /// S3：灵物聚合 1.6s → 短暂 lit 预览 600ms → 回 dormant。
  Future<void> _generate() async {
    setState(() => _generating = true);

    final birthday = _birthdaySkipped ? null : BirthdayValidation.toKey(_selectedBirthday);
    final repo = ref.read(ritualRepositoryProvider);
    if (birthday != null) {
      await repo.setBirthday(birthday);
    }
    final profile = await repo.profile();
    final seed = profile?.seed ?? await repo.profileSeed();
    final objectId = profile?.objectId ?? 'ember';

    // 舞台只用来做一次聚合/lit 预览；业务代码只依赖契约，
    // 假舞台与视频轨都走同一条 setObject → reset → completeCharge 路径。
    final stage = ref.read(stageProvider);
    await stage.setObject(objectId, seed: seed);
    await stage.reset();
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    await stage.completeCharge();

    if (!mounted) return;
    setState(() {
      _generating = false;
      _generated = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await stage.reset();
  }

  Future<void> _finish({required bool remind}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final profileNotifier = ref.read(profileProvider.notifier);
      final name = _nameController.text.trim();
      if (name.isNotEmpty) {
        await profileNotifier.setObjectName(name);
      }
      // seed 变更（生日）后，仪式状态机需要用新 seed 重建
      ref.invalidate(ritualProvider);
      if (remind) {
        await _requestNotifications();
      }
      await profileNotifier.completeOnboarding();
      if (!mounted) return;
      context.go('/ritual');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestNotifications() async {
    final lines = await ref.read(notificationLinesProvider.future);
    final notifications = ref.read(notificationsProvider);
    final permission = await notifications.requestPermission();
    if (permission == NotificationPermission.granted) {
      final settings = await ref.read(notificationSettingsProvider.future);
      final time = settings.time;
      await notifications.scheduleDaily(time: time, lines: lines);
      await ref.read(notificationSettingsProvider.notifier).setEnabled(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _step = i),
                children: [
                  _hookStep(),
                  _birthdayStep(),
                  _nameStep(),
                  _notifyStep(),
                ],
              ),
            ),
            _footer(),
          ],
        ),
      ),
    );
  }

  Widget _hookStep() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ObjectPreview(objectId: 'ember', seed: 0, size: 220, glow: true),
          const SizedBox(height: AureaSpace.s8),
          const Text(
            'Something is waiting for you.',
            textAlign: TextAlign.center,
            style: AureaType.display,
          ),
        ],
      ),
    );
  }

  Widget _birthdayStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AureaSpace.pageInset),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'When were you born?',
            textAlign: TextAlign.center,
            style: AureaType.title,
          ),
          const SizedBox(height: AureaSpace.s3),
          const Text(
            'It shapes your object. Nothing else.',
            textAlign: TextAlign.center,
            style: AureaType.uiSmall,
          ),
          const SizedBox(height: AureaSpace.s8),
          SizedBox(
            height: 200,
            child: Row(
              children: [
                _wheel(
                  _yearScroll,
                  DateTime.now().year - _startYear + 1,
                  (i) => '${_startYear + i}',
                  (i) => _yearIndex = i,
                  expanded: true,
                ),
                _wheel(_monthScroll, 12, (i) => '${i + 1}', (i) => _monthIndex = i),
                _wheel(_dayScroll, 31, (i) => '${i + 1}', (i) => _dayIndex = i),
              ],
            ),
          ),
          const SizedBox(height: AureaSpace.s4),
          const Text(
            'Stays on this device. Never uploaded.',
            textAlign: TextAlign.center,
            style: AureaType.caption,
          ),
        ],
      ),
    );
  }

  Widget _wheel(
    FixedExtentScrollController controller,
    int count,
    String Function(int) label,
    void Function(int) onChanged, {
    bool expanded = false,
  }) {
    return Expanded(
      flex: expanded ? 2 : 1,
      child: CupertinoPicker(
        scrollController: controller,
        itemExtent: 40,
        looping: false,
        onSelectedItemChanged: (i) {
          onChanged(i);
          setState(() {});
        },
        children: [
          for (var i = 0; i < count; i++)
            Center(child: Text(label(i), style: AureaType.ui)),
        ],
      ),
    );
  }

  Widget _nameStep() {
    final profile = ref.watch(profileProvider);
    final seed = profile.value?.seed ?? 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AureaSpace.pageInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ObjectPreview(
              objectId: profile.value?.objectId ?? 'ember',
              seed: seed,
              size: 180,
              glow: _generated,
            ),
            const SizedBox(height: AureaSpace.s6),
            const Text('This is yours.', style: AureaType.title),
            const SizedBox(height: AureaSpace.s6),
            if (_generated)
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _nameController,
                  textAlign: TextAlign.center,
                  maxLength: 16,
                  style: AureaType.title,
                  decoration: const InputDecoration(
                    hintText: 'Name it.',
                    hintStyle: AureaType.title,
                    border: UnderlineInputBorder(
                      borderSide: BorderSide(color: AureaColors.lineStrong),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: AureaColors.goldCore),
                    ),
                    counterText: '',
                  ),
                  onSubmitted: (_) => unawaited(_finish(remind: false)),
                ),
              )
            else if (_generating)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: AureaColors.goldCore,
                  strokeWidth: 1.5,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _notifyStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AureaSpace.pageInset),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ObjectPreview(objectId: 'ember', seed: 0, size: 140),
          const SizedBox(height: AureaSpace.s8),
          const Text(
            'Want a nudge at 8:00?',
            textAlign: TextAlign.center,
            style: AureaType.title,
          ),
          const SizedBox(height: AureaSpace.s3),
          const Text(
            "One reminder a day. That's all we send.",
            textAlign: TextAlign.center,
            style: AureaType.uiSmall,
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AureaSpace.pageInset,
        AureaSpace.s3,
        AureaSpace.pageInset,
        AureaSpace.s5,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            child: AureaButton(
              label: switch (_step) {
                0 => 'Continue',
                1 => 'Continue',
                2 => _generated ? 'Continue' : 'Create my object',
                3 => 'Yes, remind me',
                _ => 'Continue',
              },
              onPressed: _busy || _generating
                  ? null
                  : () => _step == 3
                      ? unawaited(_finish(remind: true))
                      : unawaited(_next()),
            ),
          ),
          if (_step == 1)
            TextButton(
              onPressed: () {
                setState(() => _birthdaySkipped = true);
                unawaited(_next());
              },
              child: const Text('Skip', style: AureaType.uiSmall),
            ),
          if (_step == 3 && !_busy)
            TextButton(
              onPressed: () => unawaited(_finish(remind: false)),
              child: const Text('Not now', style: AureaType.uiSmall),
            ),
        ],
      ),
    );
  }
}
