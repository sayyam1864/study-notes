import 'package:go_router/go_router.dart';

import '../screens/auth/auth_screens.dart';
import '../screens/not_found_screen.dart';
import '../screens/notes/note_detail_screen.dart';
import '../screens/notes/note_editor_screen.dart';
import '../screens/notes/notes_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/shared/shared_note_screen.dart';
import '../screens/shared/shared_screen.dart';
import '../screens/subjects/subjects_screen.dart';
import '../state/auth_provider.dart';
import '../ui.dart';
import '../widgets/app_shell.dart';
import '../widgets/aurora_background.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Full-screen page with its own aurora background and a soft fade/slide.
CustomTransitionPage<void> _page(GoRouterState state, Widget child) => CustomTransitionPage(
      key: state.pageKey,
      child: AuroraBackground(child: child),
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (context, animation, _, child) {
        if (MediaQuery.maybeDisableAnimationsOf(context) == true) return child;
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    );

/// Tab page inside the shell (the shell already paints the background).
NoTransitionPage<void> _tab(GoRouterState state, Widget child) => NoTransitionPage(key: state.pageKey, child: child);

int? _id(GoRouterState state) => int.tryParse(state.pathParameters['id'] ?? '');

GoRouter buildRouter(AuthProvider auth) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/notes',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final onAuthPage = loc == '/login' || loc == '/signup';
      if (!auth.isSignedIn && !onAuthPage) {
        final from = state.uri.toString();
        return from == '/' || from == '/notes' ? '/login' : '/login?from=${Uri.encodeComponent(from)}';
      }
      if (auth.isSignedIn && onAuthPage) {
        final from = state.uri.queryParameters['from'];
        return (from != null && from.startsWith('/')) ? from : '/notes';
      }
      return null;
    },
    errorPageBuilder: (context, state) => _page(state, const NotFoundScreen()),
    routes: [
      GoRoute(path: '/', redirect: (_, __) => '/notes'),
      GoRoute(path: '/login', pageBuilder: (_, s) => _page(s, const LoginScreen())),
      GoRoute(path: '/signup', pageBuilder: (_, s) => _page(s, const SignupScreen())),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AuroraBackground(child: AppShell(shell: shell)),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/notes',
              pageBuilder: (_, s) => _tab(
                s,
                NotesScreen(
                  favoritesOnly: false,
                  subjectFilter: s.uri.queryParameters['subject'],
                ),
              ),
              routes: [
                GoRoute(
                  path: 'new',
                  parentNavigatorKey: rootNavigatorKey,
                  pageBuilder: (_, s) => _page(
                    s,
                    NoteEditorScreen(initialSubjectId: int.tryParse(s.uri.queryParameters['subject'] ?? '')),
                  ),
                ),
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: rootNavigatorKey,
                  pageBuilder: (_, s) => _page(s, _id(s) == null ? const NotFoundScreen() : NoteDetailScreen(noteId: _id(s)!)),
                  routes: [
                    GoRoute(
                      path: 'edit',
                      parentNavigatorKey: rootNavigatorKey,
                      pageBuilder: (_, s) => _page(s, _id(s) == null ? const NotFoundScreen() : NoteEditorScreen(noteId: _id(s))),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/favorites', pageBuilder: (_, s) => _tab(s, const NotesScreen(favoritesOnly: true))),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/subjects', pageBuilder: (_, s) => _tab(s, const SubjectsScreen())),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/shared',
              pageBuilder: (_, s) => _tab(s, const SharedScreen()),
              routes: [
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: rootNavigatorKey,
                  pageBuilder: (_, s) => _page(s, _id(s) == null ? const NotFoundScreen() : SharedNoteScreen(noteId: _id(s)!)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/settings', pageBuilder: (_, s) => _tab(s, const SettingsScreen())),
          ]),
        ],
      ),
    ],
  );
}
