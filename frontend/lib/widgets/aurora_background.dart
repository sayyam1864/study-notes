import 'dart:math' as math;

import 'package:provider/provider.dart';

import '../state/settings_provider.dart';
import '../theme/app_theme.dart';
import '../ui.dart';

/// Deep background with slowly drifting colour blobs.
///
/// Blobs are painted as radial gradients rather than blurred shapes, which
/// looks the same but is far cheaper on the web renderer. Motion stops when
/// "Reduce motion" is on or the OS asks for fewer animations.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 40));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  void _syncMotion() {
    // Provider.of with listen:true re-runs this when settings change.
    final reduce = Provider.of<SettingsProvider>(context).reduceMotion ||
        MediaQuery.maybeDisableAnimationsOf(context) == true ||
        context.aurora.highContrast;
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [a.background, a.backgroundAlt, a.background],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!a.highContrast)
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  painter: _BlobPainter(t: _clock(), colors: a.blobs, dark: a.isDark),
                ),
              ),
            ),
          widget.child,
        ],
      ),
    );
  }
}

/// Phase derived from wall-clock time, so every page's background is in sync
/// (no visible jump when one page slides over another).
double _clock() => (DateTime.now().millisecondsSinceEpoch % 40000) / 40000;

class _BlobPainter extends CustomPainter {
  _BlobPainter({required this.t, required this.colors, required this.dark});

  final double t;
  final List<Color> colors;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = math.max(w, h);
    final angle = t * 2 * math.pi;
    final blobs = <(Offset, double, Color)>[
      (Offset(w * (0.15 + 0.08 * math.sin(angle)), h * (0.12 + 0.06 * math.cos(angle))), r * 0.55, colors[0]),
      (Offset(w * (0.88 + 0.06 * math.cos(angle * 1.3)), h * (0.30 + 0.10 * math.sin(angle))), r * 0.45, colors[1]),
      (Offset(w * (0.50 + 0.12 * math.sin(angle * 0.7)), h * (0.95 + 0.05 * math.cos(angle * 1.1))), r * 0.55, colors[2]),
    ];
    final strength = dark ? 0.32 : 0.55;
    for (final (center, radius, color) in blobs) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withValues(alpha: strength), color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_BlobPainter old) => old.t != t || old.colors != colors || old.dark != dark;
}
