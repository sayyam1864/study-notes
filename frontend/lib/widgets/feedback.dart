import '../theme/app_theme.dart';
import '../ui.dart';
import 'buttons.dart';
import 'glass.dart';

enum ToastType { success, error, info }

/// Show a glass toast at the bottom of the screen.
void showToast(BuildContext context, String message, {ToastType type = ToastType.success, SnackBarAction? action}) {
  final a = context.aurora;
  final (icon, color) = switch (type) {
    ToastType.success => (Icons.check_circle_rounded, a.success),
    ToastType.error => (Icons.error_rounded, a.danger),
    ToastType.info => (Icons.info_rounded, a.accent),
  };
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: Duration(milliseconds: type == ToastType.error ? 5000 : 3000),
        padding: EdgeInsets.zero,
        content: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: GlassPanel(
              strong: true,
              blur: true,
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              borderColor: color.withValues(alpha: 0.5),
              child: Row(
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(message, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w500)),
                  ),
                  if (action != null)
                    TextButton(
                      onPressed: () {
                        messenger.hideCurrentSnackBar();
                        action.onPressed();
                      },
                      child: Text(action.label),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
}

/// Ask the user to confirm an action. Returns true if confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  IconData? icon,
}) async {
  final a = context.aurora;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon == null
          ? null
          : Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (destructive ? a.danger : a.accent).withValues(alpha: 0.15),
              ),
              child: Icon(icon, color: destructive ? a.danger : a.accent, size: 28),
            ),
      title: Text(title, textAlign: icon == null ? TextAlign.start : TextAlign.center),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Text(message, textAlign: icon == null ? TextAlign.start : TextAlign.center),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        PrimaryButton(
          label: confirmLabel,
          compact: true,
          tone: destructive ? ButtonTone.danger : ButtonTone.primary,
          onPressed: () => Navigator.pop(ctx, true),
        ),
      ],
    ),
  );
  return result ?? false;
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    final content = Padding(
      padding: const EdgeInsets.all(32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient:
                    a.highContrast ? null : RadialGradient(colors: [a.accent.withValues(alpha: 0.30), a.accent2.withValues(alpha: 0.05)]),
                border: Border.all(color: a.glassBorder, width: a.highContrast ? 2 : 1),
              ),
              child: Icon(icon, size: 42, color: a.textPrimary),
            ),
            const SizedBox(height: 22),
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(message, style: text.bodyMedium, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 22), action!],
          ],
        ),
      ),
    );
    // In a fixed-height area (e.g. a Scaffold body) scroll rather than overflow
    // when the window is short or the text size is large.
    return LayoutBuilder(
      builder: (context, c) => Center(
        child: c.hasBoundedHeight ? SingleChildScrollView(child: content) : content,
      ),
    );
  }
}

/// Centres [child] in the viewport space left below the preceding slivers.
/// Unlike SliverFillRemaining it never overflows: when there is not enough
/// room it simply takes the child's height and the page scrolls.
class SliverCenterFill extends StatelessWidget {
  const SliverCenterFill({super.key, required this.child, this.trailingExtent = 0});

  final Widget child;

  /// Height of slivers that follow (e.g. bottom-nav clearance).
  final double trailingExtent;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(builder: (context, c) {
        final space = c.viewportMainAxisExtent - c.precedingScrollExtent - trailingExtent;
        return SliverToBoxAdapter(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: space < 0 ? 0 : space),
            child: Center(child: child),
          ),
        );
      });
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load your notes",
        message: message,
        action: GhostButton(label: 'Try again', icon: Icons.refresh_rounded, onPressed: onRetry),
      );
}

/// Pulsing placeholder shown while content loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = 8});

  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: a.textPrimary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class NoteCardSkeleton extends StatelessWidget {
  const NoteCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const GlassPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Skeleton(width: 80, height: 18, radius: 99),
            SizedBox(height: 16),
            Skeleton(width: 180, height: 20),
            SizedBox(height: 12),
            Skeleton(height: 12),
            SizedBox(height: 8),
            Skeleton(height: 12),
            SizedBox(height: 8),
            Skeleton(width: 120, height: 12),
          ],
        ),
      );
}
