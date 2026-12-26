import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'core/router.dart';
import 'state/auth_provider.dart';
import 'state/notes_store.dart';
import 'state/settings_provider.dart';
import 'theme/app_theme.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy(); // clean URLs like /notes/12 instead of /#/notes/12

  final settings = SettingsProvider();
  final api = ApiClient();
  final auth = AuthProvider(api);
  await Future.wait([settings.load(), auth.restore()]);
  final store = NotesStore(api);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: store),
      ],
      child: StudyNotesApp(router: buildRouter(auth)),
    ),
  );
}

class StudyNotesApp extends StatelessWidget {
  const StudyNotesApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return MaterialApp.router(
      title: 'Study Notes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(settings),
      routerConfig: router,
      // English Material/Cupertino strings are built in; the editor needs its own.
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      supportedLocales: const [Locale('en')],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(settings.textScale)),
        child: child!,
      ),
    );
  }
}
