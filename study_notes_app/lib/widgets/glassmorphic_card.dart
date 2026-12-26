import 'dart:ui';
import 'package:flutter/material.dart';

class GlassmorphicCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double? width;
  final double? height;
  final EdgeInsets? margin;
  final VoidCallback? onTap;
  final AlignmentGeometry? gradientBegin;
  final AlignmentGeometry? gradientEnd;
  final List<Color>? gradientColors;
  final bool showBorder;

  const GlassmorphicCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.borderRadius = 20,
    this.width,
    this.height,
    this.margin,
    this.onTap,
    this.gradientBegin,
    this.gradientEnd,
    this.gradientColors,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      margin: margin,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding: padding,
                decoration: BoxDecoration(
                  gradient: gradientColors != null
                      ? LinearGradient(
                          colors: gradientColors!,
                          begin: gradientBegin ?? Alignment.topLeft,
                          end: gradientEnd ?? Alignment.bottomRight,
                        )
                      : null,
                  color: gradientColors == null
                      ? (isDark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.white.withOpacity(0.12))
                      : null,
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: showBorder
                      ? Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.14)
                              : Colors.white.withOpacity(0.26),
                          width: 1.2,
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.09),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
