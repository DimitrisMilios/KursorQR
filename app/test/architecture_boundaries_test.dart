import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<File> _dartFilesIn(String dirPath) sync* {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) return;
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      yield entity;
    }
  }
}

String _normalize(String path) => path.replaceAll('\\', '/');

String _stripComments(String source) {
  final blockRemoved = source.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  final lines = blockRemoved.split('\n');
  return lines
      .map((line) {
        final idx = line.indexOf('//');
        return idx >= 0 ? line.substring(0, idx) : line;
      })
      .join('\n');
}

void main() {
  group('Clean MVVM & Fast Clay architecture boundaries (ADR-0001/0002/0003)',
      () {
    test('zero firebase_auth or cloud_firestore imports outside repositories/',
        () {
      final violations = <String>[];
      final sdkImport = RegExp(
        r'''^\s*import\s+['"]package:(firebase_auth|cloud_firestore)/''',
        multiLine: true,
      );

      for (final file in _dartFilesIn('lib')) {
        final norm = _normalize(file.path);
        if (norm.contains('/repositories/')) continue;
        final content = file.readAsStringSync();
        if (sdkImport.hasMatch(content)) {
          violations.add(norm);
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Firebase Auth/Firestore imports must stay inside lib/repositories/: $violations',
      );
    });

    test('zero widgets/ imports inside lib/core/ or lib/services/', () {
      final violations = <String>[];
      final widgetsImport = RegExp(
        r'''^\s*import\s+['"][^'"]*widgets/''',
        multiLine: true,
      );

      for (final dir in ['lib/core', 'lib/services']) {
        for (final file in _dartFilesIn(dir)) {
          final norm = _normalize(file.path);
          final content = file.readAsStringSync();
          if (widgetsImport.hasMatch(content)) {
            violations.add(norm);
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'core/ and services/ must not import from widgets/: $violations',
      );
    });

    test('zero google_fonts or flutter_animate references in lib/ or pubspec',
        () {
      final violations = <String>[];
      final banned = RegExp(r'\b(google_fonts|flutter_animate)\b');

      for (final file in _dartFilesIn('lib')) {
        if (banned.hasMatch(file.readAsStringSync())) {
          violations.add(_normalize(file.path));
        }
      }

      final pubspec = File('pubspec.yaml').readAsStringSync();
      if (banned.hasMatch(pubspec)) {
        violations.add('pubspec.yaml');
      }

      expect(
        violations,
        isEmpty,
        reason:
            'google_fonts and flutter_animate must stay removed (ADR-0003): $violations',
      );
    });

    test('clay_decoration.dart has at most one non-stroked MaskFilter.blur',
        () {
      final source = _stripComments(
        File('lib/widgets/clay/clay_decoration.dart').readAsStringSync(),
      );
      final blurs = RegExp(r'MaskFilter\.blur\(').allMatches(source).length;
      final strokedBlur = RegExp(
        r'PaintingStyle\.stroke[\s\S]{0,200}maskFilter|maskFilter[\s\S]{0,200}PaintingStyle\.stroke',
      );
      final clipIdx = source.indexOf('clipRRect');
      final afterClip = clipIdx >= 0 ? source.substring(clipIdx) : '';

      expect(
        blurs,
        lessThanOrEqualTo(1),
        reason: 'Fast Clay permits at most 1 static outer MaskFilter.blur pass.',
      );
      expect(
        strokedBlur.hasMatch(source),
        isFalse,
        reason: 'Fast Clay forbids stroked MaskFilter.blur passes.',
      );
      expect(
        afterClip.contains('maskFilter'),
        isFalse,
        reason: 'Fast Clay forbids MaskFilter.blur inside clipRRect.',
      );
    });

    test('zero raw Opacity or AnimatedOpacity widgets in lib/', () {
      final violations = <String>[];
      final rawOpacity = RegExp(r'\b(Animated)?Opacity\s*\(');

      for (final file in _dartFilesIn('lib')) {
        final code = _stripComments(file.readAsStringSync());
        if (rawOpacity.hasMatch(code)) {
          violations.add(_normalize(file.path));
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Avoid Opacity/AnimatedOpacity saveLayers in lib/ (ADR-0001): $violations',
      );
    });
  });

  group('GLOSSARY.md user-facing copy compliance', () {
    test('zero banned avoid-list terms in user-facing string literals', () {
      final bannedTerm = RegExp(
        r'(account & gdpr|account & privacy settings|instant qr sandbox|'
        r'1-64 chars|short url|short link|target link|fallback website|'
        r'free limit|quota ledger|free a slot|qr slots?|uploaded logo|'
        r'server logo|gdpr privacy & cookie|privacy & cookie policy|'
        r'link identifier|emblem)',
        caseSensitive: false,
      );
      final stringLiteral = RegExp(r"'([^'\n]*)'" '|' r'"([^"\n]*)"');

      final violations = <String>[];
      for (final file in _dartFilesIn('lib')) {
        final norm = _normalize(file.path);
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i].trim();
          if (line.startsWith('//') ||
              line.startsWith('///') ||
              line.startsWith('import ') ||
              line.startsWith('export ') ||
              line.startsWith('part ')) {
            continue;
          }
          for (final match in stringLiteral.allMatches(line)) {
            final value = match.group(1) ?? match.group(2) ?? '';
            if (bannedTerm.hasMatch(value)) {
              violations.add('$norm:${i + 1}: "$value"');
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Banned GLOSSARY.md copy found:\n${violations.join('\n')}',
      );
    });
  });
}
