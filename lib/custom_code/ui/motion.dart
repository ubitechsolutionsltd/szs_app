import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

/// True when the user asked the system for less motion; looping and entrance animations then stay still.
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Sinks slightly under the finger. Only listens to pointers, so the child keeps its own tap handling.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = 0.96, this.enabled = true});

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (mounted && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: widget.enabled ? (_) => _set(true) : null,
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: Duration(milliseconds: _down ? 90 : 260),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      );
}

/// Fades and rises into place once, when first built. [index] staggers neighbours.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0, this.offset = const Offset(0, 22)});

  final Widget child;
  final int index;
  final Offset offset;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _step = 60;
  static const _move = 440;

  late final int _delay = widget.index.clamp(0, 8) * _step;
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: _delay + _move));
  late final Animation<double> _t =
      CurvedAnimation(parent: _c, curve: Interval(_delay / (_delay + _move), 1, curve: Curves.easeOutCubic));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    reduceMotion(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _t,
        child: AnimatedBuilder(
          animation: _t,
          builder: (_, child) => Transform.translate(offset: widget.offset * (1 - _t.value), child: child),
          child: widget.child,
        ),
      );
}

/// Rebuilds [builder] with a value that loops 0..1 while [active]; rests at 0 with reduced motion.
class LoopBuilder extends StatefulWidget {
  const LoopBuilder({super.key, required this.duration, required this.builder, this.active = true, this.child});

  final Duration duration;
  final bool active;
  final Widget? child;
  final Widget Function(BuildContext context, double t, Widget? child) builder;

  @override
  State<LoopBuilder> createState() => _LoopBuilderState();
}

class _LoopBuilderState extends State<LoopBuilder> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  void _sync() {
    if (widget.active && !reduceMotion(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant LoopBuilder old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _c, builder: (context, child) => widget.builder(context, _c.value, child), child: widget.child);
}

/// Little equaliser: bars dance while [playing] and settle to dots when paused.
class SoundBars extends StatelessWidget {
  const SoundBars({super.key, this.playing = true, this.color = Colors.white, this.size = 20, this.bars = 4});

  final bool playing;
  final Color color;
  final double size;
  final int bars;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: LoopBuilder(
            duration: const Duration(milliseconds: 1400),
            active: playing,
            builder: (_, t, __) => CustomPaint(painter: _BarsPainter(t, playing, color, bars)),
          ),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.t, this.playing, this.color, this.bars);

  final double t;
  final bool playing;
  final Color color;
  final int bars;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / bars;
    final paint = Paint()..color = color;
    for (var i = 0; i < bars; i++) {
      // Whole-number speeds keep the loop seamless.
      final wave = math.sin(2 * math.pi * (t * (1 + i % 3) + i * 0.27)).abs();
      final h = size.height * (playing ? 0.28 + 0.72 * wave : 0.2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(i * slot + slot * 0.18, (size.height - h) / 2, slot * 0.64, h), Radius.circular(slot)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.t != t || old.playing != playing || old.color != color;
}

/// Number that counts up on first build and rolls to every new value.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final format = NumberFormat.decimalPattern('en');
    if (reduceMotion(context)) return Text(format.format(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(format.format(v.round()), semanticsLabel: '$value', style: style),
    );
  }
}

/// Sound rings spreading out from [child].
class SoundRings extends StatelessWidget {
  const SoundRings({super.key, required this.child, this.color = Colors.white, this.active = true, this.reach = 70, this.radius});

  final Widget child;
  final Color color;
  final bool active;

  /// How far past the child's edge the rings travel.
  final double reach;

  /// Corner radius of the child; null for a circle.
  final double? radius;

  @override
  Widget build(BuildContext context) => LoopBuilder(
        duration: const Duration(milliseconds: 3200),
        active: active,
        builder: (_, t, child) => CustomPaint(painter: active ? _RingsPainter(t, color, reach, radius) : null, child: child),
        child: child,
      );
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t, this.color, this.reach, this.radius);

  final double t;
  final Color color;
  final double reach;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      final rect = (Offset.zero & size).inflate(p * reach);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular((radius ?? size.shortestSide / 2) + p * reach)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * (1 - p) + 0.6
          ..color = color.withValues(alpha: 0.42 * (1 - p) * math.min(1, p * 6)),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t || old.color != color;
}
