// All art is vector, drawn from the same SVG shapes as the web game.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

class ShibaInfo {
  final String name, bg, coat, eye;
  final String? acc;
  final bool tongue;
  const ShibaInfo(this.name, this.bg, this.coat, this.eye, {this.acc, this.tongue = false});
}

const shibas = <ShibaInfo>[
  ShibaInfo('Momo', '#ff4f8b', 'red', 'happy', tongue: true),
  ShibaInfo('Kuro', '#ff8a00', 'black', 'dot', acc: 'bandana'),
  ShibaInfo('Cheech', '#ffd000', 'red', 'shades'),
  ShibaInfo('Hana', '#8ac926', 'cream', 'dot', acc: 'flower'),
  ShibaInfo('Pip', '#00b4a6', 'sesame', 'happy', acc: 'hat'),
  ShibaInfo('Nori', '#3ab0ff', 'red', 'sleepy', acc: 'bell'),
  ShibaInfo('Kiki', '#4f46e5', 'cream', 'sparkle', acc: 'crown'),
  ShibaInfo('Bean', '#a855f7', 'black', 'wink', acc: 'bow', tongue: true),
  ShibaInfo('Yuzu', '#e5383b', 'sesame', 'dot', acc: 'leaf', tongue: true),
];

/// Lawn color of each shiba's region on the board.
const lawn = <Color>[
  Color(0xFFFF9CC6), Color(0xFFFFB35C), Color(0xFFFFE45C), Color(0xFFB5E86A), Color(0xFF6FDED1),
  Color(0xFF8FD0FF), Color(0xFFA9ADFF), Color(0xFFD4A3FF), Color(0xFFFF8A80),
];

const _coat = {
  'red': ['#ea8a3b', '#fff4e3', '#ffb4a2'],
  'black': ['#3a2e2a', '#fbe3c2', '#f0c39c'],
  'cream': ['#f4dbab', '#fffbf3', '#ffc2b0'],
  'sesame': ['#c9773e', '#fff1dc', '#ffb4a2'],
};
const _dk = '#2a1712';

