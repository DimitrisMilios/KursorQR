import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/constants/app_colors.dart';
import 'package:kursorqr/widgets/clay/clay.dart';

class _DrawRRectCall {
  const _DrawRRectCall({
    required this.rrect,
    required this.style,
    required this.hasMaskFilter,
    required this.maskFilter,
    required this.hasShader,
  });

  final RRect rrect;
  final PaintingStyle style;
  final bool hasMaskFilter;
  final MaskFilter? maskFilter;
  final bool hasShader;
}

class _RecordingCanvas implements Canvas {
  final List<_DrawRRectCall> rrects = [];
  int saveCount = 0;
  int clipRRectCount = 0;

  @override
  void drawRRect(RRect rrect, Paint paint) {
    rrects.add(
      _DrawRRectCall(
        rrect: rrect,
        style: paint.style,
        hasMaskFilter: paint.maskFilter != null,
        maskFilter: paint.maskFilter,
        hasShader: paint.shader != null,
      ),
    );
  }

  @override
  void save() {
    saveCount++;
  }

  @override
  void restore() {}

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) {
    clipRRectCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

List<_DrawRRectCall> _paintDecoration(ClayDecoration decoration) {
  final canvas = _RecordingCanvas();
  final painter = decoration.createBoxPainter();
  painter.paint(
    canvas,
    Offset.zero,
    const ImageConfiguration(size: Size(200, 56)),
  );
  painter.dispose();
  return canvas.rrects;
}

void main() {
  group('ClayDecoration Fast Clay painter contract', () {
    test('raised surface uses zero stroked blurs and at most 1 filled outer blur',
        () {
      final calls = _paintDecoration(
        const ClayDecoration.primary(edgeOpacity: 0.25),
      );

      final strokedBlurs = calls
          .where((c) => c.style == PaintingStyle.stroke && c.hasMaskFilter)
          .length;
      final filledBlurs = calls
          .where((c) => c.style == PaintingStyle.fill && c.hasMaskFilter)
          .length;

      expect(strokedBlurs, 0,
          reason: 'Stroked inner MaskFilter.blur bypasses Skia fast path.');
      expect(filledBlurs, lessThanOrEqualTo(1),
          reason: 'Raised surfaces may paint at most one static outer shadow.');
      expect(filledBlurs, 1,
          reason: 'Raised surface keeps one static outer shadow.');
    });

    test('default neutral raised surface paints zero stroked blurs and 1 filled blur',
        () {
      final calls = _paintDecoration(const ClayDecoration(edgeOpacity: 0.12));

      expect(
        calls.where((c) => c.style == PaintingStyle.stroke && c.hasMaskFilter),
        isEmpty,
      );
      expect(
        calls.where((c) => c.style == PaintingStyle.fill && c.hasMaskFilter),
        hasLength(1),
      );
    });

    test('pressed raised surface paints zero stroked blurs and at most 1 filled blur',
        () {
      final calls = _paintDecoration(
        const ClayDecoration.gold(pressed: 1.0, edgeOpacity: 0.25),
      );

      expect(
        calls.where((c) => c.style == PaintingStyle.stroke && c.hasMaskFilter),
        isEmpty,
      );
      expect(
        calls
            .where((c) => c.style == PaintingStyle.fill && c.hasMaskFilter)
            .length,
        lessThanOrEqualTo(1),
      );
    });

    test('sunken well paints zero MaskFilter.blur passes', () {
      final calls = _paintDecoration(const ClayDecoration.well(depth: 6));

      expect(calls.where((c) => c.hasMaskFilter), isEmpty,
          reason: 'Sunken wells must paint zero MaskFilter.blur passes.');
      expect(calls.length, greaterThanOrEqualTo(2),
          reason: 'Sunken well still paints fill and crisp analytic inner bevel.');
    });
  });

  group('Zero disabled Opacity saveLayers', () {
    Widget wrap(Widget child, {bool motionEnabled = true}) {
      return MaterialApp(
        home: ClayMotionScope(
          motion: ClayMotion(enabled: motionEnabled),
          child: Scaffold(body: Center(child: child)),
        ),
      );
    }

    testWidgets('disabled ClayButton variants use zero Opacity wrappers',
        (tester) async {
      for (final variant in ClayButtonVariant.values) {
        await tester.pumpWidget(
          wrap(ClayButton(label: 'Save', variant: variant, onPressed: null)),
        );
        expect(
          find.descendant(
            of: find.byType(ClayButton),
            matching: find.byType(Opacity),
          ),
          findsNothing,
          reason: 'Disabled ClayButton ($variant) must not use Opacity.',
        );
      }
    });

    testWidgets('disabled ClayTextButton uses zero Opacity wrappers',
        (tester) async {
      await tester.pumpWidget(
        wrap(const ClayTextButton(label: 'Cancel', onPressed: null)),
      );
      expect(
        find.descendant(
          of: find.byType(ClayTextButton),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('Cancel'));
      expect(text.style?.color, AppColors.textMuted);
    });

    testWidgets('disabled ClayIconButton uses zero Opacity wrappers',
        (tester) async {
      await tester.pumpWidget(
        wrap(const ClayIconButton(icon: Icons.edit_outlined, onPressed: null)),
      );
      expect(
        find.descendant(
          of: find.byType(ClayIconButton),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      final icon = tester.widget<Icon>(find.byIcon(Icons.edit_outlined));
      expect(icon.color, AppColors.textMuted);
    });

    testWidgets('disabled ClayDropdown uses zero Opacity wrappers',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 240,
            child: ClayDropdown<String>(
              value: 'a',
              label: 'Error level',
              items: [ClayDropdownItem(value: 'a', label: 'Level H')],
              onChanged: null,
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(ClayDropdown<String>),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('Level H'));
      expect(text.style?.color, AppColors.textMuted);
    });

    testWidgets('disabled ClayField uses zero Opacity wrappers', (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 280,
            child: ClayField(label: 'Slug', enabled: false),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(ClayField),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
    });

    testWidgets('disabled ClayToggle uses zero Opacity wrappers',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 280,
            child: ClayToggle(value: true, label: 'Paused', onChanged: null),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(ClayToggle),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('Paused'));
      expect(text.style?.color, AppColors.textMuted);
    });

    testWidgets('disabled ClayMenuRow uses zero Opacity wrappers',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 220,
            child: ClayMenuRow<String>(
              item: ClayMenuItem<String>(
                value: 'x',
                label: 'Unavailable',
                icon: Icons.block_rounded,
                enabled: false,
              ),
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(ClayMenuRow<String>),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      final text = tester.widget<Text>(find.text('Unavailable'));
      expect(text.style?.color, AppColors.textMuted);
    });
  });

  group('RepaintBoundary isolation', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        home: ClayMotionScope(
          motion: const ClayMotion(enabled: true),
          child: Scaffold(body: Center(child: child)),
        ),
      );
    }

    void expectIsolated(WidgetTester tester, Finder target, String name) {
      expect(
        find.descendant(of: target, matching: find.byType(RepaintBoundary)),
        findsAtLeastNWidgets(1),
        reason: '$name must be isolated inside a RepaintBoundary.',
      );
    }

    testWidgets('interactive clay controls each contain a RepaintBoundary',
        (tester) async {
      final controls = <(String, Widget, Finder)>[
        (
          'ClayButton',
          ClayButton.primary(label: 'Go', onPressed: () {}),
          find.byType(ClayButton),
        ),
        (
          'ClayTextButton',
          ClayTextButton(label: 'Back', onPressed: () {}),
          find.byType(ClayTextButton),
        ),
        (
          'ClayIconButton',
          ClayIconButton(icon: Icons.add, onPressed: () {}),
          find.byType(ClayIconButton),
        ),
        (
          'ClayCard',
          const ClayCard(child: Text('Card')),
          find.byType(ClayCard),
        ),
        (
          'ClayColorKnob',
          ClayColorKnob(color: AppColors.primary, onTap: () {}),
          find.byType(ClayColorKnob),
        ),
        (
          'ClayDropdown',
          ClayDropdown<String>(
            value: 'a',
            items: const [ClayDropdownItem(value: 'a', label: 'A')],
            onChanged: (_) {},
          ),
          find.byType(ClayDropdown<String>),
        ),
        (
          'ClayField',
          const SizedBox(width: 240, child: ClayField(label: 'Name')),
          find.byType(ClayField),
        ),
        (
          'ClayProgressBar',
          const SizedBox(width: 200, child: ClayProgressBar(value: 0.4)),
          find.byType(ClayProgressBar),
        ),
        (
          'ClaySegmented',
          ClaySegmented<String>(
            selected: 'a',
            onChanged: (_) {},
            segments: const [
              ClaySegment(value: 'a', label: 'A'),
              ClaySegment(value: 'b', label: 'B'),
            ],
          ),
          find.byType(ClaySegmented<String>),
        ),
        (
          'ClayTile',
          ClayTile(onTap: () {}, child: const Text('Tile')),
          find.byType(ClayTile),
        ),
        (
          'ClayToggle',
          SizedBox(
            width: 240,
            child: ClayToggle(value: false, label: 'Flag', onChanged: (_) {}),
          ),
          find.byType(ClayToggle),
        ),
        (
          'ClayPanel',
          const ClayPanel(child: Text('Panel')),
          find.byType(ClayPanel),
        ),
        (
          'ClayMenuRow',
          const SizedBox(
            width: 220,
            child: ClayMenuRow<String>(
              item: ClayMenuItem(value: 'a', label: 'Row'),
            ),
          ),
          find.byType(ClayMenuRow<String>),
        ),
      ];

      for (final (name, widget, finder) in controls) {
        await tester.pumpWidget(wrap(widget));
        expectIsolated(tester, finder, name);
      }
    });
  });

  group('ClayCard static hover and invariant ClayDecoration', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        home: ClayMotionScope(
          motion: const ClayMotion(enabled: true),
          child: Scaffold(body: Center(child: child)),
        ),
      );
    }

    ClayDecoration findFirstClayDeco(WidgetTester tester, Finder root) {
      final containers = tester.widgetList<Container>(
        find.descendant(of: root, matching: find.byType(Container)),
      );
      for (final c in containers) {
        if (c.decoration is ClayDecoration) {
          return c.decoration! as ClayDecoration;
        }
      }
      fail('No ClayDecoration found under $root');
    }

    testWidgets('ClayCard defaults to hoverLift false and stays static on hover',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ClayCard(
            onTap: () {},
            child: const SizedBox(width: 200, height: 100, child: Text('Link')),
          ),
        ),
      );

      final cardFinder = find.byType(ClayCard);
      final beforeDeco = findFirstClayDeco(tester, cardFinder);
      final beforeTransforms = tester
          .widgetList<Transform>(
            find.descendant(of: cardFinder, matching: find.byType(Transform)),
          )
          .length;

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(cardFinder));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));

      final afterDeco = findFirstClayDeco(tester, cardFinder);
      final afterTransforms = tester
          .widgetList<Transform>(
            find.descendant(of: cardFinder, matching: find.byType(Transform)),
          )
          .length;

      expect(afterDeco, equals(beforeDeco));
      expect(afterTransforms, equals(beforeTransforms));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('hover and press never mutate ClayDecoration depth/lift/shadowOpacity',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClayButton.primary(label: 'Btn', onPressed: () {}),
              const SizedBox(height: 12),
              ClayIconButton(icon: Icons.edit, onPressed: () {}),
              const SizedBox(height: 12),
              ClayColorKnob(color: AppColors.primary, onTap: () {}),
              const SizedBox(height: 12),
              ClayTile(onTap: () {}, child: const Text('Chip')),
              const SizedBox(height: 12),
              SizedBox(
                width: 220,
                child: ClayDropdown<String>(
                  value: 'a',
                  items: const [ClayDropdownItem(value: 'a', label: 'Opt A')],
                  onChanged: (_) {},
                ),
              ),
            ],
          ),
        ),
      );

      final targets = <Finder>[
        find.byType(ClayButton),
        find.byType(ClayIconButton),
        find.byType(ClayColorKnob),
        find.byType(ClayTile),
        find.byType(ClayDropdown<String>),
      ];

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);

      for (final target in targets) {
        final before = findFirstClayDeco(tester, target);
        await mouse.moveTo(tester.getCenter(target));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final onHover = findFirstClayDeco(tester, target);

        final pressGesture = await tester.startGesture(tester.getCenter(target));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));
        final onPress = findFirstClayDeco(tester, target);
        await pressGesture.up();
        await tester.pump(const Duration(milliseconds: 120));

        expect(onHover.depth, before.depth);
        expect(onHover.lift, before.lift);
        expect(onHover.shadowOpacity, before.shadowOpacity);
        expect(onHover.pressed, before.pressed);

        expect(onPress.depth, before.depth);
        expect(onPress.lift, before.lift);
        expect(onPress.shadowOpacity, before.shadowOpacity);
        expect(onPress.pressed, before.pressed);
      }
    });

    testWidgets('ClayField focus keeps ClayDecoration.well depth and shadeOpacity static',
        (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        wrap(
          SizedBox(
            width: 260,
            child: ClayField(label: 'Website', focusNode: node),
          ),
        ),
      );

      final fieldFinder = find.byType(ClayField);
      final before = findFirstClayDeco(tester, fieldFinder);

      node.requestFocus();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final focused = findFirstClayDeco(tester, fieldFinder);

      expect(focused.depth, before.depth);
      expect(focused.shadeOpacity, before.shadeOpacity);
      expect(focused, equals(before));
      final label = tester.widget<Text>(find.text('WEBSITE'));
      expect(label.style?.color, AppColors.primary);
    });
  });

  group('Fast bounded settle (<= 140 ms with motion enabled)', () {
    Widget wrap(Widget child) {
      return MaterialApp(
        home: ClayMotionScope(
          motion: const ClayMotion(enabled: true),
          child: Scaffold(body: Center(child: child)),
        ),
      );
    }

    testWidgets('ClayToggle settles within 140 ms', (tester) async {
      var val = false;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 240,
              child: ClayToggle(
                value: val,
                label: 'Active',
                onChanged: (v) => setState(() => val = v),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(ClayToggle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(val, isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('ClaySegmented settles within 140 ms', (tester) async {
      var sel = 'a';
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => ClaySegmented<String>(
              selected: sel,
              onChanged: (v) => setState(() => sel = v),
              segments: const [
                ClaySegment(value: 'a', label: 'Solid'),
                ClaySegment(value: 'b', label: 'Gradient'),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Gradient'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(sel, 'b');
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('ClayTile settles within 140 ms', (tester) async {
      var sel = false;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => ClayTile(
              selected: sel,
              onTap: () => setState(() => sel = !sel),
              child: const Text('Square'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Square'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(sel, isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('ClayProgressBar settles within 140 ms', (tester) async {
      var value = 0.2;
      late StateSetter update;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SizedBox(
                width: 240,
                child: ClayProgressBar(value: value),
              );
            },
          ),
        ),
      );

      update(() => value = 0.8);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('ClayPressable settles within 140 ms after press release',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          ClayPressable(
            onTap: () {},
            builder: (_, hover, press, __) => SizedBox(
              width: 120,
              height: 44,
              child: Transform.scale(
                scale: 1 - 0.04 * press,
                child: const Text('Press'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Press'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
