import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../state/auth_provider.dart';
import '../state/notes_store.dart';
import '../theme/app_theme.dart';
import '../ui.dart';
import 'buttons.dart';
import 'feedback.dart';
import 'glass.dart';
import 'subject_widgets.dart';

/// Breakpoints shared by the shell and pages.
class Breakpoints {
  static const double rail = 720;
  static const double sidebar = 1100;

  static bool isMobile(BuildContext context) => MediaQuery.sizeOf(context).width < rail;
}

/// Focus node for the notes search box, so Ctrl+K / "/" can jump to it.
final searchFocusNode = FocusNode(debugLabel: 'notes-search');

class _Dest {
  const _Dest(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const _destinations = [
  _Dest('Notes', Icons.sticky_note_2_outlined, Icons.sticky_note_2_rounded),
  _Dest('Favourites', Icons.star_outline_rounded, Icons.star_rounded),
  _Dest('Subjects', Icons.folder_outlined, Icons.folder_rounded),
  _Dest('Shared', Icons.people_outline_rounded, Icons.people_rounded),
  _Dest('Settings', Icons.tune_outlined, Icons.tune_rounded),
];

/// Persistent navigation around the main sections.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  @override
  void initState() {
    super.initState();
    // loadAll() notifies listeners immediately, which is not allowed while
    // the tree is still building, so start it once this frame is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = context.read<NotesStore>();
      if (!store.loaded && !store.loading) store.loadAll();
    });
  }

  void _go(int index) => widget.shell.goBranch(index, initialLocation: index == widget.shell.currentIndex);

  void _newNote() {
    final subject = GoRouterState.of(context).uri.queryParameters['subject'];
    context.push(subject != null && subject != 'none' ? '/notes/new?subject=$subject' : '/notes/new');
  }

  void _focusSearch() {
    if (widget.shell.currentIndex != 0) _go(0);
    WidgetsBinding.instance.addPostFrameCallback((_) => searchFocusNode.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final index = widget.shell.currentIndex;

    final body = width < Breakpoints.rail
        ? Stack(
            children: [
              Positioned.fill(child: widget.shell),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(top: false, child: _BottomBar(index: index, onSelect: _go, onNew: _newNote)),
              ),
            ],
          )
        : Row(
            children: [
              _Sidebar(index: index, expanded: width >= Breakpoints.sidebar, onSelect: _go, onNew: _newNote),
              Expanded(child: widget.shell),
            ],
          );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): _newNote,
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): _newNote,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _focusSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _focusSearch,
      },
      child: Focus(autofocus: true, child: Scaffold(body: body)),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.index, required this.expanded, required this.onSelect, required this.onNew});

  final int index;
  final bool expanded;
  final ValueChanged<int> onSelect;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final store = context.watch<NotesStore>();
    final auth = context.watch<AuthProvider>();
    final counts = [store.notes.length, store.favoriteCount, store.subjects.length, store.shared.length, null];
    final activeSubject = GoRouterState.of(context).uri.queryParameters['subject'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: expanded ? 264 : 76,
        child: GlassPanel(
          blur: true,
          strong: true,
          radius: 26,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 14 : 10, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Brand(expanded: expanded),
              const SizedBox(height: 22),
              if (expanded)
                PrimaryButton(label: 'New note', icon: Icons.add_rounded, onPressed: onNew, expand: true)
              else
                Center(child: _RoundAdd(onPressed: onNew)),
              const SizedBox(height: 18),
              // Nav links and subjects scroll together, so a short window
              // never squeezes the brand, the New note button or the user tile.
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    for (var i = 0; i < _destinations.length; i++)
                      _NavItem(
                        dest: _destinations[i],
                        selected: i == index && !(i == 0 && activeSubject != null && expanded),
                        expanded: expanded,
                        count: counts[i],
                        onTap: () => onSelect(i),
                      ),
                    if (expanded) ...[
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text('SUBJECTS',
                                  style: TextStyle(color: a.textMuted, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () async {
                                final id = await showSubjectEditor(context);
                                if (id != null && context.mounted) context.go('/notes?subject=$id');
                              },
                              child: Tooltip(message: 'New subject', child: Icon(Icons.add_rounded, size: 18, color: a.textMuted)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (store.subjects.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          child: Text('Group notes by course, e.g. "HCI" or "Databases".', style: Theme.of(context).textTheme.bodySmall),
                        )
                      else
                        for (final s in store.subjects)
                          _SubjectLink(
                            name: s.name,
                            color: hexColor(s.color),
                            count: s.noteCount,
                            selected: index == 0 && activeSubject == '${s.id}',
                            onTap: () => context.go('/notes?subject=${s.id}'),
                          ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _UserTile(
                  expanded: expanded,
                  name: auth.user?.displayName ?? '',
                  email: auth.user?.email ?? '',
                  initials: auth.user?.initials ?? '?'),
            ],
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final logo = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: a.accentGradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: a.highContrast ? null : [BoxShadow(color: a.accent.withValues(alpha: 0.45), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Icon(Icons.auto_stories_rounded, color: a.onAccent, size: 22),
    );
    if (!expanded) return Center(child: logo);
    return Row(
      children: [
        const SizedBox(width: 6),
        logo,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Study Notes', style: Theme.of(context).textTheme.titleMedium),
              Text('Learn. Write. Share.', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoundAdd extends StatelessWidget {
  const _RoundAdd({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    // The gradient and glow sit on a DecoratedBox outside the Material: ink
    // painted on a Material is clipped to its rectangle, which cut the round
    // glow off into a visible square.
    return Tooltip(
      message: 'New note (Ctrl+N)',
      child: Semantics(
        button: true,
        label: 'New note',
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: a.accentGradient,
            border: a.highContrast ? Border.all(color: a.glassBorder, width: 2) : null,
            boxShadow:
                a.highContrast ? null : [BoxShadow(color: a.accent.withValues(alpha: 0.5), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              splashColor: Colors.white24,
              child: SizedBox(
                width: 52,
                height: 52,
                child: Icon(Icons.add_rounded, color: a.onAccent, size: 28),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.dest, required this.selected, required this.expanded, required this.onTap, this.count});

  final _Dest dest;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final fg = selected ? a.textPrimary : a.textSecondary;
    final item = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 46),
          padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected ? a.accent.withValues(alpha: a.highContrast ? 0 : 0.16) : Colors.transparent,
            border: Border.all(
              color: selected ? a.accent.withValues(alpha: a.highContrast ? 1 : 0.4) : Colors.transparent,
              width: a.highContrast ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(selected ? dest.activeIcon : dest.icon, color: selected ? a.accent : fg, size: 22),
              if (expanded) ...[
                const SizedBox(width: 14),
                Expanded(
                  child: Text(dest.label,
                      style: TextStyle(color: fg, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, fontSize: 14.5)),
                ),
                if (count != null && count! > 0)
                  Text('$count', style: TextStyle(color: a.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        selected: selected,
        button: true,
        label: dest.label,
        excludeSemantics: !expanded,
        child: expanded ? item : Tooltip(message: dest.label, child: item),
      ),
    );
  }
}

class _SubjectLink extends StatelessWidget {
  const _SubjectLink({required this.name, required this.color, required this.count, required this.selected, required this.onTap});

  final String name;
  final Color color;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
          ),
          child: Row(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 12),
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: selected ? a.textPrimary : a.textSecondary, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
              ),
              Text('$count', style: TextStyle(color: a.textMuted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.expanded, required this.name, required this.email, required this.initials});

  final bool expanded;
  final String name;
  final String email;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final avatar = UserAvatar(initials: initials, size: 38);
    if (!expanded) {
      return Center(
        child: Tooltip(
          message: 'Sign out',
          child: InkWell(customBorder: const CircleBorder(), onTap: () => signOutFlow(context), child: avatar),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: a.glass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: a.glassBorder),
      ),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w700)),
                Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            icon: Icon(Icons.logout_rounded, color: a.textMuted, size: 20),
            onPressed: () => signOutFlow(context),
          ),
        ],
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.initials, this.size = 40});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [a.accent2, a.accent], begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: a.glassHighlight, width: a.highContrast ? 2 : 1.5),
      ),
      child: Text(initials, style: TextStyle(color: a.onAccent, fontWeight: FontWeight.w800, fontSize: size * 0.36)),
    );
  }
}

Future<void> signOutFlow(BuildContext context) async {
  final ok = await confirmDialog(
    context,
    title: 'Sign out?',
    message: "You'll need to sign in again to see your notes.",
    confirmLabel: 'Sign out',
    icon: Icons.logout_rounded,
  );
  if (!ok || !context.mounted) return;
  context.read<NotesStore>().clear();
  await context.read<AuthProvider>().signOut();
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect, required this.onNew});

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    Widget tab(int i) {
      final d = _destinations[i];
      final selected = i == index;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          label: d.label,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => onSelect(i),
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 58,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: selected ? a.accent.withValues(alpha: a.highContrast ? 0 : 0.2) : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                      border: a.highContrast && selected ? Border.all(color: a.accent, width: 2) : null,
                    ),
                    child: Icon(selected ? d.activeIcon : d.icon, size: 22, color: selected ? a.accent : a.textSecondary),
                  ),
                  const SizedBox(height: 3),
                  Text(d.label,
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? a.textPrimary : a.textMuted)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return GlassPanel(
      blur: true,
      strong: true,
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          tab(0),
          tab(1),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: _RoundAdd(onPressed: onNew)),
          tab(2),
          tab(3),
        ],
      ),
    );
  }
}

/// Large page title with optional subtitle and actions. On phones it also
/// shows the user's avatar, which opens Settings.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.actions = const []});

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mobile = Breakpoints.isMobile(context);
    final user = context.select<AuthProvider, String>((a) => a.user?.initials ?? '?');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: mobile ? text.headlineMedium : text.headlineLarge)),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: text.bodyMedium),
              ],
            ],
          ),
        ),
        ...actions,
        if (mobile) ...[
          const SizedBox(width: 8),
          Tooltip(
            message: 'Settings',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.go('/settings'),
              child: UserAvatar(initials: user, size: 40),
            ),
          ),
        ],
      ],
    );
  }
}

/// Standard padding + max width for shell pages.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Padding(
            padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, mobile ? 12 : 24, mobile ? 16 : 28, 0),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Bottom padding so content clears the floating mobile nav bar.
double bottomNavClearance(BuildContext context) => Breakpoints.isMobile(context) ? 110 + MediaQuery.paddingOf(context).bottom : 32;
