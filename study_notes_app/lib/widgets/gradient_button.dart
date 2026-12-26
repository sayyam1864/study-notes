import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../themes/app_theme.dart';
import '../providers/settings_provider.dart';

class GradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double borderRadius;
  final double fontSize;
  final bool loading;
  final bool isDanger;
  final bool isOutlined;
  final EdgeInsetsGeometry padding;

  const GradientButton({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.borderRadius = 12,
    this.fontSize = 16,
    this.loading = false,
    this.isDanger = false,
    this.isOutlined = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final settingsProvider = Provider.of<SettingsProvider>(context);
    List<Color> gradientColors;
    if (isDanger) {
      gradientColors = AppTheme.dangerGradient;
    } else {
      gradientColors = AppTheme.getPrimaryGradientColors(settingsProvider.colorBlindMode);
    }
    final foregroundColor = isOutlined ? gradientColors.first : Colors.white;

    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        Container(
          decoration: BoxDecoration(
            gradient: isOutlined
                ? null
                : LinearGradient(
                    colors: gradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            color: isOutlined ? colorScheme.surface.withOpacity(0.85) : null,
            borderRadius: BorderRadius.circular(borderRadius),
            border: isOutlined
                ? Border.all(color: gradientColors.first.withOpacity(0.8), width: 2)
                : null,
            boxShadow: [
              BoxShadow(
                color: gradientColors.first.withOpacity(isOutlined ? 0.3 : 0.5),
                blurRadius: 24,
                offset: const Offset(0, 12),
                spreadRadius: 2,
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: loading ? null : onPressed,
              borderRadius: BorderRadius.circular(borderRadius),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: onPressed == null && !loading ? 0.6 : 1,
                child: Padding(
                  padding: padding,
                  child: Center(
                    child: loading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: foregroundColor,
                              strokeWidth: 2.2,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (icon != null) Icon(icon, color: foregroundColor),
                              if (icon != null) const SizedBox(width: 8),
                              Text(
                                text,
                                style: GoogleFonts.poppins(
                                  color: foregroundColor,
                                  fontSize: fontSize,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
