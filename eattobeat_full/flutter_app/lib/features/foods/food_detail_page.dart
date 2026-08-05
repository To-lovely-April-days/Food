import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/food_art.dart';
import '../../i18n/l10n.dart';

class FoodDetailPage extends StatefulWidget {
  final String foodId;
  const FoodDetailPage({super.key, required this.foodId});
  @override
  State<FoodDetailPage> createState() => _FoodDetailPageState();
}

class _FoodDetailPageState extends State<FoodDetailPage> {
  Food? food;
  bool logged = false;

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final f = await ApiClient.instance.food(widget.foodId); if (mounted) setState(() => food = f); } catch (_) {}
  }
  Future<void> _log() async {
    await ApiClient.instance.addLog(foodId: widget.foodId, date: todayStr(), time: nowHM());
    if (mounted) setState(() => logged = true);
  }

  @override
  Widget build(BuildContext context) {
    final f = food;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(children: [
        ListView(padding: const EdgeInsets.only(bottom: 96), children: [
          _hero(),
          if (f != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: _content(f)),
        ]),
        Align(alignment: Alignment.bottomCenter, child: _bottomBar()),
      ]),
    );
  }

  Widget _hero() => Stack(children: [
        Container(height: 200, color: AppColors.white,
            child: Center(child: FoodArt(name: food?.nameCn ?? '', size: 132))),
        SafeArea(child: Padding(
          padding: const EdgeInsets.only(left: 24, top: 12),
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(width: 34, height: 34,
                decoration: const BoxDecoration(color: AppColors.ash, shape: BoxShape.circle),
                child: const Icon(Icons.chevron_left, size: 20, color: AppColors.carbon)),
          ),
        )),
      ]);

  Widget _content(Food f) {
    final ev = f.evidence.isNotEmpty ? f.evidence.first : null;
    final dose = f.dosages.isNotEmpty ? f.dosages.first : null;
    final sub = [L10n.isEn ? f.nameCn : f.nameEn, f.category].where((e) => e != null && e!.isNotEmpty).join(' · ');
    // 按系统去重：每个防御系统最多一个标签（最多 5 个）
    final sysOrder = <DefenseSystem>[];
    final sysGroups = <DefenseSystem, List<SystemTag>>{};
    for (final t in f.systems) {
      sysGroups.putIfAbsent(t.system, () { sysOrder.add(t.system); return <SystemTag>[]; }).add(t);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 22),
      Text(f.nameL, style: AppText.display(28)),
      if (sub.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(sub, style: AppText.body(14, color: AppColors.pewter)),
      ],
      if (f.aliases.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('${tr('别名', 'Aliases')}：${f.aliases.join(' / ')}', style: AppText.body(13, color: AppColors.silver)),
      ],
      if (sysOrder.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in sysOrder) FTag(_sysLabel(s, sysGroups[s]!), blue: true, icon: s.icon),
          ])),
      const SizedBox(height: 26),
      Text(tr('为什么吃', 'Why eat it'), style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
      const SizedBox(height: 8),
      Text(f.why, style: AppText.body(14, color: AppColors.graphite).copyWith(height: 1.6)),
      if (ev != null) ...[
        const SizedBox(height: 24), const HairLine(), const SizedBox(height: 24),
        Text(tr('研究证据', 'Evidence'), style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
        const SizedBox(height: 10),
        RichText(text: TextSpan(style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500), children: [
          TextSpan(text: ev.study),
          if (ev.refNote != null) TextSpan(text: ' ${ev.refNote}',
              style: const TextStyle(fontSize: 10, color: AppColors.accent)),
        ])),
        if ([ev.institution, ev.sample].where((e) => e != null).isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 3),
              child: Text([ev.institution, ev.sample].where((e) => e != null).join(' · '),
                  style: AppText.body(13, color: AppColors.pewter))),
        const SizedBox(height: 14),
        Text(ev.finding, style: AppText.body(15, color: AppColors.accent, w: FontWeight.w500)),
      ],
      if (dose != null) ...[
        const SizedBox(height: 24), const HairLine(), const SizedBox(height: 24),
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('推荐剂量', 'Suggested dose'), style: AppText.body(13, color: AppColors.pewter)),
            const SizedBox(height: 2),
            Text(dose.dose, style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w500)),
          ])),
          if (dose.disease != null) FTag(dose.disease!),
        ]),
      ],
      const SizedBox(height: 18),
      Text(tr('流行病学证据存在局限，不能替代医疗诊断与用药建议。',
          'Epidemiological evidence has limits and cannot replace medical diagnosis or advice.'),
          style: AppText.body(12, color: AppColors.silver).copyWith(height: 1.5)),
    ]);
  }

  Widget _bottomBar() => Container(
        color: Colors.white,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const HairLine(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
            child: PrimaryButton(logged ? tr('已记录', 'Logged') : tr('记录这一份', 'Log this'), onTap: logged ? null : _log),
          ),
        ]),
      );

  // 标签文案：作用方向（抗/促）前置到系统名（如「抗血管生成」）。同一系统若同时有
  // 抗与促（方向冲突），则不显示方向，只显示系统名。强度作为后缀（· 强/中/弱）。
  String _sysLabel(DefenseSystem s, List<SystemTag> group) {
    final effs = group.map((e) => e.effect).whereType<String>().toSet();
    final en = L10n.isEn;
    final prefix = effs.length == 1
        ? (effs.first == 'anti' ? (en ? 'Anti-' : '抗') : (en ? 'Pro-' : '促'))
        : '';
    var label = en ? '$prefix${s.nameL}' : '$prefix${s.nameCn}';
    String? strength;
    for (final e in group) { if (e.strength != null) { strength = e.strength; break; } }
    if (strength != null) {
      label += en
          ? ' · ${strength == "strong" ? "Strong" : strength == "moderate" ? "Moderate" : "Weak"}'
          : ' · ${strength == "strong" ? "强" : strength == "moderate" ? "中" : "弱"}';
    }
    return label;
  }
}
