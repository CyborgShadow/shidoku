// The Flutter game must make exactly the same puzzles as the original web game,
// so levels and daily puzzles match across devices and saved progress carries over.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shidoku/engine.dart';

import 'fixtures/parity_data.dart';

void main() {
  final rows = (jsonDecode(parityJson) as List).cast<Map<String, dynamic>>();

  test('fixture is not empty', () => expect(rows.length, greaterThan(300)));

  for (final r in rows) {
    final name = r['kind'] == 'level' ? 'level ${r['L']}' : 'daily ${r['seed']}';
    test('$name matches the web game', () {
      final p = generate(r['n'] as int, r['d'] as int, r['seed'] as int);
      expect(p.reg, List<int>.from(r['reg'] as List), reason: 'regions');
      expect(p.sol, List<int>.from(r['sol'] as List), reason: 'answer');
      expect(p.col, List<int>.from(r['col'] as List), reason: 'shibas');
      expect(p.grade, r['grade']);
    });
  }

  test('every level has exactly one answer', () {
    for (var l = 1; l <= 60; l++) {
      final c = levelCfg(l);
      final p = generate(c.n, c.d, levelSeed(l));
      expect(solveAll(p.n, p.reg, 2).length, 1, reason: 'level $l');
    }
  });

  test('random free-play puzzles are valid', () {
    for (var k = 0; k < 20; k++) {
      final p = generate(5 + k % 5, k % 3, null);
      expect(solveAll(p.n, p.reg, 2).length, 1);
      expect(p.col.toSet().length, p.n);
    }
  });
}
