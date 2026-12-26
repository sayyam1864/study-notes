
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:study_notes_app/providers/settings_provider.dart';
import 'package:study_notes_app/services/api_service.dart';
import 'package:study_notes_app/screens/login_screen.dart';
import '../widgets/glassmorphic_card.dart';
import '../widgets/gradient_button.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('Settings', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _buildSection(
              context: context,
              icon: Icons.display_settings_outlined,
              title: 'Display',
              children: [
                _buildSettingItem(
                  context: context,
                  title: 'Text Size',
                  subtitle: 'Change text size for better readability',
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<TextSize>(
                      value: settings.textSize,
                      items: TextSize.values.map((size) {
                        String label;
                        switch (size) {
                          case TextSize.small:
                            label = 'Small';
                            break;
                          case TextSize.medium:
                            label = 'Medium';
                            break;
                          case TextSize.large:
                            label = 'Large';
                            break;
                          case TextSize.extraLarge:
                            label = 'Extra Large';
                            break;
                        }
                        return DropdownMenuItem(
                          value: size,
                          child: Text(label),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          settings.setTextSize(value);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildSettingItem(
                  context: context,
                  title: 'Dark Mode',
                  subtitle: 'Switch to dark theme',
                  trailing: Switch(
                    value: settings.darkMode,
                    onChanged: (value) => settings.setDarkMode(value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSection(
              context: context,
              icon: Icons.accessibility_outlined,
              title: 'Accessibility',
              children: [
                _buildSettingItem(
                  context: context,
                  title: 'Color Blind Mode',
                  subtitle: 'Adjust colors for color vision deficiencies',
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      _getColorBlindLabel(settings.colorBlindMode),
                      style: textTheme.bodyMedium,
                    ),
                    children: ColorBlindMode.values.map((mode) {
                      return RadioListTile<ColorBlindMode>(
                        title: Text(_getColorBlindLabel(mode)),
                        value: mode,
                        groupValue: settings.colorBlindMode,
                        onChanged: (value) {
                          if (value != null) {
                            settings.setColorBlindMode(value);
                          }
                        },
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
                _buildSettingItem(
                  context: context,
                  title: 'High Contrast',
                  subtitle: 'Increase contrast for better visibility',
                  trailing: Switch(
                    value: settings.highContrast,
                    onChanged: (value) => settings.setHighContrast(value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSection(
              context: context,
              icon: Icons.app_settings_alt_outlined,
              title: 'App',
              children: [
                _buildSettingItem(
                  context: context,
                  title: 'Version',
                  subtitle: '1.0.0',
                  trailing: null,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildSection(
              context: context,
              icon: Icons.person_outline,
              title: 'Account',
              children: [
                GradientButton(
                  text: 'Logout',
                  icon: Icons.logout_outlined,
                  isDanger: true,
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: cs.surface,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        title: Text('Logout', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                        content: const Text('Are you sure you want to log out?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text('Cancel', style: GoogleFonts.poppins()),
                          ),
                          GradientButton(
                            text: 'Logout',
                            isDanger: true,
                            onPressed: () => Navigator.pop(ctx, true),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      await ApiService.clearSession();
                      if (context.mounted) {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (_) => false,
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getColorBlindLabel(ColorBlindMode mode) {
    switch (mode) {
      case ColorBlindMode.normal:
        return 'Normal';
      case ColorBlindMode.deuteranopia:
        return 'Deuteranopia';
      case ColorBlindMode.protanopia:
        return 'Protanopia';
      case ColorBlindMode.tritanopia:
        return 'Tritanopia';
    }
  }

  Widget _buildSection({
    required BuildContext context,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return GlassmorphicCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 32),
              const SizedBox(width: 12),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildSettingItem({
    required BuildContext context,
    required String title,
    String? subtitle,
    Widget? child,
    Widget? trailing,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
            ],
          ),
        ),
        if (trailing != null)
          trailing
        else if (child != null)
          Expanded(
            flex: 1,
            child: child,
          ),
      ],
    );
  }
}
