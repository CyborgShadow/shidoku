// Puzzle engine, ported line for line from the original web game so that every
// level and daily puzzle comes out exactly the same (same seeds, same random
// number order). test/engine_parity_test.dart checks this against the original.
//
// The puzzle: an n×n grid split into n colored regions. Place one shiba in every
// row, column and region, and no two shibas may touch, not even diagonally.

import 'dart:math' as math;

const int _m32 = 0xffffffff;

/// 32-bit integer multiply that gives the same answer on native and on the web.
int _imul(int a, int b) {
  a &= _m32;
  b &= _m32;
  final ah = (a >> 16) & 0xffff, al = a & 0xffff;
  final bh = (b >> 16) & 0xffff, bl = b & 0xffff;
  return ((al * bl) + ((((ah * bl) + (al * bh)) & 0xffff) << 16)) & _m32;
}

/// mulberry32, the seeded generator the web game uses.
double Function() mulberry(int seed) {
  var a = seed & _m32;
  return () {
    a = (a + 0x6D2B79F5) & _m32;
    var t = _imul(a ^ (a >> 15), 1 | a);
    t = ((t + _imul(t ^ (t >> 7), 61 | t)) & _m32) ^ t;
    return ((t ^ (t >> 14)) & _m32) / 4294967296;
  };
}

final math.Random _sysRandom = math.Random();
double _sys() => _sysRandom.nextDouble();

class _Rng {
  double Function() next = _sys;
  int ri(int k) => (next() * k).floor();
  List<T> shuf<T>(List<T> a) {
    for (var i = a.length - 1; i > 0; i--) {
      final j = ri(i + 1);
      final t = a[i];
      a[i] = a[j];
      a[j] = t;
    }
    return a;
  }
}

final _Rng _r = _Rng();

List<int> range(int k) => List<int>.generate(k, (i) => i);

List<int> nb4(int n, int i) {
  final r = i ~/ n, c = i % n, o = <int>[];
  if (r > 0) o.add(i - n);
  if (r < n - 1) o.add(i + n);
  if (c > 0) o.add(i - 1);
  if (c < n - 1) o.add(i + 1);
  return o;
}

List<int> nb8(int n, int i) {
  final r = i ~/ n, c = i % n, o = <int>[];
  for (var dr = -1; dr <= 1; dr++) {
    for (var dc = -1; dc <= 1; dc++) {
      if (dr == 0 && dc == 0) continue;
      final y = r + dr, x = c + dc;
      if (y >= 0 && y < n && x >= 0 && x < n) o.add(y * n + x);
    }
  }
  return o;
}

// 1. hidden answer: one shiba per row and column, none touching diagonally
List<int> placePerm(int n) {
  final p = List<int>.filled(n, 0);
  final used = List<bool>.filled(n, false);
  bool rec(int r) {
    if (r == n) return true;
    for (final c in _r.shuf(range(n))) {
      if (used[c] || (r > 0 && (p[r - 1] - c).abs() <= 1)) continue;
      used[c] = true;
      p[r] = c;
      if (rec(r + 1)) return true;
      used[c] = false;
    }
    return false;
  }

  rec(0);
  return p;
}

// 2. grow one color region from each shiba by weighted random flood fill
List<int> growRegions(int n, List<int> p) {
  final reg = List<int>.filled(n * n, -1);
  final w = range(n).map((_) => 0.25 + _r.next() * 2).toList();
  for (var r = 0; r < n; r++) {
    reg[r * n + p[r]] = r;
  }
  var left = n * n - n;
  while (left > 0) {
    final cand = <List<int>>[];
    double tot = 0;
    for (var i = 0; i < n * n; i++) {
      if (reg[i] < 0) {
        for (final j in nb4(n, i)) {
          if (reg[j] >= 0) {
            cand.add([i, reg[j]]);
            tot += w[reg[j]];
          }
        }
      }
    }
    var x = _r.next() * tot;
    var k = 0;
    for (; k < cand.length - 1; k++) {
      x -= w[cand[k][1]];
      if (x <= 0) break;
    }
    reg[cand[k][0]] = cand[k][1];
    left--;
  }
  return reg;
}

