import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Flat warm sand page canvas with zero full-viewport grain overlay pass.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({
    super.key,
    required this.child,
    this.color = AppColors.sand,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: color, child: child);
  }
}
