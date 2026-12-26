import 'dart:ui';

import '../theme/app_theme.dart';
import '../ui.dart';

/// A frosted-glass surface.
///
/// [blur] enables a real backdrop blur. It's expensive on the web, so it's
/// reserved for floating chrome (navigation, toolbars); regular cards rely on
/// the already-soft background and a translucent fill.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 22,
    this.strong = false,
    this.blur = false,
    this.onTap,
    this.onLongPress,
    this.tint,
    this.borderColor,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool strong;
  final bool blur;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Optional colour wash (e.g. a subject's colour).
  final Color? tint;
  final Color? borderColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final shape = BorderRadius.circular(radius);
    final base = strong ? a.glassStrong : a.glass;

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        color: tint == null || a.highContrast ? base : null,
        gradient: tint != null && !a.highContrast
            ? LinearGradient(
                colors: [Color.alphaBlend(tint!.withValues(alpha: a.isDark ? 0.16 : 0.14), base), base],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        border: Border.all(color: borderColor ?? a.glassBorder, width: a.highContrast ? 2 : 1),
        boxShadow: a.highContrast
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: a.isDark ? 0.28 : 0.06),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: shape,
          hoverColor: a.textPrimary.withValues(alpha: 0.03),
          splashColor: a.accent.withValues(alpha: 0.12),
          highlightColor: a.accent.withValues(alpha: 0.05),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (blur && a.blur > 0) {
      content = ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: a.blur, sigmaY: a.blur), child: content),
      );
    }
    if (semanticLabel != null) {
      content = Semantics(label: semanticLabel, button: onTap != null, child: content);
    }
    return content;
  }
}

/// A pill-shaped label with a colour dot.
class GlassPill extends StatelessWidget {
  const GlassPill({super.key, required this.label, this.color, this.icon, this.dense = false});

  final String label;
  final Color? color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final c = color ?? a.accent;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: a.highContrast ? 0 : 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withValues(alpha: a.highContrast ? 1 : 0.35), width: a.highContrast ? 1.5 : 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: dense ? 12 : 14, color: c)
          else
            Container(width: 7, height: 7, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          SizedBox(width: dense ? 5 : 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: a.isDark || a.highContrast
                    ? Color.lerp(c, a.textPrimary, a.highContrast ? 1 : 0.35)
                    : Color.lerp(c, Colors.black, 0.35),
                fontSize: dense ? 11.5 : 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
