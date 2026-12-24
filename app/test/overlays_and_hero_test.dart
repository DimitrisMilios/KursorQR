import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/views/landing/gdpr_floating_banner.dart';
import 'package:kursorqr/views/landing/hero_qr_render.dart';
import 'package:kursorqr/widgets/clay/clay.dart';
import 'package:kursorqr/widgets/shared/clay_asset_icon.dart';

Widget _hostApp({
  required bool motionEnabled,
  required Widget Function(BuildContext context) builder,
}) {
  return MaterialApp(
    home: ClayMotionScope(
      motion: ClayMotion(enabled: motionEnabled),
      child: Scaffold(
        body: Center(
          child: Builder(builder: builder),
        ),
      ),
    ),
  );
}

void main() {
  group('showClayDialog compositor transition', () {
    testWidgets(
        'opens and dismisses within 140 ms with RepaintBoundary and zero Opacity',
        (tester) async {
      String? result;
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (context) => ClayButton.primary(
            label: 'Launch dialog',
            onPressed: () async {
              result = await showClayDialog<String>(
                context: context,
                builder: (ctx) => ClayDialog(
                  title: 'Sample dialog',
                  subtitle: 'Fast compositor modal',
                  actions: [
                    ClayButton.primary(
                      label: 'Confirm',
                      onPressed: () => Navigator.of(ctx).pop('ok'),
                    ),
                  ],
                  child: const Text('Dialog body'),
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Launch dialog'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      final dialogFinder = find.byType(ClayDialog);
      expect(dialogFinder, findsOneWidget);
      expect(
        find.ancestor(
          of: dialogFinder,
          matching: find.byType(Opacity),
        ),
        findsNothing,
        reason: 'showClayDialog must not wrap the dialog in a raw Opacity saveLayer.',
      );
      expect(
        find.descendant(
          of: dialogFinder,
          matching: find.byType(Opacity),
        ),
        findsNothing,
        reason: 'ClayDialog children must not use Opacity stagger wrappers.',
      );
      expect(
        find.ancestor(
          of: dialogFinder,
          matching: find.byType(FadeTransition),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.ancestor(
          of: dialogFinder,
          matching: find.byType(ScaleTransition),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.ancestor(
          of: dialogFinder,
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );

      // Settles completely within 140 ms from open.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(result, 'ok');
      expect(find.byType(ClayDialog), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('opens and dismisses immediately when reduced motion is enabled',
        (tester) async {
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: false,
          builder: (context) => ClayButton.primary(
            label: 'Launch instant dialog',
            onPressed: () => showClayDialog<void>(
              context: context,
              builder: (ctx) => ClayDialog(
                title: 'Instant dialog',
                actions: [
                  ClayButton.neutral(
                    label: 'Close now',
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
                child: const Text('Body'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch instant dialog'));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(find.text('Instant dialog'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.tap(find.text('Close now'));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(find.text('Instant dialog'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('showClayMenu popover compositor transition', () {
    testWidgets(
        'opens, selects item, and dismisses within 140 ms with RepaintBoundary and zero Opacity',
        (tester) async {
      String? picked;
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (context) => ClayButton.neutral(
            label: 'Open menu',
            onPressed: () async {
              picked = await showClayMenu<String>(
                context: context,
                position: const Offset(100, 100),
                items: const [
                  ClayMenuItem.header(label: 'Account', subtitle: 'a@b.com'),
                  ClayMenuItem.divider(),
                  ClayMenuItem(
                    value: 'studio',
                    label: 'QR Studio',
                    icon: Icons.qr_code_2_rounded,
                  ),
                  ClayMenuItem(
                    value: 'delete',
                    label: 'Erase',
                    icon: Icons.delete_outline_rounded,
                    danger: true,
                  ),
                ],
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Open menu'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      final menuFinder = find.byType(ClayMenuList<String>);
      expect(menuFinder, findsOneWidget);
      expect(
        find.ancestor(
          of: menuFinder,
          matching: find.byType(Opacity),
        ),
        findsNothing,
        reason: 'ClayPopover must not wrap the menu in a raw Opacity saveLayer.',
      );
      expect(
        find.descendant(
          of: menuFinder,
          matching: find.byType(Opacity),
        ),
        findsNothing,
        reason: 'ClayMenuList rows must not use staggered Opacity wrappers.',
      );
      expect(
        find.ancestor(
          of: menuFinder,
          matching: find.byType(FadeTransition),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.ancestor(
          of: menuFinder,
          matching: find.byType(ScaleTransition),
        ),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.ancestor(
          of: menuFinder,
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );

      // Settles completely within 140 ms from open.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.tap(find.text('QR Studio'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(picked, 'studio');
      expect(find.byType(ClayMenuList<String>), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('opens and dismisses immediately when reduced motion is enabled',
        (tester) async {
      String? picked;
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: false,
          builder: (context) => ClayButton.neutral(
            label: 'Open instant menu',
            onPressed: () async {
              picked = await showClayMenu<String>(
                context: context,
                position: const Offset(100, 100),
                items: const [
                  ClayMenuItem(value: 'one', label: 'One'),
                  ClayMenuItem(value: 'two', label: 'Two'),
                ],
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Open instant menu'));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(find.text('One'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.tap(find.text('Two'));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(picked, 'two');
      expect(find.text('One'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('ClayToast compositor transition', () {
    testWidgets(
        'opens, stays isolated with zero Opacity, and tap-dismisses within 140 ms',
        (tester) async {
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (context) => ClayButton.primary(
            label: 'Show toast',
            onPressed: () => ClayToast.show(
              context,
              'Saved successfully',
              duration: const Duration(seconds: 5),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      final msgFinder = find.text('Saved successfully');
      expect(msgFinder, findsOneWidget);
      expect(
        find.ancestor(of: msgFinder, matching: find.byType(Opacity)),
        findsNothing,
        reason: 'ClayToast must not use raw Opacity saveLayers.',
      );
      expect(
        find.ancestor(of: msgFinder, matching: find.byType(FadeTransition)),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.ancestor(of: msgFinder, matching: find.byType(SlideTransition)),
        findsAtLeastNWidgets(1),
      );
      expect(
        find.ancestor(of: msgFinder, matching: find.byType(RepaintBoundary)),
        findsAtLeastNWidgets(1),
      );

      // Settles completely within 140 ms from show.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isFalse);

      // Tap to dismiss and verify settle within 140 ms.
      await tester.tap(msgFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(find.text('Saved successfully'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('supports swipe-down to dismiss within 140 ms', (tester) async {
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (context) => ClayButton.primary(
            label: 'Show swipe toast',
            onPressed: () => ClayToast.show(
              context,
              'Swipe me away',
              duration: const Duration(seconds: 5),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show swipe toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(find.text('Swipe me away'), findsOneWidget);

      await tester.drag(find.text('Swipe me away'), const Offset(0, 60));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(find.text('Swipe me away'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('opens and dismisses immediately when reduced motion is enabled',
        (tester) async {
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: false,
          builder: (context) => ClayButton.primary(
            label: 'Show instant toast',
            onPressed: () => ClayToast.show(
              context,
              'Instant notice',
              duration: const Duration(seconds: 2),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show instant toast'));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(find.text('Instant notice'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);

      await tester.tap(find.text('Instant notice'));
      await tester.pump();
      await tester.pump(Duration.zero);
      expect(find.text('Instant notice'), findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('auto-dismisses after duration without leaking timers',
        (tester) async {
      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (context) => ClayButton.primary(
            label: 'Show auto toast',
            onPressed: () => ClayToast.show(
              context,
              'Auto dismiss',
              duration: const Duration(milliseconds: 500),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show auto toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(find.text('Auto dismiss'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 140));
      expect(find.text('Auto dismiss'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('Static HeroQrRender and ClayAssetIcon', () {
    testWidgets(
        'HeroQrRender is a StatelessWidget, stays static on hover, and decodes DPR-aware',
        (tester) async {
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetDevicePixelRatio);

      const widget = HeroQrRender();
      expect(widget, isA<StatelessWidget>());

      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (_) => const SizedBox(
            width: 600,
            child: HeroQrRender(),
          ),
        ),
      );

      expect(tester.binding.transientCallbackCount, 0);
      final heroFinder = find.byType(HeroQrRender);
      expect(
        find.descendant(of: heroFinder, matching: find.byType(RepaintBoundary)),
        findsAtLeastNWidgets(1),
      );
      final image = tester.widget<Image>(
        find.descendant(of: heroFinder, matching: find.byType(Image)),
      );
      expect(image.image, isA<ResizeImage>());
      expect((image.image as ResizeImage).width, greaterThan(0));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(heroFinder));
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets(
        'ClayAssetIcon is a StatelessWidget with DPR-aware cacheWidth and zero hover tickers',
        (tester) async {
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetDevicePixelRatio);

      const icon = ClayAssetIcon(
        asset: 'assets/clay/icon_studio.png',
        fallbackIcon: Icons.auto_awesome_rounded,
        size: 40,
      );
      expect(icon, isA<StatelessWidget>());

      await tester.pumpWidget(
        _hostApp(
          motionEnabled: true,
          builder: (_) => icon,
        ),
      );

      final image = tester.widget<Image>(find.byType(Image));
      expect(image.image, isA<ResizeImage>());
      expect((image.image as ResizeImage).width, 80);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(ClayAssetIcon)));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('GdprFloatingBanner fast compositor transition', () {
    testWidgets(
        'dismisses within 140 ms using compositor transitions and zero Opacity',
        (tester) async {
      var visible = true;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => MaterialApp(
            home: ClayMotionScope(
              motion: const ClayMotion(enabled: true),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: GdprFloatingBanner(
                    visible: visible,
                    onOpenPolicy: () {},
                    onDismiss: () => setState(() => visible = false),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final bannerFinder = find.byType(GdprFloatingBanner);
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byType(AnimatedOpacity),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byType(RepaintBoundary),
        ),
        findsAtLeastNWidgets(1),
      );

      await tester.tap(find.text('Got it'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(find.text('Got it'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('dismisses immediately when reduced motion is enabled',
        (tester) async {
      var visible = true;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => MaterialApp(
            home: ClayMotionScope(
              motion: const ClayMotion(enabled: false),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: GdprFloatingBanner(
                    visible: visible,
                    onOpenPolicy: () {},
                    onDismiss: () => setState(() => visible = false),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Got it'));
      await tester.pump();
      expect(find.text('Got it'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('Removed stagger and jelly/ripple symbols', () {
    test('app/lib contains zero references to banned animation symbols', () {
      const banned = [
        'ClayStagger',
        '_StaggerIn',
        'JellyTransform',
        'JellyController',
        'JellyRipple',
        'surfaceRipple',
        'wobbleOnHover',
      ];
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final hits = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        for (final symbol in banned) {
          if (content.contains(symbol)) {
            hits.add('${entity.path}: $symbol');
          }
        }
      }
      expect(hits, isEmpty, reason: 'Found banned symbols:\n${hits.join('\n')}');
    });
  });
}
