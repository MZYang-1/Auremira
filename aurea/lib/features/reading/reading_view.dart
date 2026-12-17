import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Card, Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/text/line_breaker.dart';
import '../../core/tokens/aurea_colors.dart';
import '../../core/tokens/aurea_space.dart';
import '../../core/tokens/aurea_type.dart';
import '../../core/widgets/aurea_button.dart';
import '../../domain/models/card.dart';
import '../../domain/models/card_copy.dart';
import '../../domain/models/draw.dart';
import '../../domain/models/enums.dart';
import '../../domain/ritual/ritual_state.dart';
import 'card_face.dart';

/// 今日指引 —— "信件"式版式（前端详细设计 §9 S6）。
///
/// 关键设计：
/// - 主文案**逐行浮现**（每行 700ms `ease/decelerate`，行间 400ms，每行上移 8pt），
///   阅读节奏由产品控制，这是仪式感的主要来源
/// - 点击可加速（立即显示全部）
/// - 全部显示 **且** 停留 ≥3s 后 `Keep it` 才可用（最短停留由状态机强制）
/// - **不提供"再抽一次"**——每日一次是产品基石
/// - Reduce Motion：整段 400ms 淡入（设计规范 §10）
/// - 动态字号：主文案与行动建议参与缩放；超过 6 行时行动建议折叠为 `More`
class ReadingView extends ConsumerStatefulWidget {
  const ReadingView({super.key, required this.draw, this.onShare});

  final Draw draw;

  /// 分享入口。W4 分享卡片落地前传 null，链接不显示（不做假按钮）。
  final VoidCallback? onShare;

  @override
  ConsumerState<ReadingView> createState() => _ReadingViewState();
}

class _ReadingViewState extends ConsumerState<ReadingView> {
  final GlobalKey<_RevealLinesState> _revealKey = GlobalKey<_RevealLinesState>();
  bool _actionsExpanded = false;
  bool _readingRequested = false;

  @override
  void initState() {
    super.initState();
    _requestReadingStart();
  }

