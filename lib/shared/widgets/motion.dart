import 'package:flutter/material.dart';

/// Shared motion tokens: one rhythm for the whole app.
class AppMotion {
  /// Press feedback and small state changes.
  static const Duration fast = Duration(milliseconds: 140);

  /// Content replacement and chip/selection changes.
  static const Duration base = Duration(milliseconds: 240);

  /// A whole group of content arriving on screen.
  static const Duration group = Duration(milliseconds: 620);

  /// Arriving content decelerates; leaving content accelerates.
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
}

/// Plays one short entrance for the content it wraps: each [EntranceItem]
/// below fades in and rises a few pixels, in the order of its index.
///
/// The animation runs once when the group appears, and again only when
/// [trigger] changes (a new filter, a new list). Items built later, while
/// scrolling, appear in their final state: nothing fades in on scroll.
/// With "reduce motion" enabled, everything is shown at once.
class EntranceGroup extends StatefulWidget {
  const EntranceGroup({super.key, required this.child, this.trigger});
  final Widget child;
  final Object? trigger;

  @override
  State<EntranceGroup> createState() => _EntranceGroupState();
}

class _EntranceGroupState extends State<EntranceGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.group,
  );
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void didUpdateWidget(EntranceGroup old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !_reduce) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _EntranceScope(animation: _c, child: widget.child);
}

class _EntranceScope extends InheritedWidget {
  const _EntranceScope({required this.animation, required super.child});
  final Animation<double> animation;

  @override
  bool updateShouldNotify(_EntranceScope old) => animation != old.animation;
}

/// One piece of an [EntranceGroup]. Outside a group it is just its child.
class EntranceItem extends StatelessWidget {
  const EntranceItem({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  /// Items past this rank arrive with the last wave instead of queueing.
  static const int _maxStaggered = 6;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_EntranceScope>();
    if (scope == null) return child;
    final start = index.clamp(0, _maxStaggered) * 0.08;
    // A driven tween holds no listener, so nothing has to be disposed here.
    final curved = scope.animation.drive(
      CurveTween(curve: Interval(start, start + 0.5, curve: AppMotion.enter)),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// [AnimatedSize], or nothing at all with "reduce motion": a zero duration
/// makes Flutter resize the box while it is being laid out, which asserts.
class SmoothSize extends StatelessWidget {
  const SmoothSize({
    super.key,
    this.alignment = Alignment.center,
    required this.child,
  });
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: AppMotion.base,
          curve: AppMotion.enter,
          alignment: alignment,
          child: child,
        );
}

/// A small "pop" when [child] first appears. Give it a key that changes with
/// the value (a count, a selected state) to replay it on every change.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(
      begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0.6,
      end: 1,
    ),
    duration: AppMotion.base,
    curve: AppMotion.enter,
    builder: (context, scale, child) =>
        Transform.scale(scale: scale, child: child),
    child: child,
  );
}

/// Two rings leave [child] and fade: "this is the live one". Played when
/// [active] turns true and each time [trigger] changes (a fresh server read),
/// then it rests: nothing loops. Silent with "reduce motion" on.
class Ripple extends StatefulWidget {
  const Ripple({
    super.key,
    required this.child,
    required this.color,
    this.active = true,
    this.trigger,
  });
  final Widget child;
  final Color color;
  final bool active;
  final Object? trigger;

  @override
  State<Ripple> createState() => _RippleState();
}

