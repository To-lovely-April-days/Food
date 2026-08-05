import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';

/// 了解方法 · 5×5×5 框架说明
class MethodPage extends StatelessWidget {
  final VoidCallback onStart;
  const MethodPage({super.key, required this.onStart});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(children: [
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 110),
              children: [
                const BackChevron(),
                const SizedBox(height: 16),
                Text('什么是 5×5×5', style: AppText.display(28)),
                const SizedBox(height: 8),
                Text('人体有五大健康防御系统，特定食物能强化它们。坚持每天覆盖，就是最好的日常防御。',
                    style: AppText.body(14, color: AppColors.pewter).copyWith(height: 1.45)),
                const SizedBox(height: 24),
                _five('5', '大防御系统', '血管生成 · 细胞再生 · 肠道菌群 · DNA 保护 · 免疫'),
                const HairLine(),
                _five('5', '种食物', '每天从循证清单里，选至少 5 种你爱吃的'),
                const HairLine(),
                _five('5', '次摄入', '分散在三餐与加餐，让防御持续在线'),
                const SizedBox(height: 28),
                Container(margin: const EdgeInsets.only(bottom: 18), height: 1, color: AppColors.cloud),
                Text('App 如何帮你坚持', style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
                const SizedBox(height: 18),
                _step('1', '记录吃了什么', '搜索或扫描，5 秒一笔'),
                const SizedBox(height: 18),
                _step('2', '实时点亮系统', '看到今天覆盖了几个防御系统'),
                const SizedBox(height: 18),
                _step('3', '连续打卡养成', '用 streak 与提醒帮你长期坚持'),
                const SizedBox(height: 26),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                  child: Text(
                      '本工具用于健康饮食记录与营养均衡，采用"支持 / 强化身体防御系统"的表述，不宣称治疗、治愈或预防疾病。流行病学证据存在局限，具体健康问题请咨询医生。',
                      style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.7)),
                ),
              ],
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: Container(
            color: Colors.white,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const HairLine(),
              Padding(padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
                  child: PrimaryButton('开始评估', onTap: onStart)),
            ]),
          )),
        ]),
      );

  Widget _five(String num, String name, String desc) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 46, child: Text(num,
              textAlign: TextAlign.center, style: AppText.numeral(42, color: AppColors.accent))),
          const SizedBox(width: 18),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(desc, style: AppText.body(12.5, color: AppColors.pewter).copyWith(height: 1.45)),
          ])),
        ]),
      );

  Widget _step(String n, String title, String desc) => Row(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 24, height: 24, margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Text(n, style: AppText.body(13, color: AppColors.carbon, w: FontWeight.w500)))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(desc, style: AppText.body(12.5, color: AppColors.pewter).copyWith(height: 1.45)),
          ])),
        ],
      );
}
