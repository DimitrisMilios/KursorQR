import 'package:flutter/material.dart';

import 'clay_decoration.dart';

/// Convenience box painted with [ClayDecoration].
class ClayContainer extends StatelessWidget {
  const ClayContainer({
    super.key,
    this.child,
    this.decoration = const ClayDecoration(),
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.alignment,
    this.constraints,
    this.clipBehavior = Clip.none,
  });

  final Widget? child;
  final ClayDecoration decoration;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;
  final BoxConstraints? constraints;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      alignment: alignment,
      constraints: constraints,
      clipBehavior: clipBehavior,
      decoration: decoration,
      child: child,
    );
  }
}