String _n(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

String _eye(String t, num x, num y) {
  if (t == 'dot') {
    return '<circle cx="${_n(x)}" cy="${_n(y)}" r="4.3" fill="$_dk"/><circle cx="${_n(x + 1.5)}" cy="${_n(y - 1.6)}" r="1.5" fill="#fff"/>';
  }
  if (t == 'sparkle') {
    return '<circle cx="${_n(x)}" cy="${_n(y)}" r="5.4" fill="$_dk"/><circle cx="${_n(x + 1.7)}" cy="${_n(y - 1.9)}" r="1.9" fill="#fff"/><circle cx="${_n(x - 1.6)}" cy="${_n(y + 1.8)}" r="1" fill="#fff"/>';
  }
  if (t == 'sleepy') {
    return '<path d="M${_n(x - 5)} ${_n(y)} Q${_n(x)} ${_n(y + 4.5)} ${_n(x + 5)} ${_n(y)}" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>';
  }
  return '<path d="M${_n(x - 5)} ${_n(y + 1.5)} Q${_n(x)} ${_n(y - 5.5)} ${_n(x + 5)} ${_n(y + 1.5)}" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>';
}

String _shibaSvg(ShibaInfo s) {
  final c = _coat[s.coat]!;
  final coat = c[0], mask = c[1], ear = c[2];
  final o = StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">');
  o.write('<circle cx="50" cy="52" r="47" fill="${s.bg}"/><ellipse cx="50" cy="90" rx="30" ry="5" fill="#000" opacity=".12"/>');
  o.write('<g stroke="$coat" stroke-width="5" stroke-linejoin="round" fill="$coat"><path d="M22 44 L26 13 L47 31Z"/><path d="M78 44 L74 13 L53 31Z"/></g>');
  o.write('<path d="M28 36 L29.5 21 L40 31Z M72 36 L70.5 21 L60 31Z" fill="$ear"/>');
  o.write('<ellipse cx="50" cy="57" rx="35" ry="29" fill="$coat"/>');
  if (s.coat == 'sesame') o.write('<path d="M34 34 Q50 24 66 34 Q58 40 50 36 Q42 40 34 34Z" fill="#8c4a22" opacity=".55"/>');
  o.write('<path d="M22 63 Q28 50 40 54 Q50 59 60 54 Q72 50 78 63 Q74 84 50 86 Q26 84 22 63Z" fill="$mask"/>');
  o.write('<circle cx="38" cy="42.5" r="3.2" fill="$mask"/><circle cx="62" cy="42.5" r="3.2" fill="$mask"/>');
  if (s.coat == 'black' && s.eye != 'shades') {
    o.write('<circle cx="39" cy="52" r="7" fill="$mask"/><circle cx="61" cy="52" r="7" fill="$mask"/>');
  }
  o.write('<ellipse cx="29" cy="66" rx="5.5" ry="3.4" fill="#ff7f9c" opacity=".55"/><ellipse cx="71" cy="66" rx="5.5" ry="3.4" fill="#ff7f9c" opacity=".55"/>');
  if (s.eye == 'shades') {
    o.write('<g fill="#1b1730"><rect x="28" y="46" width="19" height="12" rx="5"/><rect x="53" y="46" width="19" height="12" rx="5"/><rect x="45" y="49" width="10" height="3" rx="1.5"/></g><path d="M31 49 L36 49 M56 49 L61 49" stroke="#fff" stroke-width="2" stroke-linecap="round" opacity=".7"/>');
  } else if (s.eye == 'wink') {
    o.write(_eye('dot', 39, 52) + _eye('happy', 61, 52));
  } else {
    o.write(_eye(s.eye, 39, 52) + _eye(s.eye, 61, 52));
  }
  if (s.tongue) o.write('<path d="M46 68 Q50 79 54 68Z" fill="#ff6f8e"/>');
  o.write('<ellipse cx="50" cy="62" rx="4.8" ry="3.4" fill="$_dk"/><path d="M43.5 67 Q47 70.5 50 67 Q53 70.5 56.5 67" stroke="$_dk" stroke-width="2" fill="none" stroke-linecap="round"/>');
  switch (s.acc) {
    case 'bandana':
      o.write('<path d="M27 79 Q50 91 73 79 L63 93 Q50 99 37 93Z" fill="#3a86ff"/><circle cx="44" cy="90" r="1.6" fill="#fff"/><circle cx="55" cy="91" r="1.6" fill="#fff"/><circle cx="50" cy="95" r="1.4" fill="#fff"/>');
    case 'flower':
      o.write('<g transform="translate(25 27)">');
      for (var p = 0; p < 5; p++) {
        final t = p * 1.2566;
        o.write('<circle cx="${(6 * math.cos(t)).toStringAsFixed(1)}" cy="${(6 * math.sin(t)).toStringAsFixed(1)}" r="5" fill="#ff7eb6"/>');
      }
      o.write('<circle r="3.6" fill="#ffd23f"/></g>');
    case 'hat':
      o.write('<path d="M39 29 L50 3 L61 29Z" fill="#ffd23f"/><path d="M44 17 L56 17 M41.5 23 L58.5 23" stroke="#ff4f8b" stroke-width="3"/><circle cx="50" cy="4.5" r="4.5" fill="#fff"/>');
    case 'bell':
      o.write('<path d="M28 80 Q50 93 72 80" stroke="#e5383b" stroke-width="5" fill="none" stroke-linecap="round"/><circle cx="50" cy="89" r="5.5" fill="#ffd23f" stroke="#c98f00" stroke-width="1.5"/><path d="M47 90 h6" stroke="#c98f00" stroke-width="1.5"/>');
    case 'crown':
      o.write('<path d="M36 30 L37 13 L44 21 L50 9 L56 21 L63 13 L64 30Z" fill="#ffd23f" stroke="#d99a00" stroke-width="2" stroke-linejoin="round"/><circle cx="50" cy="24" r="2.6" fill="#ff3d7f"/><circle cx="42" cy="26" r="1.8" fill="#3ab0ff"/><circle cx="58" cy="26" r="1.8" fill="#3ab0ff"/>');
    case 'bow':
      o.write('<g transform="translate(72 22) rotate(18)"><path d="M0 0 L-10 -7 L-10 7Z M0 0 L10 -7 L10 7Z" fill="#ff4f8b" stroke="#d81b60" stroke-width="1.5" stroke-linejoin="round"/><circle r="3" fill="#d81b60"/></g>');
    case 'leaf':
      o.write('<path d="M50 31 Q38 18 50 5 Q62 18 50 31Z" fill="#57cc99" stroke="#2d9c6a" stroke-width="1.5"/><path d="M50 29 V10" stroke="#2d9c6a" stroke-width="1.5"/>');
  }
  o.write('</svg>');
  return o.toString();
}

final List<String> shibaSvgs = [for (final s in shibas) _shibaSvg(s)];

const pawSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><g fill="#2a1442"><ellipse cx="50" cy="66" rx="22" ry="18"/><ellipse cx="22" cy="42" rx="9" ry="12"/><ellipse cx="40" cy="26" rx="9" ry="12"/><ellipse cx="60" cy="26" rx="9" ry="12"/><ellipse cx="78" cy="42" rx="9" ry="12"/></g></svg>';
const heartSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-8-5.2-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.8-8 11-8 11z" fill="#ff3d7f" stroke="#2a1442" stroke-width="1.6"/></svg>';
const cloudSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 60"><path d="M20 50 Q0 50 6 36 Q4 22 22 24 Q28 6 50 12 Q66 0 80 16 Q104 12 104 32 Q120 38 108 50Z" fill="#000"/></svg>';

/// Line icons (24×24, stroke currentColor in the web game; tinted here).
const icons = <String, String>{
  'undo': '<path d="M9 14 4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  'hint': '<path d="M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7V16h8v-1.3A7 7 0 0 0 12 2z"/>',
  'menu': '<path d="M4 7h16M4 12h16M4 17h16"/>',
  'close': '<path d="M6 6l12 12M18 6 6 18"/>',
  'grid': '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  'restart': '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/>',
  'help': '<circle cx="12" cy="12" r="10"/><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01"/>',
  'stats': '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  'share': '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="m8.6 13.5 6.8 4M15.4 6.5l-6.8 4"/>',
  'soundOn': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="M15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13"/>',
  'soundOff': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="m16 9 6 6M22 9l-6 6"/>',
};

class Shiba extends StatelessWidget {
  final int index;
  final double? size;
  const Shiba(this.index, {super.key, this.size});
  @override
  Widget build(BuildContext context) =>
      SvgPicture.string(shibaSvgs[index], width: size, height: size, excludeFromSemantics: true);
}

class Paw extends StatelessWidget {
  final double? size;
  final Color? color;
  const Paw({super.key, this.size, this.color});
  @override
  Widget build(BuildContext context) => SvgPicture.string(pawSvg,
      width: size,
      height: size,
      excludeFromSemantics: true,
      colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn));
}

class HeartIcon extends StatelessWidget {
  final double size;
  const HeartIcon({super.key, this.size = 22});
  @override
  Widget build(BuildContext context) => SvgPicture.string(heartSvg, width: size, height: size, excludeFromSemantics: true);
}

class LineIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double stroke;
  const LineIcon(this.name, {super.key, this.size = 22, required this.color, this.stroke = 2.4});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${icons[name]}</svg>',
        width: size,
        height: size,
        excludeFromSemantics: true,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
}
