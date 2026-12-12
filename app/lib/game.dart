// Game rules and saved state. Same save format as the web game ("shidoku.v2":
// {S: current puzzle, O: options, P: progress}) so progress moves across.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'audio/sound.dart';
import 'engine.dart';
import 'platform/platform.dart';

const diffNames = ['Easy', 'Medium', 'Hard'];

String fmt(num secs) {
  final t = secs.floor();
  final h = t ~/ 3600, m = (t ~/ 60) % 60, s = (t % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String dayLabel(DateTime d) => '${_days[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';

class PuzzleState {
  String kind; // level, daily, free
  int n, d;
  List<int> reg, sol, col, marks; // marks: 0 empty, 1 paw, 2 shiba
  int hearts, time;
  bool done, lost, relaxed;
  List<List<int>> undo;
  int? level;
  String? day;
  PuzzleState({
    required this.kind,
    required this.n,
    required this.d,
    required this.reg,
    required this.sol,
    required this.col,
    required this.marks,
    this.hearts = 3,
    this.time = 0,
    this.done = false,
    this.lost = false,
    this.relaxed = false,
    List<List<int>>? undo,
    this.level,
    this.day,
  }) : undo = undo ?? [];

  bool isSol(int i) => sol[i ~/ n] == i % n;
  int get placed => marks.where((m) => m == 2).length;

  Map<String, dynamic> toJson() => {
        'kind': kind, 'n': n, 'd': d, 'reg': reg, 'sol': sol, 'col': col, 'marks': marks,
        'hearts': hearts, 'time': time, 'done': done, 'lost': lost, 'relaxed': relaxed, 'undo': undo,
        if (level != null) 'L': level,
        if (day != null) 'day': day,
      };

  static List<int> _ints(dynamic v) => (v as List).map((e) => (e as num).toInt()).toList();

  static PuzzleState? fromJson(dynamic j) {
    try {
      if (j is! Map || j['reg'] == null) return null;
      return PuzzleState(
        kind: j['kind'] as String? ?? 'free',
        n: (j['n'] as num).toInt(),
        d: (j['d'] as num? ?? 0).toInt(),
        reg: _ints(j['reg']),
        sol: _ints(j['sol']),
        col: _ints(j['col']),
        marks: _ints(j['marks']),
        hearts: (j['hearts'] as num? ?? 3).toInt(),
        time: (j['time'] as num? ?? 0).floor(),
        done: j['done'] == true,
        lost: j['lost'] == true,
        relaxed: j['relaxed'] == true,
        undo: ((j['undo'] as List?) ?? []).map(_ints).toList(),
        level: (j['L'] as num?)?.toInt(),
        day: j['day'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class Options {
  bool hearts = true, auto = false, music = true, sfx = true;
  Map<String, dynamic> toJson() => {'hearts': hearts, 'auto': auto, 'music': music, 'sfx': sfx, 'v': 2};
  void read(dynamic j) {
    if (j is! Map) return;
    hearts = j['hearts'] as bool? ?? hearts;
    auto = j['auto'] as bool? ?? auto;
    music = j['music'] as bool? ?? music;
    sfx = j['sfx'] as bool? ?? sfx;
    if (((j['v'] as num?) ?? 1) < 2) auto = false;
  }
}

class Progress {
  int level = 1, wins = 0, streak = 0;
  bool seenHow = false;
  Map<String, int> daily = {}, best = {};
  List<int> friends = List.filled(9, 0);
  Map<String, dynamic> toJson() => {
        'level': level, 'daily': daily, 'best': best, 'wins': wins, 'seenHow': seenHow,
        'friends': friends, 'streak': streak,
      };
  void read(dynamic j) {
    if (j is! Map) return;
    Map<String, int> m(dynamic v) =>
        v is Map ? v.map((k, x) => MapEntry(k.toString(), (x as num).floor())) : <String, int>{};
    level = (j['level'] as num? ?? 1).toInt();
    wins = (j['wins'] as num? ?? 0).toInt();
    streak = (j['streak'] as num? ?? 0).toInt();
    seenHow = j['seenHow'] as bool? ?? false;
    daily = m(j['daily']);
    best = m(j['best']);
    final f = j['friends'];
    if (f is List) friends = [for (var k = 0; k < 9; k++) k < f.length ? (f[k] as num).toInt() : 0];
  }
}

enum Sheet { none, start, drawer, menu, how, win, lost, stats }

/// Something the board should animate once.
class BoardFx {
  final String kind; // burst-heart, burst-paw
  final int cell;
  final int id;
  BoardFx(this.kind, this.cell, this.id);
}

const _moods = {'idle': 3, 'good': 0, 'bad': 5, 'hint': 6, 'win': 7, 'think': 4};
const _cheer = ['Good spot!', 'That pup looks happy there.', 'Nice one.', 'Cozy!', 'Another shiba home.', 'Perfect fit.'];
const _why = {
  'row': 'This row has one open square left, so a shiba goes here.',
  'col': 'This column has one open square left, so a shiba goes here.',
  'reg': 'This color has one open square left, so a shiba goes here.',
  'look': 'A shiba here would leave some row, column or color with no room at all, so it gets a paw.',
};

String whyText(Step s) {
  final w = _why[s.why];
  if (w != null) return w;
  final l = s.line == 'row' ? 'row' : 'column';
  if (s.why == 'regLine') return 'This color only fits in one $l, so the rest of that $l gets paws.';
  if (s.why == 'lineReg') return 'This $l only has room for one color, so that color gets paws everywhere else.';
  if (s.why == 'regLines') return 'These ${s.k} colors fit only in ${s.k} ${l}s, so no other color can use them.';
  return 'These ${s.k} ${l}s only have room for ${s.k} colors, so those colors get paws everywhere else.';
}

class Game extends ChangeNotifier {
  PuzzleState? s;
  final o = Options();
  var p = Progress();
  final sound = Sound();
  Sheet sheet = Sheet.start;
  String msg = 'Tap for a paw, double-tap for a shiba.';
  List<int> hl = [];
  int lastNew = -1;
  int mascot = 3;
  int mascotPulse = 0;
  bool mascotBad = false;
  int winPulse = 0, confettiPulse = 0;
  final fx = <BoardFx>[];
  int _fxId = 0;
  String unlock = '', winBest = '', nextLabel = '';
  bool winRecord = false;
  ({int n, int d}) pick = (n: 6, d: 0);
  bool busy = false;
  bool appActive = true;
  Timer? _clock;
  final _rnd = math.Random();
  int _lastTapCell = -1;
  int _lastTapMs = 0;

  Future<void> load() async {
    dynamic d;
    try {
      final raw = await loadSave();
      if (raw != null) d = jsonDecode(raw);
    } catch (_) {}
    if (d is Map) {
      o.read(d['O']);
      p.read(d['P']);
    }
    sound.music = o.music;
    sound.sfx = o.sfx;
    final st = d is Map ? PuzzleState.fromJson(d['S']) : null;
    if (st != null) {
      s = st;
      msg = st.done ? 'Solved! Tap Puzzles for another.' : 'Welcome back. Your puzzle is right where you left it.';
    } else {
      _newPuzzle('level', level: p.level);
    }
    sheet = Sheet.start;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tickClock());
    notifyListeners();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void save() {
    try {
      writeSave(jsonEncode({'S': s?.toJson(), 'O': o.toJson(), 'P': p.toJson()}));
    } catch (_) {}
  }

  void _tickClock() {
    final st = s;
    if (st == null || st.done || st.lost || !appActive || sheet != Sheet.none) return;
    st.time++;
    if (st.time % 5 == 0) save();
    notifyListeners();
  }

  void say(String t) {
    msg = t;
    notifyListeners();
  }

  void react(String k) {
    mascot = _moods[k]!;
    mascotBad = k == 'bad';
    mascotPulse++;
  }

  void play(String name, [int arg = 0]) => sound.play(name, arg);

  void click() {
    play('click');
    buzz('tap');
  }

  // ---------- puzzles

  void _newPuzzle(String kind, {int? level, int? n, int? d}) {
    int seedN, seedD;
    int? seed;
    String? day;
    if (kind == 'level') {
      final c = levelCfg(level!);
      seedN = c.n;
      seedD = c.d;
      seed = levelSeed(level);
    } else if (kind == 'daily') {
      final t = DateTime.now();
      seedN = 7;
      seedD = 1;
      seed = dailySeed(t);
      day = dayKey(t);
    } else {
      seedN = n!;
      seedD = d!;
    }
    final pz = generate(seedN, seedD, seed);
    s = PuzzleState(
      kind: kind, n: seedN, d: seedD, reg: pz.reg, sol: pz.sol, col: pz.col,
      marks: List.filled(seedN * seedN, 0), level: level, day: day,
    );
    hl = [];
    msg = 'Tap for a paw, double-tap for a shiba.';
  }

  Future<void> startPuzzle(String kind, {int? level, int? n, int? d}) async {
    sheet = Sheet.none;
    busy = true;
    msg = 'Fetching shibas…';
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    _newPuzzle(kind, level: level, n: n, d: d);
    busy = false;
    save();
    notifyListeners();
  }

  void startLevel() => startPuzzle('level', level: p.level);
  void startDaily() => startPuzzle('daily');
  void startFree() => startPuzzle('free', n: pick.n, d: pick.d);
  void next() {
    final st = s!;
    st.kind == 'free' ? startPuzzle('free', n: st.n, d: st.d) : startLevel();
  }

  Set<int> conflicts() {
    final st = s!, n = st.n, bad = <int>{};
    final sh = [for (var i = 0; i < st.marks.length; i++) if (st.marks[i] == 2) i];
    for (final a in sh) {
      for (final b in sh) {
        if (a >= b) continue;
        final ra = a ~/ n, ca = a % n, rb = b ~/ n, cb = b % n;
        if (ra == rb || ca == cb || st.reg[a] == st.reg[b] || ((ra - rb).abs() <= 1 && (ca - cb).abs() <= 1)) {
          bad.add(a);
          bad.add(b);
        }
      }
    }
    if (o.hearts && !st.relaxed) {
      for (final i in sh) {
        if (!st.isSol(i)) bad.add(i);
      }
    }
    return bad;
  }

  List<bool> ruled() {
    final st = s!, n = st.n, out = List<bool>.filled(n * n, false);
    for (var i = 0; i < n * n; i++) {
      if (st.marks[i] != 2) continue;
      final r = i ~/ n, c = i % n;
      for (var j = 0; j < n * n; j++) {
        if (j != i && (j ~/ n == r || j % n == c || st.reg[j] == st.reg[i])) out[j] = true;
      }
      for (final j in nb8(n, i)) {
        out[j] = true;
      }
    }
    return out;
  }

  bool get playable => s != null && !s!.done && !s!.lost && !busy;

  void _push() {
    final st = s!;
    st.undo.add(List.of(st.marks));
    if (st.undo.length > 400) st.undo.removeAt(0);
  }

  void _burst(int i, String kind) {
    fx.add(BoardFx(kind, i, ++_fxId));
    final id = _fxId;
    Future.delayed(const Duration(milliseconds: 900), () {
      fx.removeWhere((f) => f.id == id);
      notifyListeners();
    });
  }

  void tap(int i) {
    final st = s!;
    final now = DateTime.now().millisecondsSinceEpoch;
    final dbl = _lastTapCell == i && now - _lastTapMs < 450;
    final cur = st.marks[i];
    _lastTapCell = i;
    _lastTapMs = now;
    final m = cur == 2 ? 0 : cur == 1 ? (dbl ? 2 : 0) : 1;
    if (!(cur == 1 && dbl)) _push();
    if (m == 2) _lastTapCell = -1;
    hl = [];
    st.marks[i] = m;
    final r = i ~/ st.n;
    if (m == 1) {
      play('paw');
      buzz('tap');
    } else if (m == 0) {
      play('clear');
      buzz('tap');
    }
    if (m == 2) {
      lastNew = i;
      if (!st.isSol(i) && o.hearts && !st.relaxed) {
        st.hearts--;
        play('wrong');
        buzz('wrong');
        react('bad');
        msg = st.hearts > 0
            ? "Oops, that shiba can't go there. ${st.hearts} heart${st.hearts == 1 ? '' : 's'} left."
            : 'Out of hearts.';
        if (st.hearts == 0) {
          st.lost = true;
          save();
          notifyListeners();
          Future.delayed(const Duration(milliseconds: 500), () {
            play('lose');
            sheet = Sheet.lost;
            notifyListeners();
          });
          return;
        }
      } else {
        play('place', r);
        buzz('place');
        if (o.hearts && !st.relaxed) {
          react('good');
          msg = st.placed < st.n ? _cheer[_rnd.nextInt(_cheer.length)] : '';
        } else {
          msg = '';
        }
        _burst(i, o.hearts && !st.relaxed ? 'heart' : 'paw');
      }
    }
    _check();
  }

  // drag painting
  int? _dragStart;
  bool _dragMoved = false;
  int _dragPaint = 1;
  final _dragSeen = <int>{};

  void dragStart(int i) {
    if (!playable) return;
    _dragStart = i;
    _dragMoved = false;
    _dragPaint = s!.marks[i] == 1 ? 0 : 1;
    _dragSeen
      ..clear()
      ..add(i);
  }

  void _paint(int i) {
    final m = s!.marks[i];
    if (_dragPaint == 1 && m == 0) {
      s!.marks[i] = 1;
    } else if (_dragPaint == 0 && m == 1) {
      s!.marks[i] = 0;
    }
  }

  void dragOver(int i) {
    if (_dragStart == null || _dragSeen.contains(i)) return;
    if (!_dragMoved) {
      _dragMoved = true;
      _push();
      hl = [];
      _paint(_dragStart!);
      play('paw');
      buzz('tap');
    }
    _dragSeen.add(i);
    final was = s!.marks[i];
    _paint(i);
    if (s!.marks[i] != was) {
      play('paw');
      buzz('tap');
    }
    notifyListeners();
  }

  void dragEnd({bool cancel = false}) {
    final start = _dragStart;
    _dragStart = null;
    if (start == null) return;
    if (_dragMoved) {
      save();
    } else if (!cancel) {
      tap(start);
    }
  }

  void _check() {
    final st = s!;
    var ok = st.placed == st.n;
    if (ok) {
      for (var i = 0; i < st.marks.length; i++) {
        if (st.marks[i] == 2 && !st.isSol(i)) ok = false;
      }
    }
    if (ok) _win();
    save();
    notifyListeners();
  }

  void _win() {
    final st = s!;
    st.done = true;
    hl = [];
    final k = '${st.n}-${st.d}', t = st.time;
    p.wins++;
    winRecord = p.best[k] == null || t < p.best[k]!;
    if (winRecord) p.best[k] = t;
    for (final c in st.col) {
      p.friends[c]++;
    }
    unlock = '';
    if (st.kind == 'level' && st.level! >= p.level) {
      p.level = st.level! + 1;
      final nx = levelCfg(p.level).n;
      if (nx > st.n) unlock = 'New: $nx×$nx boards unlocked!';
    }
    if (st.kind == 'daily' && p.daily[st.day] == null) {
      final y = DateTime.now().subtract(const Duration(days: 1));
      p.streak = p.daily[dayKey(y)] != null ? p.streak + 1 : 1;
      unlock = p.streak > 1 ? '${p.streak}-day streak!' : '';
    }
    if (st.kind == 'daily') p.daily[st.day!] = math.min(t, p.daily[st.day] ?? t);
    winBest = winRecord
        ? 'Best ${st.n}×${st.n} ${diffNames[st.d]} time so far!'
        : 'Best ${st.n}×${st.n} ${diffNames[st.d]} time is ${fmt(p.best[k]!)}.';
    nextLabel = st.kind == 'level' ? 'Level ${p.level}' : st.kind == 'daily' ? 'Back to Level ${p.level}' : 'Another one';
    msg = 'Solved! Every shiba has its own spot.';
    react('win');
    play('win');
    buzz('win');
    winPulse++;
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (s == st && st.done) {
        sheet = Sheet.win;
        confettiPulse++;
        if (unlock.isNotEmpty) play('level');
        notifyListeners();
      }
    });
  }

  String get modeLabel {
    final st = s;
    if (st == null) return '';
    return st.kind == 'level'
        ? 'Level ${st.level} · ${st.n}×${st.n}'
        : st.kind == 'daily'
            ? 'Daily · ${st.n}×${st.n}'
            : '${st.n}×${st.n} ${diffNames[st.d]}';
  }

  String get shareText {
    final st = s!;
    final hearts = o.hearts && !st.relaxed ? ' with ${st.hearts} of 3 hearts' : '';
    return 'I solved Shidoku: Shiba Puzzle $modeLabel in ${fmt(st.time)}$hearts! 🐕';
  }

  void hint() {
    final st = s;
    if (st == null || st.done || st.lost) return;
    final before = st.marks.join();
    _hint();
    if (st.marks.join() != before) {
      play('hint');
      buzz('place');
      react('hint');
    }
    notifyListeners();
  }

  void _hint() {
    final st = s!, n = st.n;
    final wrong = [for (var i = 0; i < n * n; i++) if (st.marks[i] == 2 && !st.isSol(i)) i];
    if (wrong.isNotEmpty) {
      _push();
      st.marks[wrong.first] = 1;
      hl = [wrong.first];
      msg = 'This shiba was in the wrong spot, so it became a paw.';
      save();
      return;
    }
    final wp = [for (var i = 0; i < n * n; i++) if (st.marks[i] == 1 && st.isSol(i)) i];
    if (wp.isNotEmpty) {
      _push();
      st.marks[wp.first] = 0;
      hl = [wp.first];
      msg = 'A shiba belongs here, so this paw had to go.';
      save();
      return;
    }
    if (!o.auto) {
      final dots = ruled();
      final cells = [for (var i = 0; i < n * n; i++) if (st.marks[i] == 0 && dots[i]) i];
      if (cells.isNotEmpty) {
        _push();
        for (final i in cells) {
          st.marks[i] = 1;
        }
        hl = cells;
        msg = 'Squares in line with, in the same color as, or touching a shiba can never hold another.';
        save();
        return;
      }
    }
    final stt = st.marks.map((m) => m == 1 ? 0 : 1).toList();
    for (var i = 0; i < n * n; i++) {
      if (st.marks[i] == 2) placeOn(n, st.reg, stt, i);
    }
    final x = step(n, st.reg, stt, 2);
    _push();
    if (x == null) {
      var r = 0;
      while (r < n && st.marks[r * n + st.sol[r]] == 2) {
        r++;
      }
      if (r >= n) return;
      final i = r * n + st.sol[r];
      st.marks[i] = 2;
      hl = [i];
      lastNew = i;
      msg = 'Here is a shiba to get you going.';
      _check();
      return;
    }
    if (x.t == 'place') {
      st.marks[x.i] = 2;
      hl = [x.i];
      lastNew = x.i;
    } else {
      for (final i in x.cells) {
        st.marks[i] = 1;
      }
      hl = x.cells;
    }
    msg = whyText(x);
    _check();
  }

  void undo() {
    final st = s;
    if (st == null || st.done || st.lost) return;
    if (st.undo.isEmpty) {
      say('Nothing to undo.');
      return;
    }
    st.marks = st.undo.removeLast();
    hl = [];
    msg = '';
    click();
    save();
    notifyListeners();
  }

  void restart() {
    final st = s!;
    sheet = Sheet.none;
    st.marks = List.filled(st.n * st.n, 0);
    st.undo = [];
    st.hearts = 3;
    st.time = 0;
    st.lost = false;
    st.done = false;
    hl = [];
    msg = 'Fresh start on the same puzzle.';
    click();
    react('idle');
    save();
    notifyListeners();
  }

  void keepGoing() {
    sheet = Sheet.none;
    s!.lost = false;
    s!.relaxed = true;
    msg = 'Hearts are off for this puzzle. Take your time.';
    save();
    notifyListeners();
  }

  void resetProgress() {
    p = Progress()..seenHow = true;
    save();
    msg = 'Progress reset. Fresh start!';
    notifyListeners();
  }

  // ---------- sheets and options

  void open(Sheet x) {
    sheet = x;
    notifyListeners();
  }

  void close() {
    if (sheet == Sheet.menu && s == null) return;
    sheet = Sheet.none;
    notifyListeners();
  }

  /// Back to the title screen. The puzzle, clock and progress stay as they are
  /// (the clock pauses while a sheet is open), so Play picks up where you left off.
  void toMenu() {
    click();
    save();
    sheet = Sheet.start;
    notifyListeners();
  }

  void playPressed() {
    sound.start();
    sound.setMusic(o.music);
    play('level');
    sheet = (s?.lost ?? false) ? Sheet.lost : Sheet.none;
    react('idle');
    if (!p.seenHow) {
      p.seenHow = true;
      save();
      Future.delayed(const Duration(milliseconds: 250), () => open(Sheet.how));
    }
    notifyListeners();
  }

  void setOption(String k, bool v) {
    switch (k) {
      case 'hearts':
        o.hearts = v;
      case 'auto':
        o.auto = v;
      case 'music':
        o.music = v;
        sound.start();
        sound.setMusic(v);
      case 'sfx':
        o.sfx = v;
        sound.sfx = v;
        sound.start();
        if (v) play('click');
    }
    save();
    notifyListeners();
  }

  bool get soundOn => o.music || o.sfx;
  void toggleSound() {
    final on = !soundOn;
    o.music = on;
    o.sfx = on;
    sound.sfx = on;
    sound.start();
    sound.setMusic(on);
    save();
    if (on) play('click');
    notifyListeners();
  }

  void setPick({int? n, int? d}) {
    pick = (n: n ?? pick.n, d: d ?? pick.d);
    click();
    notifyListeners();
  }

  void lifecycle(bool active) {
    appActive = active;
    sound.suspend(!active);
    if (!active) save();
  }
}
