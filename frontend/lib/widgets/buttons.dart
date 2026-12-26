import '../theme/app_theme.dart';
import '../ui.dart';

enum ButtonTone { primary, danger }

/// Gradient call-to-action button.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.tone = ButtonTone.primary,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final ButtonTone tone;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final enabled = onPressed != null && !loading;
    final gradient = tone == ButtonTone.danger
        ? LinearGradient(colors: [a.danger, Color.lerp(a.danger, Colors.black, 0.15)!])
        : a.accentGradient;
    final radius = BorderRadius.circular(compact ? 12 : 14);

    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: a.onAccent),
          )
        else if (icon != null)
          Icon(icon, size: compact ? 18 : 20, color: a.onAccent),
        if (loading || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: a.onAccent,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 14 : 15,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled || loading ? 1 : 0.5,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: radius,
            border: a.highContrast ? Border.all(color: a.glassBorder, width: 2) : null,
            boxShadow: a.highContrast || !enabled
                ? null
                : [
                    BoxShadow(
                      color: (tone == ButtonTone.danger ? a.danger : a.accent).withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: enabled ? onPressed : null,
              borderRadius: radius,
              splashColor: Colors.white24,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 22, vertical: compact ? 10 : 15),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Translucent secondary button.
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    this.compact = false,
    this.color,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final bool compact;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final fg = color ?? a.textPrimary;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: compact ? 18 : 20, color: fg),
      label: Text(label, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        backgroundColor: a.glass,
        minimumSize: expand ? const Size.fromHeight(48) : null,
        side: BorderSide(color: color?.withValues(alpha: 0.5) ?? a.glassBorder, width: a.highContrast ? 2 : 1),
        padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20, vertical: compact ? 12 : 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(compact ? 12 : 14)),
        textStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: compact ? 14 : 15),
      ),
    );
  }
}

/// Round glass icon button with a tooltip (doubles as the accessible label).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.size = 42,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Ink(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? a.accent.withValues(alpha: 0.2) : a.glass,
                border: Border.all(color: active ? a.accent.withValues(alpha: 0.6) : a.glassBorder, width: a.highContrast ? 2 : 1),
              ),
              child: Icon(icon, size: size * 0.48, color: color ?? (active ? a.accent : a.textSecondary)),
            ),
          ),
        ),
      ),
    );
  }
}