// exact solver: row by row backtracking, returns up to `limit` solutions
List<List<int>> solveAll(int n, List<int> reg, int limit) {
  final uc = List<bool>.filled(n, false), ug = List<bool>.filled(n, false);
  final p = List<int>.filled(n, 0);
  final out = <List<int>>[];
  bool rec(int r) {
    if (r == n) {
      out.add(List<int>.of(p));
      return out.length >= limit;
    }
    for (var c = 0; c < n; c++) {
      final g = reg[r * n + c];
      if (uc[c] || ug[g] || (r > 0 && (p[r - 1] - c).abs() <= 1)) continue;
      uc[c] = ug[g] = true;
      p[r] = c;
      if (rec(r + 1)) return true;
      uc[c] = ug[g] = false;
    }
    return false;
  }

  rec(0);
  return out;
}

bool connected(int n, List<int> reg, int g) {
  final cells = range(n * n).where((i) => reg[i] == g).toList();
  if (cells.isEmpty) return false;
  final seen = <int>{cells[0]};
  final q = <int>[cells[0]];
  while (q.isNotEmpty) {
    final i = q.removeLast();
    for (final j in nb4(n, i)) {
      if (reg[j] == g && !seen.contains(j)) {
        seen.add(j);
        q.add(j);
      }
    }
  }
  return seen.length == cells.length;
}

// 3. repair: while a second answer exists, hand one of its cells to a
// neighboring color so it breaks
bool makeUnique(int n, List<int> p, List<int> reg) {
  for (var it = 0; it < 300; it++) {
    final s = solveAll(n, reg, 2);
    if (s.length == 1) return true;
    final alt = s.firstWhere((q) {
      for (var r = 0; r < q.length; r++) {
        if (q[r] != p[r]) return true;
      }
      return false;
    });
    var moved = false;
    final cells = <int>[];
    for (var r = 0; r < alt.length; r++) {
      final i = r * n + alt[r];
      if (p[i ~/ n] != i % n) cells.add(i);
    }
    for (final i in _r.shuf(cells)) {
      final g = reg[i];
      final hs = <int>{for (final j in nb4(n, i)) reg[j]}.where((h) => h != g).toList();
      for (final h in _r.shuf(hs)) {
        reg[i] = h;
        if (connected(n, reg, g)) {
          moved = true;
          break;
        }
        reg[i] = g;
      }
      if (moved) break;
    }
    if (!moved) return false;
  }
  return false;
}

// ---- human-style reasoning, one deduction at a time. st: 1 open, 0 ruled out, 2 shiba

class Unit {
  final String k; // 'row', 'col' or 'reg'
  final int g;
  final List<int> c;
  const Unit(this.k, this.c, [this.g = -1]);
}

List<Unit> units(int n, List<int> reg) {
  final u = <Unit>[];
  for (var r = 0; r < n; r++) {
    u.add(Unit('row', range(n).map((c) => r * n + c).toList()));
  }
  for (var c = 0; c < n; c++) {
    u.add(Unit('col', range(n).map((r) => r * n + c).toList()));
  }
  for (var g = 0; g < n; g++) {
    u.add(Unit('reg', range(n * n).where((i) => reg[i] == g).toList(), g));
  }
  return u;
}

void placeOn(int n, List<int> reg, List<int> st, int i) {
  st[i] = 2;
  final r = i ~/ n, c = i % n;
  for (var j = 0; j < n * n; j++) {
    if (st[j] == 1 && (j ~/ n == r || j % n == c || reg[j] == reg[i])) st[j] = 0;
  }
  for (final j in nb8(n, i)) {
    if (st[j] == 1) st[j] = 0;
  }
}

bool dead(int n, List<Unit> u, List<int> st) => u.any((x) => !x.c.any((i) => st[i] != 0));

List<List<T>> combos<T>(List<T> arr, int k) {
  final out = <List<T>>[];
  final acc = <T>[];
  void rec(int s) {
    if (acc.length == k) {
      out.add(List<T>.of(acc));
      return;
    }
    for (var i = s; i < arr.length; i++) {
      acc.add(arr[i]);
      rec(i + 1);
      acc.removeLast();
    }
  }

  rec(0);
  return out;
}

/// One deduction. [t] is 'place' (cell [i]) or 'elim' (cells [cells]).
class Step {
  final String t;
  final int i;
  final List<int> cells;
  final String why;
  final int k;
  final String line;
  const Step.place(this.i, this.why)
      : t = 'place',
        cells = const [],
        k = 0,
        line = '';
  const Step.elim(this.cells, this.why, {this.k = 0, this.line = ''})
      : t = 'elim',
        i = -1;
}

