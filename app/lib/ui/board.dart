import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../art.dart';
import '../game.dart';
import 'theme.dart';

class BoardView extends StatefulWidget {
  final Game g;
  const BoardView(this.g, {super.key});
  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  int wiggleCell = -1, wigglePulse = 0;
  Timer? _idle;
  final _rnd = math.Random();
  int? _pointer;

  @override
  void initState() {
    super.initState();
    _idle = Timer.periodic(const Duration(milliseconds: 3500), (_) {
      final s = widget.g.s;
      if (s == null || s.done || !widget.g.appActive) return;
      final cs = [for (var i = 0; i < s.marks.length; i++) if (s.marks[i] == 2) i];
      if (cs.isEmpty) return;
      setState(() {
        wiggleCell = cs[_rnd.nextInt(cs.length)];
        wigglePulse++;
      });
    });
  }

  @override
  void dispose() {
    _idle?.cancel();
    super.dispose();
  }

  int? _cellAt(Offset local, double size, int n) {
    const border = 3.0;
    final inner = size - border * 2;
    final x = local.dx - border, y = local.dy - border;
    if (x < 0 || y < 0 || x >= inner || y >= inner) return null;
    final c = (x / inner * n).floor().clamp(0, n - 1), r = (y / inner * n).floor().clamp(0, n - 1);
    return r * n + c;
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g, s = g.s!;
    final n = s.n;
    final bad = g.conflicts();
    final dots = g.o.auto ? g.ruled() : null;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final lastNew = g.lastNew;
    g.lastNew = -1;
    return LayoutBuilder(builder: (context, box) {
      final size = math.min(box.maxWidth, box.maxHeight);
      final narrow = MediaQuery.sizeOf(context).width < 860;
      const border = 3.0;
      final cell = (size - border * 2) / n;
      final kids = <Widget>[
        Positioned.fill(child: CustomPaint(painter: _BoardPainter(s, g.hl, bad))),
      ];
      for (var i = 0; i < n * n; i++) {
        final r = i ~/ n, c = i % n, m = s.marks[i];
        final shibaIdx = s.col[s.reg[i]];
        Widget? token;
        if (m == 2) {
          token = _Token(
            key: ValueKey('t$i-${s.hashCode}'),
            shiba: shibaIdx,
            popped: i == lastNew,
            bad: bad.contains(i),
            hopDelay: s.done ? r * 80 : -1,
            winPulse: g.winPulse,
            wiggle: i == wiggleCell ? wigglePulse : 0,
            reduce: reduce,
          );
        } else if (m == 1 || (dots != null && dots[i])) {
          token = Center(child: Opacity(opacity: .55, child: Paw(size: cell * .52)));
        }
        final label = 'Row ${r + 1} column ${c + 1}, ${shibas[shibaIdx].name}\'s color'
            '${m == 2 ? ', shiba' : m == 1 ? ', paw mark' : ''}';
        kids.add(Positioned(
          left: border + c * cell,
          top: border + r * cell,
          width: cell,
          height: cell,
          child: Semantics(
            label: label,
            button: true,
            onTap: g.playable ? () => g.tap(i) : null,
            child: token == null ? const SizedBox.expand() : Padding(padding: EdgeInsets.all(cell * .08), child: token),
          ),
        ));
      }
      if (!reduce) {
        for (final f in g.fx) {
          final r = f.cell ~/ n, c = f.cell % n;
          kids.add(Positioned(
            key: ValueKey('fx${f.id}'),
            left: border + (c + .5) * cell,
            top: border + (r + .5) * cell,
            child: _Burst(kind: f.kind, dist: cell),
          ));
        }
      }
      return Center(
        child: Listener(
          onPointerDown: (e) {
            if (_pointer != null || !g.playable) return;
            final i = _cellAt(e.localPosition, size, n);
            if (i == null) return;
            _pointer = e.pointer;
            g.dragStart(i);
          },
          onPointerMove: (e) {
            if (e.pointer != _pointer) return;
            final i = _cellAt(e.localPosition, size, n);
            if (i != null) g.dragOver(i);
          },
          onPointerUp: (e) {
            if (e.pointer != _pointer) return;
            _pointer = null;
            g.dragEnd();
          },
          onPointerCancel: (e) {
            if (e.pointer != _pointer) return;
            _pointer = null;
            g.dragEnd(cancel: true);
          },
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: plum,
              borderRadius: BorderRadius.circular(narrow ? 14 : 16),
            ),
            clipBehavior: Clip.none,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(narrow ? 12 : 14),
              clipBehavior: Clip.antiAlias,
              child: Stack(clipBehavior: Clip.none, children: kids),
            ),
          ),
        ),
      );
    });
  }
}

class _BoardPainter extends CustomPainter {
  final PuzzleState s;
  final List<int> hl;
  final Set<int> bad;
  _BoardPainter(this.s, this.hl, this.bad);

