import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../models/models.dart';
import '../../i18n/l10n.dart';

/// 8 种人格主色（与设计稿图鉴一致）。
const Map<String, Color> kPersonaAccent = {
  'berry': Color(0xFF7C8BF5),
  'sugar': Color(0xFF2FD4C1),
  'microbiome': Color(0xFF45C98A),
  'omega': Color(0xFF4F8BF0),
  'leafy': Color(0xFFF06AAE),
  'darkhorse': Color(0xFFF0A24B),
  'steady': Color(0xFF8A97B5),
  'chill': Color(0xFFF0B267),
};

// ---- 证件卡深色调色板（对应 CSS 变量）----
const _cCard = Color(0xFF171A20);
const _cLine = Color(0xFF2A2D34);
const _cLineSoft = Color(0xFF22252C);
const _cInk = Color(0xFFF4F4F4);
const _cGraphite = Color(0xFFC7C8CC);
const _cPewter = Color(0xFF9A9CA1);
const _cSilver = Color(0xFF71747A);
const _cEn = Color(0xFF5A5D63);
const _cChipBg = Color(0xFF21242B);
const _cRail = Color(0xFF14171C);
const _cSealLine = Color(0xFF3A3E46);

const _monoFallback = ['RobotoMono', 'SFMono-Regular', 'Menlo', 'Consolas', 'monospace'];
TextStyle _mono(double size, Color color, {FontWeight w = FontWeight.w500, double? ls}) => TextStyle(
      fontFamily: 'monospace', fontFamilyFallback: _monoFallback,
      fontSize: size, color: color, fontWeight: w, letterSpacing: ls,
      fontFeatures: const [FontFeature.tabularFigures()]);
TextStyle _t(double size, Color color, {FontWeight w = FontWeight.w400, double? ls, double? h}) =>
    TextStyle(fontSize: size, color: color, fontWeight: w, letterSpacing: ls, height: h);

/// 「饮食人格证」Tesla 深色证件卡（可整卡截图分享）。
class PersonaCard extends StatelessWidget {
  final WeeklyReport w;
  final String holderName;
  final String issueDate; // "2026.07.08"
  const PersonaCard({super.key, required this.w, required this.holderName, required this.issueDate});