  /// 进入阅读页即开始计时（dwell 从主文案开始显示算起）。
  void _requestReadingStart() {
    if (_readingRequested) return;
    _readingRequested = true;
    final state = ref.read(ritualProvider);
    if (state.readingCompleted || state.phase == RitualPhase.reading) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(ritualProvider.notifier).readingStarted());
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ritualProvider);
    final deckAsync = ref.watch(deckProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context) ||
        state.reduceMotion;

    final deck = switch (deckAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final Card? card = deck?.cardById(widget.draw.cardId);
    final CardCopy? copy = deck?.copyById(widget.draw.copyId);
    if (card == null || copy == null) return const SizedBox.shrink();

    final scaler = MediaQuery.textScalerOf(context);
    final canKeep = state.readingCompleted && !widget.draw.isKept;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth =
            constraints.maxWidth - AureaSpace.pageInset * 2;
        final breaker = LineBreaker(
          style: AureaType.reading,
          maxWidth: contentWidth,
          textScaler: scaler,
        );
        final lines = breaker.breakLines(copy.text);
        final lineHeight = 36 * scaler.scale(1.0);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          // 点击加速：立即显示全部（最短停留仍由状态机强制）。
          // 注意必须是闭包：构建期 `_revealKey.currentState` 还是 null，
          // 直接取方法引用会得到 null，点击加速就永远失效。
          onTap: () => _revealKey.currentState?.revealAll(),
          child: DecoratedBox(
            // 文字压在已点亮的舞台之上：加一层由浅入深的暗场保证可读性
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCC050506),
                  Color(0xF2050506),
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // 信件正文可滚动：牌面 300pt + 文案 + 行动建议在标准 iPhone 上
                  // 会超过一屏，动态字号 1.4× 时更明显
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AureaSpace.pageInset,
                        vertical: AureaSpace.s5,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: _FloatingCard(
                              card: card,
                              draw: widget.draw,
                              reduceMotion: reduceMotion,
                            ),
                          ),
                          const SizedBox(height: AureaSpace.s5),
                          Center(
                            child: Text(
                              card.name.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: AureaType.cardName,
                            ),
                          ),
                          const SizedBox(height: AureaSpace.s3),
                          _OrientationRule(
                            orientation: widget.draw.orientation,
                          ),
                          const SizedBox(height: AureaSpace.s6),
                          _RevealLines(
                            key: _revealKey,
                            lines: lines,
                            lineHeight: lineHeight,
                            reduceMotion: reduceMotion,
                            instant: state.readingCompleted,
                            onAllShown: _onAllLinesShown,
                          ),
                          const SizedBox(height: AureaSpace.s5),
                          _Actions(
                            actions: copy.actions,
                            collapsed: lines.length > 6 && !_actionsExpanded,
                            onToggle: () => setState(
                              () => _actionsExpanded = !_actionsExpanded,
                            ),
                          ),
                          const SizedBox(height: AureaSpace.s5),
                        ],
                      ),
                    ),
                  ),
                  // 主操作固定在底部：读完之后不必先滚动找按钮
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AureaSpace.pageInset,
                      AureaSpace.s3,
                      AureaSpace.pageInset,
                      AureaSpace.s5,
                    ),
                    child: Column(
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: AureaButton(
                              label: 'Keep it',
                              onPressed: canKeep
                                  ? () => unawaited(
                                      ref
                                          .read(ritualProvider.notifier)
                                          .keepCard(),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        if (widget.onShare != null) ...[
                          const SizedBox(height: AureaSpace.s2),
                          Center(
                            child: AureaButton(
                              label: 'Share this card',
                              variant: AureaButtonVariant.textLink,
                              onPressed: canKeep ? widget.onShare : null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// 所有行已浮现 → 上报状态机（它会补足 3 秒最短停留）。
  void _onAllLinesShown() {
    if (!mounted) return;
    unawaited(ref.read(ritualProvider.notifier).completeReading());
  }
}

/// 卡牌悬浮 + 缓慢呼吸（设计规范 §9 S6）。
class _FloatingCard extends StatefulWidget {
  const _FloatingCard({
    required this.card,
    required this.draw,
    required this.reduceMotion,
  });

  final Card card;
  final Draw draw;
  final bool reduceMotion;

  @override
  State<_FloatingCard> createState() => _FloatingCardState();
}

class _FloatingCardState extends State<_FloatingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath;

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: AureaMotion.breathCycle,
    );
    if (!widget.reduceMotion) _breath.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _FloatingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion && _breath.isAnimating) {
      _breath.stop();
      _breath.value = 0.5;
    } else if (!widget.reduceMotion && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _breath,
      builder: (context, child) {
        // 呼吸幅度刻意很小：牌是"悬浮"，不是"跳动"
        final t = AureaMotion.breath.transform(_breath.value);
        return Transform.translate(
          offset: Offset(0, -3 + 6 * t),
          child: child,
        );
      },
      child: CardFace(card: widget.card, orientation: widget.draw.orientation),
    );
  }
}

/// 细金线 + 朝向标签（设计规范 §9 S6）。
class _OrientationRule extends StatelessWidget {
  const _OrientationRule({required this.orientation});

  final Orientation orientation;

  @override
  Widget build(BuildContext context) {
    final accent = orientation == Orientation.shadow
        ? AureaColors.accentShadow
        : AureaColors.accentUpright;
    final line = Container(
      width: 24,
      height: 1,
      color: accent.withValues(alpha: 0.6),
    );

    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          line,
          const SizedBox(width: AureaSpace.s3),
          Text(orientation.label, style: AureaType.micro.copyWith(color: accent)),
          const SizedBox(width: AureaSpace.s3),
          line,
        ],
      ),
    );
  }
}

/// 主文案逐行浮现。
class _RevealLines extends StatefulWidget {
  const _RevealLines({
    super.key,
    required this.lines,
    required this.lineHeight,
    required this.reduceMotion,
    required this.instant,
    required this.onAllShown,
  });

  final List<String> lines;

  /// 单行渲染高度（已含动态字号缩放），用于把 8pt 位移换算成比例
  final double lineHeight;

  final bool reduceMotion;

  /// 已读过（如从数据库恢复）：直接全部显示
  final bool instant;

  final VoidCallback onAllShown;

  @override
  State<_RevealLines> createState() => _RevealLinesState();
}