  @override
  void paint(Canvas canvas, Size size) {
    const border = 3.0;
    final n = s.n, cell = (size.width - border * 2) / n;
    Rect rc(int i) => Rect.fromLTWH(border + (i % n) * cell, border + (i ~/ n) * cell, cell, cell);
    for (var i = 0; i < n * n; i++) {
      canvas.drawRect(rc(i).inflate(.5), Paint()..color = lawn[s.col[s.reg[i]]]);
    }
    final thin = Paint()
      ..color = const Color(0x382A1442)
      ..strokeWidth = 1;
    final thick = Paint()
      ..color = plum
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.square;
    for (var i = 0; i < n * n; i++) {
      final r = i ~/ n, c = i % n, x = rc(i);
      if (c < n - 1) {
        final t = s.reg[i + 1] != s.reg[i];
        canvas.drawLine(x.topRight, x.bottomRight, t ? thick : thin);
      }
      if (r < n - 1) {
        final t = s.reg[i + n] != s.reg[i];
        canvas.drawLine(x.bottomLeft, x.bottomRight, t ? thick : thin);
      }
    }
    for (final i in hl) {
      final x = rc(i);
      canvas.drawRect(x.deflate(2), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFFFFFFFF));
      canvas.drawRect(x.deflate(5.5), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = accent);
    }
    for (final i in bad) {
      if (s.marks[i] != 2) continue;
      final x = rc(i).deflate(cell * .06);
      canvas.drawOval(x, Paint()..color = const Color(0x2EE5383B));
      canvas.drawOval(x.deflate(1.5), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFE5383B));
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

/// A shiba on the board: pops in, shakes when wrong, hops on a win, wiggles when idle.
class _Token extends StatefulWidget {
  final int shiba, hopDelay, winPulse, wiggle;
  final bool popped, bad, reduce;
  const _Token({
    super.key,
    required this.shiba,
    required this.popped,
    required this.bad,
    required this.hopDelay,
    required this.winPulse,
    required this.wiggle,
    required this.reduce,
  });
  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this);
  String kind = '';

  void run(String k, int ms, {int delay = 0, int repeat = 1}) {
    if (widget.reduce) return;
    kind = k;
    c.duration = Duration(milliseconds: ms);
    Future.delayed(Duration(milliseconds: delay), () async {
      for (var x = 0; x < repeat && mounted; x++) {
        await c.forward(from: 0);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.popped) run(widget.bad ? 'shake' : 'pop', widget.bad ? 350 : 280);
    if (widget.hopDelay >= 0) run('hop', 600, delay: widget.hopDelay, repeat: 2);
  }

  @override
  void didUpdateWidget(covariant _Token old) {
    super.didUpdateWidget(old);
    if (widget.hopDelay >= 0 && (old.hopDelay < 0 || old.winPulse != widget.winPulse)) {
      run('hop', 600, delay: widget.hopDelay, repeat: 2);
    } else if (widget.wiggle != old.wiggle && widget.wiggle != 0 && !c.isAnimating) {
      run('wig', 800);
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        child: Shiba(widget.shiba),
        builder: (context, child) {
          final t = c.value;
          if (t == 0 || t == 1) return child!;
          switch (kind) {
            case 'pop':
              final sc = t < .7 ? .4 + (1.12 - .4) * (t / .7) : 1.12 - .12 * ((t - .7) / .3);
              return Transform.scale(scale: sc, child: child);
            case 'shake':
              final x = math.sin(t * math.pi * 4) * .08;
              return FractionalTranslation(translation: Offset(x, 0), child: child);
            case 'hop':
              final k = math.sin(t * math.pi);
              return FractionalTranslation(
                  translation: Offset(0, -.14 * k), child: Transform.scale(scale: 1 + .08 * k, child: child));
            case 'wig':
              double a;
              double y = 0;
              if (t < .2) {
                a = -10 * t / .2;
              } else if (t < .45) {
                a = -10 + 19 * (t - .2) / .25;
                y = -.06 * (t - .2) / .25;
              } else if (t < .7) {
                a = 9 - 13 * (t - .45) / .25;
                y = -.06 * (1 - (t - .45) / .25);
              } else {
                a = -4 * (1 - (t - .7) / .3);
              }
              return FractionalTranslation(
                  translation: Offset(0, y), child: Transform.rotate(angle: a * math.pi / 180, child: child));
          }
          return child!;
        },
      );
}

class _Burst extends StatefulWidget {
  final String kind;
  final double dist;
  const _Burst({required this.kind, required this.dist});
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))..forward();
  final rnd = math.Random();
  late final dirs = List.generate(6, (k) {
    final a = k / 6 * 6.283 + rnd.nextDouble() * .5, d = widget.dist * (.6 + rnd.nextDouble() * .4);
    return Offset(math.cos(a) * d, math.sin(a) * d - widget.dist * .3);
  });
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final t = Curves.easeOut.transform(c.value);
            return SizedBox(
              width: 0,
              height: 0,
              child: OverflowBox(
                maxWidth: 400,
                maxHeight: 400,
                child: Stack(clipBehavior: Clip.none, children: [
                  for (final d in dirs)
                    Transform.translate(
                      offset: d * t,
                      child: Opacity(
                        opacity: 1 - c.value,
                        child: Transform.scale(
                          scale: .4 + .6 * t,
                          child: widget.kind == 'heart' ? const HeartIcon(size: 16) : const Paw(size: 16),
                        ),
                      ),
                    ),
                ]),
              ),
            );
          },
        ),
      );
}