Step? step(int n, List<int> reg, List<int> st, int level, [List<Unit>? uu]) {
  final u = uu ?? units(n, reg);
  List<int> open(Unit x) => x.c.where((i) => st[i] == 1).toList();
  bool done(Unit x) => x.c.any((i) => st[i] == 2);
  // singles
  for (final x in u) {
    if (!done(x)) {
      final o = open(x);
      if (o.length == 1) return Step.place(o[0], x.k);
    }
  }
  // confinement and sets of k lines vs k colors
  final regs = u.where((x) => x.k == 'reg' && !done(x)).toList();
  final maxK = level >= 1 ? 3 : 1;
  for (var k = 1; k <= maxK; k++) {
    for (final l in const ['row', 'col']) {
      int lineOf(int i) => l == 'row' ? i ~/ n : i % n;
      for (final set in combos(regs, k)) {
        final ls = <int>{};
        for (final x in set) {
          for (final i in open(x)) {
            ls.add(lineOf(i));
          }
        }
        if (ls.length == k) {
          final gs = set.map((x) => x.g).toSet();
          final el = range(n * n).where((i) => st[i] == 1 && ls.contains(lineOf(i)) && !gs.contains(reg[i])).toList();
          if (el.isNotEmpty) return Step.elim(el, k == 1 ? 'regLine' : 'regLines', k: k, line: l);
        }
      }
      final lu = u.where((x) => x.k == l && !done(x)).toList();
      for (final set in combos(lu, k)) {
        final gs = <int>{};
        for (final x in set) {
          for (final i in open(x)) {
            gs.add(reg[i]);
          }
        }
        if (gs.length == k) {
          final ins = set.expand((x) => x.c).toSet();
          final el = range(n * n).where((i) => st[i] == 1 && gs.contains(reg[i]) && !ins.contains(i)).toList();
          if (el.isNotEmpty) return Step.elim(el, k == 1 ? 'lineReg' : 'linesReg', k: k, line: l);
        }
      }
    }
  }
  if (level >= 2) {
    for (var i = 0; i < n * n; i++) {
      if (st[i] == 1) {
        final t = List<int>.of(st);
        placeOn(n, reg, t, i);
        if (dead(n, u, t)) return Step.elim([i], 'look');
      }
    }
  }
  return null;
}

bool logicSolve(int n, List<int> reg, int level) {
  final st = List<int>.filled(n * n, 1);
  final u = units(n, reg);
  for (var g = 0; g < 400; g++) {
    if (st.where((v) => v == 2).length == n) return true;
    final s = step(n, reg, st, level, u);
    if (s == null) return false;
    if (s.t == 'place') {
      placeOn(n, reg, st, s.i);
    } else {
      for (final i in s.cells) {
        st[i] = 0;
      }
    }
  }
  return false;
}

int grade(int n, List<int> reg) {
  for (var l = 0; l < 3; l++) {
    if (logicSolve(n, reg, l)) return l;
  }
  return 3;
}

class Puzzle {
  final int n;
  final List<int> reg; // region index of every cell
  final List<int> sol; // column of the shiba in each row
  final int grade; // 0 easy, 1 medium, 2 hard
  List<int> col; // which shiba (0..8) each region gets
  Puzzle(this.n, this.reg, this.sol, this.grade, [this.col = const []]);
}

/// Builds a puzzle. diff 0 easy, 1 medium, 2 hard. A null seed gives a fresh random one.
Puzzle generate(int n, int diff, int? seed) {
  _r.next = seed == null ? _sys : mulberry(seed);
  Puzzle? best;
  for (var a = 0; a < 60; a++) {
    final p = placePerm(n), reg = growRegions(n, p);
    if (!makeUnique(n, p, reg)) continue;
    final g = grade(n, reg);
    if (g > 2) continue;
    final pz = Puzzle(n, reg, p, g);
    if (g == diff) {
      best = pz;
      break;
    }
    if (best == null || (g - diff).abs() < (best.grade - diff).abs()) best = pz;
  }
  // shuffle which shiba/color each region gets
  best!.col = _r.shuf(range(9)).sublist(0, n);
  _r.next = _sys;
  return best;
}

/// Board size and difficulty for a level, same curve as the web game.
({int n, int d}) levelCfg(int l) =>
    (n: l <= 3 ? 5 : l <= 10 ? 6 : l <= 22 ? 7 : l <= 40 ? 8 : 9, d: (l - 1) % 3);

int levelSeed(int l) => 1000 + l * 7919;
int dailySeed(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
