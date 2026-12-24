import 'package:flutter/material.dart';

import '../../widgets/clay/clay.dart';

/// Shared row of tactile clay color swatches plus a hex input field.
class QrColorKnobRow extends StatelessWidget {
  const QrColorKnobRow({
    super.key,
    required this.swatches,
    required this.selected,
    required this.hexController,
    required this.onSelect,
    required this.onHexChanged,
  });

  final List<Color> swatches;
  final Color selected;
  final TextEditingController hexController;
  final ValueChanged<Color> onSelect;
  final ValueChanged<String> onHexChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final color in swatches)
          ClayColorKnob(
            color: color,
            size: 32,
            selected: color.toARGB32() == selected.toARGB32(),
            onTap: () => onSelect(color),
          ),
        SizedBox(
          width: 112,
          child: ClayField(
            controller: hexController,
            onChanged: onHexChanged,
            monospace: true,
            hint: '#8B3103',
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          ),
        ),
      ],
    );
  }
}