  Color get _accent => kPersonaAccent[w.personaKey] ?? const Color(0xFF5C82F0);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _cCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _header(),
        _body(),
        _fields(),
        _footer(),
      ]),
    );
  }

  // ===== 顶部：品牌 + 编号 + 证徽 =====
  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SvgPicture.string(_logoSvg(_accent), width: 26, height: 26),
            const SizedBox(width: 9),
            Text('食力', style: _t(17, _cInk, w: FontWeight.w500, ls: .85)),
            const SizedBox(width: 9),
            Container(width: 1, height: 18, color: _cLine),
            const SizedBox(width: 9),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('饮食人格证', 'Diet Identity'), style: _t(11, _cGraphite, w: FontWeight.w500)),
              const SizedBox(height: 2),
              Text('DIET IDENTITY', style: _t(8, _cEn, ls: 1.3)),
            ]),
          ]),
          const Spacer(),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('IDENTITY No.', style: _t(8, _cEn, ls: 1.1)),
              const SizedBox(height: 2),
              Text(w.idNo, style: _mono(10, _cPewter, w: FontWeight.w400, ls: .2)),
            ]),
            const SizedBox(width: 10),
            const SizedBox(width: 46, height: 46, child: _Seal()),
          ]),
        ]),
      );

  // ===== 中部：豆丁头像 + 持证人 + 人格名 =====
  Widget _body() => Container(
        decoration: const BoxDecoration(
          color: _cRail,
          border: Border(top: BorderSide(color: _cLineSoft)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SvgPicture.asset('assets/brand/persona_avatar.svg', width: 96, height: 100),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(holderName, style: _t(16, _cInk, w: FontWeight.w500)),
            const SizedBox(height: 7),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _cChipBg, borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: _cLine)),
                child: Text('Lv ${w.level}', style: _mono(10.5, _cGraphite)),
              ),
              const SizedBox(width: 8),
              Text('持证人 / HOLDER', style: _t(9, _cEn, ls: 1.3)),
            ]),
            const SizedBox(height: 12),
            Text.rich(TextSpan(children: [
              TextSpan(text: tr('饮食人格', 'Identity'), style: _t(10, _cSilver)),
              TextSpan(text: '  IDENTITY', style: _t(10, _cEn, ls: 1.3)),
            ])),
            const SizedBox(height: 5),
            Text(personaName(w.personaKey, w.personaName), style: _t(22, _cInk, w: FontWeight.w500, h: 1.05)),
            const SizedBox(height: 9),
            Container(width: 40, height: 2, decoration: BoxDecoration(
              color: _accent, borderRadius: BorderRadius.circular(2))),
          ])),
        ]),
      );

  // ===== 字段：两项数据 + 口头禅 + 高频食物 =====
  Widget _fields() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < w.stats.length && i < 2; i++) ...[
              if (i > 0) Container(width: 1, height: 34, margin: const EdgeInsets.symmetric(horizontal: 22), color: _cLineSoft),
              _stat(w.stats[i]),
            ],
          ]),
          const SizedBox(height: 15),
          _kLabel('口头禅', 'MOTTO'),
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 13),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: -13, top: -3, child: Text('“', style: _t(18, _cSilver, h: 1))),
              Text(w.catchphrase, style: _t(13, _cGraphite, h: 1.5)),
            ]),
          ),
          const SizedBox(height: 15),
          _kLabel('高频食物', 'TOP FOODS'),
          const SizedBox(height: 6),
          _foods(),
        ]),
      );

  Widget _stat(PersonaStat s) {
    // 值形如 "3 次" / "5/7 天" / "+15%" / "92"，拆成数字 + 单位
    final m = RegExp(r'^([+\-]?[\d./]+)\s*(.*)$').firstMatch(s.value.trim());
    final num = m?.group(1) ?? s.value;
    final unit = m?.group(2) ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.label, style: _t(10.5, _cPewter)),
      const SizedBox(height: 5),
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(num, style: _mono(23, _accent)),
        if (unit.isNotEmpty) Padding(
          padding: const EdgeInsets.only(left: 1),
          child: Text(unit, style: _t(12, _cPewter)),
        ),
      ]),
    ]);
  }

  Widget _foods() {
    if (w.topFoods.isEmpty) {
      return Text(tr('本周还没记录到高频食物', 'No frequent foods logged yet'), style: _t(13, _cGraphite));
    }
    final spans = <InlineSpan>[];
    for (var i = 0; i < w.topFoods.length; i++) {
      final f = w.topFoods[i];
      if (i > 0) spans.add(TextSpan(text: '  ·  ', style: _t(13, _cEn)));
      spans.add(TextSpan(text: f.name, style: _t(13, _cGraphite)));
      spans.add(TextSpan(text: ' ×${f.count}', style: _mono(12.5, _cInk)));
    }
    return Text.rich(TextSpan(children: spans));
  }

  Widget _kLabel(String cn, String en) => L10n.isEn
      ? Text(en, style: _t(10.5, _cSilver, ls: .5))
      : Text.rich(TextSpan(children: [
          TextSpan(text: cn, style: _t(10.5, _cSilver)),
          TextSpan(text: '  $en', style: _t(10.5, _cEn, ls: 1.3)),
        ]));

  // ===== 页脚 =====
  Widget _footer() => Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: _cLineSoft))),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(tr('食力委员会认证 · SHILI CERTIFIED', 'SHILI COMMITTEE CERTIFIED'),
              style: _mono(9, _cSilver, w: FontWeight.w400, ls: .2)),
          Text('${tr('签发', 'Issued')} $issueDate', style: _mono(9, _cPewter, w: FontWeight.w400, ls: .2)),
        ]),
      );

  // 品牌 logo（豆芽/豆形），按 accent 上色
  String _logoSvg(Color a) {
    final acc = '#${a.value.toRadixString(16).substring(2)}';
    return '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" fill="none">
<path d="M33 16c-1.5-5 1-9 6-9" stroke="#F4F4F4" stroke-width="3" stroke-linecap="round"/>
<path d="M33 17c-5-4-10-3-13 0 4 4 9 4 13 0z" fill="$acc"/>
<path d="M33 16C20 16 13 25 13 37c0 12 7 20 13 18 2-.7 3-3.4 6-3.4s4 2.7 6 3.4c6 2 13-6 13-18C51 25 46 16 33 16z" fill="#F4F4F4"/>
<circle cx="46.5" cy="27" r="6.5" fill="#171A20"/>
</svg>''';
  }
}

/// 证徽：双圈（实线 + 虚线）+ 「证」。
class _Seal extends StatelessWidget {
  const _Seal();
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _SealPainter(),
        child: const Center(child: Text('证',
            style: TextStyle(fontSize: 21, color: _cGraphite, fontWeight: FontWeight.w500))),
      );
}

class _SealPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    // 实线内圈
    canvas.drawCircle(c, r * (30 / 36), Paint()
      ..style = PaintingStyle.stroke..strokeWidth = 1.3..color = _cSealLine);
    // 虚线外圈
    final dash = Paint()
      ..style = PaintingStyle.stroke..strokeWidth = 3..color = _cSealLine.withOpacity(.65);
    const seg = 1.4, gap = 6.6;
    final rr = r * (33.5 / 36);
    final circ = 2 * 3.14159265 * rr;
    final count = (circ / (seg + gap)).floor();
    for (var i = 0; i < count; i++) {
      final a0 = (i * (seg + gap)) / rr;
      final a1 = a0 + seg / rr;
      final path = Path()..addArc(Rect.fromCircle(center: c, radius: rr), a0, a1 - a0);
      canvas.drawPath(path, dash);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
