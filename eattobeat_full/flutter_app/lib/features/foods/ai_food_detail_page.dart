import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/food_art.dart';

/// 库外（食物库未收录）食物的详情：调用后端 GLM-4V-Flash 生成简介。
class AiFoodDetailPage extends StatefulWidget {
  final String name;
  const AiFoodDetailPage({super.key, required this.name});
  @override
  State<AiFoodDetailPage> createState() => _AiFoodDetailPageState();
}

class _AiFoodDetailPageState extends State<AiFoodDetailPage> {
  AiFoodInfo? info;
  bool loading = true;
  bool failed = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; failed = false; });
    try {
      final r = await ApiClient.instance.aiFoodInfo(widget.name);
      if (mounted) setState(() { info = r; loading = false; });
    } catch (_) {
      if (mounted) setState(() { loading = false; failed = true; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          _hero(),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: _content()),
        ]),
      );

  Widget _hero() => Stack(children: [
        Container(height: 200, color: AppColors.white,
            child: Center(child: FoodArt(name: widget.name, size: 132))),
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

  Widget _content() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Flexible(child: Text(widget.name, style: AppText.display(26))),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(4)),
          child: Text('库外', style: AppText.body(11, color: AppColors.pewter)),
        ),
      ]),
      const SizedBox(height: 18),

      if (loading)
        const Padding(padding: EdgeInsets.symmetric(vertical: 50), child: Center(child: Column(children: [
          CircularProgressIndicator(),
          SizedBox(height: 14),
          Text('AI 正在生成介绍…', style: TextStyle(color: AppColors.pewter, fontSize: 13)),
        ])))
      else if (failed)
        _retry()
      else if (info != null) ...[
        if (info!.systems.isNotEmpty) ...[
          Text('可能强化的防御系统', style: AppText.body(13, color: AppColors.pewter)),
          const SizedBox(height: 12),
          Wrap(spacing: 18, runSpacing: 14, children: [
            for (final s in info!.systems) Column(mainAxisSize: MainAxisSize.min, children: [
              SystemCircle(s, true, size: 44),
              const SizedBox(height: 6),
              Text(s.short, style: AppText.body(11, color: AppColors.carbon)),
            ]),
          ]),
          const SizedBox(height: 24),
        ],
        Text('AI 介绍', style: AppText.body(13, color: AppColors.pewter)),
        const SizedBox(height: 8),
        Text(info!.intro, style: AppText.body(15, color: AppColors.graphite).copyWith(height: 1.7)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
          child: Row(children: [
            const Icon(Icons.auto_awesome, size: 16, color: AppColors.silver),
            const SizedBox(width: 8),
            Expanded(child: Text(
              info!.ai
                  ? '本页内容由 AI（GLM-4V-Flash）生成，仅供参考，不构成医疗建议。'
                  : '该食物未收录于食物库；配置 AI 接口后这里会显示智能介绍。',
              style: AppText.body(12, color: AppColors.silver).copyWith(height: 1.5))),
          ]),
        ),
      ],
    ]);
  }

  Widget _retry() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(child: Column(children: [
          Text('生成失败，请检查网络后重试', style: AppText.body(13, color: AppColors.pewter)),
          const SizedBox(height: 14),
          GestureDetector(onTap: _load, child: Text('重试',
              style: AppText.body(14, color: AppColors.accent, w: FontWeight.w500))),
        ])),
      );
}