class _RevealLinesState extends State<_RevealLines> {
  static const Duration _lineFade = Duration(milliseconds: 700);
  static const Duration _lineGap = Duration(milliseconds: 400);
  static const Duration _fadeAll = Duration(milliseconds: 400);

  int _shown = 0;
  bool _allReported = false;
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant _RevealLines oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.lines, widget.lines) ||
        oldWidget.instant != widget.instant) {
      _start();
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
    super.dispose();
  }

  void _clearTimers() {
    for (final timer in _timers) {
      timer.cancel();
    }
    _timers.clear();
  }

  void _start() {
    _clearTimers();
    _allReported = false;

    if (widget.lines.isEmpty) {
      _shown = 0;
      _reportAll();
      return;
    }

    if (widget.instant) {
      setState(() => _shown = widget.lines.length);
      _reportAll();
      return;
    }

    if (widget.reduceMotion) {
      // 整段 400ms 淡入（设计规范 §10）
      setState(() => _shown = widget.lines.length);
      _timers.add(Timer(_fadeAll, _reportAll));
      return;
    }

    setState(() => _shown = 0);
    for (var i = 0; i < widget.lines.length; i++) {
      final delay = Duration(milliseconds: i * (_lineFade.inMilliseconds + _lineGap.inMilliseconds));
      _timers.add(
        Timer(delay, () {
          if (!mounted) return;
          setState(() => _shown = i + 1);
        }),
      );
    }
    final total = Duration(
      milliseconds:
          (widget.lines.length - 1) * (_lineFade.inMilliseconds + _lineGap.inMilliseconds) +
          _lineFade.inMilliseconds,
    );
    _timers.add(Timer(total, _reportAll));
  }

  void _reportAll() {
    if (_allReported) return;
    _allReported = true;
    widget.onAllShown();
  }

  /// 点击加速：立即显示全部（最短停留仍由状态机补足）。
  void revealAll() {
    if (_shown >= widget.lines.length && _allReported) return;
    _clearTimers();
    if (!mounted) return;
    setState(() => _shown = widget.lines.length);
    _reportAll();
  }

  @override
  Widget build(BuildContext context) {
    final offset = 8 / (widget.lineHeight <= 0 ? 36 : widget.lineHeight);

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < widget.lines.length; i++)
          AnimatedOpacity(
            // 供测试逐行断言（也便于真机排查时定位某一行）
            key: ValueKey('reading-line-$i'),
            opacity: i < _shown ? 1.0 : 0.0,
            duration: widget.reduceMotion ? _fadeAll : _lineFade,
            curve: AureaMotion.decelerate,
            child: AnimatedSlide(
              offset: i < _shown ? Offset.zero : Offset(0, offset),
              duration: widget.reduceMotion ? _fadeAll : _lineFade,
              curve: AureaMotion.decelerate,
              child: Text(
                widget.lines[i],
                textAlign: TextAlign.center,
                style: AureaType.reading,
              ),
            ),
          ),
      ],
    );

    // 读屏用户不应逐行等待：整段一次性可读
    return Semantics(
      label: widget.lines.join(' '),
      child: ExcludeSemantics(child: column),
    );
  }
}

/// 三条行动建议：左对齐，`·` 细点作项目符号（不用数字编号）。
class _Actions extends StatelessWidget {
  const _Actions({
    required this.actions,
    required this.collapsed,
    required this.onToggle,
  });

  final List<String> actions;

  /// 主文案超过 6 行时折叠（设计规范 §3.3）
  final bool collapsed;

  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (collapsed) {
      return Center(
        child: AureaButton(
          label: 'More',
          variant: AureaButtonVariant.textLink,
          onPressed: onToggle,
          semanticLabel: 'Show three things to try',
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final action in actions)
          Padding(
            padding: const EdgeInsets.only(bottom: AureaSpace.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AureaSpace.s2),
                  child: Container(
                    width: 3,
                    height: 3,
                    decoration: const BoxDecoration(
                      color: AureaColors.goldCore,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: AureaSpace.s3),
                Expanded(child: Text(action, style: AureaType.action)),
              ],
            ),
          ),
      ],
    );
  }
}
