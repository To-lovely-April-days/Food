import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';

class RiskResultPage extends StatelessWidget {
  final RiskResult result;
  final VoidCallback onDone;
  const RiskResultPage({super.key, required this.result, required this.onDone});

  // 三档区间（附录B 固定）
  static const _green = Color(0xFF3BA776);
  static const _yellow = Color(0xFFE0A82E);
  static const _red = Color(0xFFD14B3D);

  @override
  Widget build(BuildContext context) {
    final zoneColor = hexColor(result.zoneColor);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(children: [
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 110),
            children: [
              Text('健康风险评分', style: AppText.display(28)),
              const SizedBox(height: 8),
              Text('综合 18 项个人与家族风险因素的总体评分',
                  style: AppText.body(14, color: AppColors.pewter)),

              // 分数
              const SizedBox(height: 30),
              Center(child: Column(children: [
                RichText(text: TextSpan(children: [
                  TextSpan(text: '${result.totalScore}', style: AppText.numeral(64)),
                  TextSpan(text: ' / ${result.maxScore}', style: AppText.numeral(26, color: AppColors.silver)),
                ])),
                const SizedBox(height: 14),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10,
                      decoration: BoxDecoration(color: zoneColor, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(result.zoneLabel,
                      style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
                ]),
              ])),

              // 红黄绿条 + 标记
              const SizedBox(height: 24),
              LayoutBuilder(builder: (_, c) {
                final w = c.maxWidth;
                return SizedBox(height: 22, child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(top: 6, left: 0, right: 0, child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: Row(children: const [
                      Expanded(flex: 328, child: ColoredBox(color: _green, child: SizedBox(height: 10))),
                      Expanded(flex: 310, child: ColoredBox(color: _yellow, child: SizedBox(height: 10))),
                      Expanded(flex: 362, child: ColoredBox(color: _red, child: SizedBox(height: 10))),
                    ]),
                  )),
                  Positioned(left: (w * result.position).clamp(0.0, w - 2), top: 0,
                      child: Column(children: [
                        Container(width: 10, height: 10,
                            decoration: const BoxDecoration(color: AppColors.carbon, shape: BoxShape.circle)),
                        Container(width: 2, height: 14, color: AppColors.carbon),
                      ])),
                ]));
              }),
              const SizedBox(height: 14),
              Row(children: const [
                Expanded(flex: 328, child: Text('绿 0–9', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppColors.pewter))),
                Expanded(flex: 310, child: Text('黄 10–18', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: Color(0xFFB98410), fontWeight: FontWeight.w500))),
                Expanded(flex: 362, child: Text('红 19–29', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppColors.pewter))),
              ]),

              // 说明
              const SizedBox(height: 28),
              const HairLine(),
              const SizedBox(height: 24),
              Text(result.summary,
                  style: AppText.body(14, color: AppColors.graphite).copyWith(height: 1.65)),

              // 改善方向
              const SizedBox(height: 24),
              Text('可以主动改善的方向',
                  style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
              const SizedBox(height: 6),
              for (final a in result.actions) Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 6, height: 6, margin: const EdgeInsets.only(top: 7, right: 10),
                      decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
                  Expanded(child: Text(a,
                      style: const TextStyle(fontSize: 13.5, color: AppColors.graphite, height: 1.4))),
                ]),
              ),

              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                child: Text(
                    '本评分综合个人与家族风险因素，用于健康激励，不预测任何特定疾病，也不构成医疗诊断。具体健康问题请咨询医生。',
                    style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.65)),
              ),
            ],
          ),
        ),
        Align(alignment: Alignment.bottomCenter, child: Container(
          color: Colors.white,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const HairLine(),
            Padding(padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
                child: PrimaryButton('开始我的 5×5×5', onTap: onDone)),
          ]),
        )),
      ]),
    );
  }
}
