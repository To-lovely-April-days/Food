import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/food_art.dart';
import '../onboarding/risk_assessment_page.dart';

/// 编辑防御画像：最近一次风险评估 + 五大防御系统说明，可重新评估。
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  RiskHistoryItem? _latest;
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final h = await ApiClient.instance.riskHistory();
      if (mounted) setState(() { _latest = h.isNotEmpty ? h.first : null; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _assess() async {
    await Navigator.push(context, MaterialPageRoute(
        builder: (_) => RiskAssessmentPage(onDone: () => Navigator.pop(context))));
    if (mounted) { setState(() => _loading = true); _load(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 6),
              const BackChevron(),
              const SizedBox(height: 12),
              Text('防御画像', style: AppText.display(28)),
              const SizedBox(height: 8),
              Text('基于健康风险评估，关注你的五大防御系统',
                  style: AppText.body(14, color: AppColors.pewter)),
              const SizedBox(height: 24),
              Expanded(child: ListView(children: [
                if (_loading)
                  const Padding(padding: EdgeInsets.only(top: 40),
                      child: Center(child: CircularProgressIndicator()))
                else ...[
                  _latestCard(),
                  const SizedBox(height: 26),
                  Text('五大防御系统', style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
                  const SizedBox(height: 8),
                  for (int i = 0; i < DefenseSystem.values.length; i++) ...[
                    if (i > 0) const HairLine(),
                    _sysRow(DefenseSystem.values[i]),
                  ],
                ],
              ])),
              Padding(padding: const EdgeInsets.symmetric(vertical: 14),
                  child: PrimaryButton(_latest == null ? '开始评估' : '重新评估', onTap: _assess)),
            ]),
          ),
        ),
      );

  Widget _latestCard() {
    final l = _latest;
    if (l == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
        child: Text('还没有评估记录，点下方按钮完成一次健康风险评估。',
            style: AppText.body(13.5, color: AppColors.pewter).copyWith(height: 1.5)),
      );
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('最近评估', style: AppText.body(13, color: AppColors.pewter)),
          const Spacer(),
          Text(_date(l.createdAt), style: AppText.body(12, color: AppColors.silver)),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('${l.totalScore}', style: AppText.numeral(40)),
          Text(' / ${l.maxScore}', style: AppText.numeral(18, color: AppColors.silver)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: hexColor(l.zoneColor).withOpacity(0.15),
                borderRadius: BorderRadius.circular(AppRadius.r)),
            child: Text(l.zoneLabel, style: AppText.body(13, color: hexColor(l.zoneColor), w: FontWeight.w500)),
          ),
        ]),
      ]),
    );
  }

  Widget _sysRow(DefenseSystem s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(children: [
          SizedBox(width: 42, height: 42, child: Center(child: SystemArt(s, size: 34))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.nameCn, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(s.desc, style: AppText.body(12.5, color: AppColors.pewter)),
          ])),
        ]),
      );

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
