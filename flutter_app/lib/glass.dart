import 'dart:ui';
import 'package:flutter/material.dart';

import 'theme.dart';

/// 真·模糊玻璃，颜色跟深浅色走：浅色白玻璃、深色黑玻璃，都不是死色块。
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.sigma = 22,
    this.fill,
    this.border = true,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final double sigma;
  final Color? fill;
  final bool border;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill ?? ThemeStore.glassFill(context),
            borderRadius: BorderRadius.circular(radius),
            border: border
                ? Border.all(color: ThemeStore.glassBorder(context), width: 0.8)
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}
