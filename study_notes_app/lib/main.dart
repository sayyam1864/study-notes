
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_notes_app/providers/settings_provider.dart';
import 'package:study_notes_app/screens/login_screen.dart';
import 'package:study_notes_app/screens/home_screen.dart';
import 'package:study_notes_app/themes/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('jwt_token');
  
  runApp(
    ChangeNotifierProvider(
      create: (_) => SettingsProvider()..loadSettings(),
      child: StudyNotesApp(isLoggedIn: token != null),
    ),
  );
}

class StudyNotesApp extends StatelessWidget {
  final bool isLoggedIn;
  const StudyNotesApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        return MaterialApp(
          title: 'Study Notes',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.getAppTheme(
            isDarkMode: settings.darkMode,
            colorBlindMode: settings.colorBlindMode,
            highContrast: settings.highContrast,
          ),
          home: isLoggedIn ? const HomeScreen() : const LoginScreen(),
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaleFactor: settings.textScaleFactor,
              ),
              child: child!,
            );
          },
        );
      },
    );
  }
}