class _RippleState extends State<Ripple> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _started = false;

  void _play() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _play();
    }
  }

  @override
  void didUpdateWidget(Ripple old) {
    super.didUpdateWidget(old);
    if (!old.active || old.trigger != widget.trigger) _play();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RipplePainter(_c, widget.color),
    child: widget.child,
  );
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.animation, this.color) : super(repaint: animation);
  final Animation<double> animation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The second ring leaves a beat after the first.
    for (final delay in const [0.0, 0.3]) {
      final p = ((animation.value - delay) / 0.7).clamp(0.0, 1.0);
      if (p == 0 || p == 1) continue;
      canvas.drawCircle(
        size.center(Offset.zero),
        size.shortestSide / 2 + 10 * AppMotion.enter.transform(p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: 0.5 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.color != color;
}

/// Route transition for pushed detail screens: the new page fades in while
/// rising a few pixels (a vertical shared-axis feel), and leaves the same way.
/// With "reduce motion" on, only the fade remains.
Widget riseTransition(
  BuildContext context,
  Animation<double> animation,
  Widget child,
) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: AppMotion.enter,
    // Played backwards, the flipped curve accelerates the page out.
    reverseCurve: AppMotion.exit.flipped,
  );
  if (MediaQuery.disableAnimationsOf(context)) {
    return FadeTransition(opacity: curved, child: child);
  }
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    ),
  );
}

/// Route transition between tabs: a quick fade-through with a slight zoom.
Widget fadeThroughTransition(
  BuildContext context,
  Animation<double> animation,
  Widget child,
) {
  final curved = CurvedAnimation(parent: animation, curve: AppMotion.enter);
  if (MediaQuery.disableAnimationsOf(context)) {
    return FadeTransition(opacity: curved, child: child);
  }
  return FadeTransition(
    opacity: curved,
    child: ScaleTransition(
      scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
      child: child,
    ),
  );
}

/// Press feedback for tappable cards: the card eases down to 97 % while a
/// finger is on it and eases back on release. It only listens to the
/// pointer, so the card's own tap handling is untouched.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  void _set(bool value) {
    if (!widget.enabled || _down == value) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down && !reduce ? 0.97 : 1,
        duration: _down ? AppMotion.fast : AppMotion.base,
        curve: AppMotion.enter,
        child: widget.child,
      ),
    );
  }
}

/// An amount that rolls to its new value like an odometer: up from below
/// when it grows, down from above when it shrinks, so the direction of a
/// price change reads at a glance ("prix recalculé à chaque choix"). Both
/// lines move together by one full line and stay opaque, so the amount is
/// legible in every frame. A change during the roll continues from where the
/// lines are. With "reduce motion" on, the new value replaces the old at once.
class RollingAmount extends StatefulWidget {
  const RollingAmount({super.key, required this.value, required this.child});

  /// Drives the direction; [child] shows it.
  final int value;
  final Widget child;

  @override
  State<RollingAmount> createState() => _RollingAmountState();
}

class _RollingAmountState extends State<RollingAmount>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: AppMotion.base,
    value: 1,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: AppMotion.enter,
  );

  Widget? _outgoing;

  /// Line offsets at the start of the roll: incoming from [_inFrom] to 0,
  /// outgoing from [_outFrom] by the same distance.
  double _inFrom = 0;
  double _outFrom = 0;

  @override
  void didUpdateWidget(RollingAmount old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _outgoing = null;
      _c.value = 1;
      return;
    }
    // The line on screen now leaves from where it is, in the new direction.
    final dir = widget.value > old.value ? 1.0 : -1.0;
    _outFrom = _inFrom * (1 - _t.value);
    _outgoing = old.child;
    // Locked one line away from the leaving line, so nothing vanishes and
    // no gap opens when a change interrupts the roll.
    _inFrom = _outFrom + dir;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedBuilder(
        animation: _t,
        child: widget.child,
        builder: (context, child) {
          final t = _t.value;
          final outgoing = _outgoing;
          if (outgoing == null || _c.isCompleted) return child!;
          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              FractionalTranslation(
                translation: Offset(0, _outFrom - _inFrom * t),
                child: ExcludeSemantics(child: outgoing),
              ),
              FractionalTranslation(
                translation: Offset(0, _inFrom * (1 - t)),
                child: child,
              ),
            ],
          );
        },
      ),
    );
  }
}
