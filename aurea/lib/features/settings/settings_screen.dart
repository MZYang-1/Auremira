import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../platform/notifications.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../domain/models/enums.dart';

/// 设置页（前端详细设计 §9 S10）。
///
/// 分组列表（深色 inset grouped）：Daily reminder / Experience / Collection /
/// About / Data。**不设账户登录**（§23 决策 22）——无登录项。
///
/// Restore purchases / Erase everything 走可注入回调，未注入时按钮禁用并给出
/// 说明，避免"点了没反应"的假交互（同 PaywallSheet 的处理）。
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.restoreHandler,
    this.onErased,
    this.version = '1.0.0',
  });

  /// M2 的 StoreKit 2 层注入；返回 true 表示恢复成功。
  final Future<bool> Function()? restoreHandler;

  /// 清空数据后的跳转。缺省用路由回启动页；测试可注入避免依赖 GoRouter。
  final VoidCallback? onErased;

  /// 展示用版本号；生产由 `String.fromEnvironment` 注入。
  final String version;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _eraseBusy = false;

  Future<void> _onTimeChanged(BuildContext context) async {
    final current = await ref.read(notificationSettingsProvider.future);
    if (!context.mounted) return;
    final parts = current.time.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 8,
        minute: int.tryParse(parts[1]) ?? 0,
      ),
    );
    if (picked == null || !context.mounted) return;
    final time = '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    await ref.read(notificationSettingsProvider.notifier).setTime(time);

    // 重排时机：用户改时间（§15）。重排失败不阻断设置保存。
    await _rescheduleNotifications();
  }

  Future<void> _rescheduleNotifications() async {
    final settings = await ref.read(notificationSettingsProvider.future);
    if (!settings.enabled) return;
    final lines = await ref.read(notificationLinesProvider.future);
    await ref.read(notificationsProvider).scheduleDaily(
      time: settings.time,
      lines: lines,
    );
  }

  Future<void> _toggleReminder(bool value) async {
    await ref.read(notificationSettingsProvider.notifier).setEnabled(value);
    if (value) {
      final permission = await ref.read(notificationsProvider).getPermission();
      if (permission == NotificationPermission.granted) {
        await _rescheduleNotifications();
      }
    }
  }

  Future<void> _confirmErase(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AureaColors.bgElevated,
        title: Text('Erase everything?', style: AureaType.title),
        content: Text(
          'This removes your draw history, settings, and unlocks from this device. '
          'Purchases can be restored by downloading the app again and choosing '
          'Restore purchases. This cannot be undone.',
          style: AureaType.uiSmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Erase', style: AureaType.ui.copyWith(color: AureaColors.stateError)),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    setState(() => _eraseBusy = true);
    try {
      await ref.read(eraseAllProvider)();
      if (!context.mounted) return;
      final onErased = widget.onErased;
      if (onErased != null) {
        onErased();
      } else {
        ref.invalidate(routerProvider);
        context.go('/');
      }
    } finally {
      if (mounted) setState(() => _eraseBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final experienceAsync = ref.watch(experienceSettingsProvider);
    final reminderAsync = ref.watch(notificationSettingsProvider);
    final legalAsync = ref.watch(legalCopyProvider);

    return Scaffold(
      backgroundColor: AureaColors.bgVoid,
      appBar: AppBar(
        backgroundColor: AureaColors.bgVoid,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AureaColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Done',
        ),
        title: Text('Settings', style: AureaType.title),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AureaSpace.s5,
          AureaSpace.s4,
          AureaSpace.s5,
          AureaSpace.s8,
        ),
        children: [
          _Section(
            title: 'Daily reminder',
            children: [
              _ToggleRow(
                label: 'Daily reminder',
                value: reminderAsync.value?.enabled ?? false,
                onChanged: (v) => unawaited(_toggleReminder(v)),
              ),
              _ActionRow(
                label: 'Reminder time',
                trailing: reminderAsync.value?.time ?? '08:00',
                enabled: reminderAsync.value?.enabled ?? false,
                onTap: () => unawaited(_onTimeChanged(context)),
              ),
            ],
          ),
          _Section(
            title: 'Experience',
            children: [
              _ToggleRow(
                label: 'Haptics',
                value: experienceAsync.value?.hapticsEnabled ?? true,
                onChanged: (v) => unawaited(
                  ref.read(experienceSettingsProvider.notifier).setHapticsEnabled(v),
                ),
              ),
              _ToggleRow(
                label: 'Sound',
                value: experienceAsync.value?.soundEnabled ?? true,
                onChanged: (v) => unawaited(
                  ref.read(experienceSettingsProvider.notifier).setSoundEnabled(v),
                ),
              ),
              _ReduceMotionRow(
                mode: experienceAsync.value?.reduceMotionMode ?? ReduceMotionMode.system,
                onChanged: (m) => unawaited(
                  ref.read(experienceSettingsProvider.notifier).setReduceMotionMode(m),
                ),
              ),
            ],
          ),
          _Section(
            title: 'Collection',
            children: [
              _ActionRow(
                label: 'Restore purchases',
                enabled: widget.restoreHandler != null,
                onTap: widget.restoreHandler == null
                    ? null
                    : () => unawaited(_restore()),
              ),
            ],
          ),
          _Section(
            title: 'About',
            children: [
              _InfoRow(label: 'Version', trailing: widget.version),
              _LegalRow(
                label: 'Privacy Policy',
                text: legalAsync.value?.privacyPolicy,
              ),
              _LegalRow(label: 'Terms', text: legalAsync.value?.terms),
              if (legalAsync.value != null)
                _Disclaimer(text: legalAsync.value!.disclaimer),
            ],
          ),
          _Section(
            title: 'Data',
            children: [
              _ActionRow(
                label: 'Erase everything',
                destructive: true,
                enabled: !_eraseBusy,
                onTap: () => unawaited(_confirmErase(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _restore() async {
    final handler = widget.restoreHandler;
    if (handler == null) return;
    final ok = await handler();
    if (!mounted || !ok) return;
    ref.invalidate(entitlementsProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Purchases restored.')),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AureaSpace.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AureaSpace.s3,
              vertical: AureaSpace.s2,
            ),
            child: Text(title.toUpperCase(), style: AureaType.micro),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AureaColors.bgSurface,
              borderRadius: BorderRadius.circular(AureaRadius.group),
            ),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _RowBase extends StatelessWidget {
  const _RowBase({
    required this.label,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.destructive = false,
  });

  final String label;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? AureaColors.textTertiary
        : destructive
        ? AureaColors.stateError
        : AureaColors.textPrimary;
    return Semantics(
      button: onTap != null,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AureaSpace.s4,
            vertical: AureaSpace.s3,
          ),
          child: Row(
            children: [
              Expanded(child: Text(label, style: AureaType.ui.copyWith(color: color))),
              if (trailing != null)
                DefaultTextStyle(
                  style: AureaType.uiSmall.copyWith(
                    color: enabled ? AureaColors.textSecondary : AureaColors.textTertiary,
                  ),
                  child: trailing!,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _RowBase(
      label: label,
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeTrackColor: AureaColors.goldCore,
        activeThumbColor: AureaColors.textOnGold,
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.label,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.destructive = false,
  });

  final String label;
  final String? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return _RowBase(
      label: label,
      enabled: enabled,
      destructive: destructive,
      onTap: onTap,
      trailing: trailing == null ? null : Text(trailing!),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.trailing});

  final String label;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return _RowBase(label: label, trailing: Text(trailing));
  }
}

class _ReduceMotionRow extends StatelessWidget {
  const _ReduceMotionRow({required this.mode, required this.onChanged});

  final ReduceMotionMode mode;
  final ValueChanged<ReduceMotionMode> onChanged;

  @override
  Widget build(BuildContext context) {
    // 标签来自 enum.name（R21：不写字面量当 UI 文案）
    final labels = ReduceMotionMode.values;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AureaSpace.s4,
        vertical: AureaSpace.s3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reduce Motion', style: AureaType.ui),
          const SizedBox(height: AureaSpace.s2),
          Row(
            children: [
              for (final m in labels)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: m == labels.last ? 0 : AureaSpace.s1,
                    ),
                    child: GestureDetector(
                      onTap: () => onChanged(m),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: AureaSpace.s2),
                        decoration: BoxDecoration(
                          color: m == mode
                              ? AureaColors.goldCore.withValues(alpha: 0.12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(AureaRadius.input),
                          border: Border.all(
                            color: m == mode
                                ? AureaColors.goldCore
                                : AureaColors.lineStrong,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          m.name.toUpperCase(),
                          style: AureaType.micro.copyWith(
                            color: m == mode
                                ? AureaColors.goldCore
                                : AureaColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegalRow extends StatelessWidget {
  const _LegalRow({required this.label, required this.text});

  final String label;
  final String? text;

  @override
  Widget build(BuildContext context) {
    return _RowBase(
      label: label,
      trailing: const Icon(
        Icons.chevron_right,
        color: AureaColors.textSecondary,
        size: 18,
      ),
      onTap: text == null
          ? null
          : () => showModalBottomSheet<void>(
              context: context,
              backgroundColor: AureaColors.bgSurface,
              isScrollControlled: true,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(AureaRadius.sheet),
                ),
              ),
              builder: (_) => _LegalSheet(title: label, body: text!),
            ),
    );
  }
}

class _LegalSheet extends StatelessWidget {
  const _LegalSheet({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AureaSpace.s5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AureaType.title),
            const SizedBox(height: AureaSpace.s4),
            Text(body, style: AureaType.uiSmall),
          ],
        ),
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AureaSpace.s3,
        AureaSpace.s4,
        AureaSpace.s3,
        0,
      ),
      child: Text(text, style: AureaType.caption),
    );
  }
}
