import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` is the whole of the business logic and must stay runnable
/// without a device, so this test fails the build if a Flutter or
/// platform-storage import ever creeps into it. `package:crypto` is pure Dart
/// and is allowed — it is what the hash chain is built on.
void main() {
  final domain = Directory('lib/domain');

  test('the domain directory exists and holds the rules', () {
    expect(domain.existsSync(), isTrue);
    final files = domain
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files.length, greaterThanOrEqualTo(8));
  });

  test('no domain file imports Flutter or platform storage', () {
    const banned = <String>[
      'package:flutter/',
      'package:flutter_test/',
      'dart:ui',
      'dart:io',
      'package:shared_preferences/',
    ];
    final offences = <String>[];
    for (final file in domain.listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final line in file.readAsStringSync().split('\n')) {
        final t = line.trim();
        if (!t.startsWith('import ') && !t.startsWith('export ')) continue;
        for (final needle in banned) {
          if (t.contains(needle)) offences.add('${file.path}: $t');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('nothing in lib makes a network call', () {
    const banned = <String>[
      'package:http/',
      'package:dio/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
    ];
    final offences = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      for (final needle in banned) {
        if (source.contains(needle)) offences.add('${entity.path}: $needle');
      }
    }
    expect(offences, isEmpty);
  });
}
