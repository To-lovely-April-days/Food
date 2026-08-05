import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../scan/scan_page.dart';
import '../circle/manual_dish_page.dart';

/// 快速记录（标签栏中央 ＋）：选餐段 → 搜索 → 点 ＋ 入库，带反馈。
class QuickAddSheet extends StatefulWidget {
  const QuickAddSheet({super.key});
  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  static const _meals = ['早餐', '午餐', '晚餐', '加餐'];
  late String _meal = _defaultMeal();
  List<FoodListItem> results = [];
  final Set<String> _logged = {};
  bool _loading = true;

  @override
  void initState() { super.initState(); search(''); }

  String _defaultMeal() {
    final h = DateTime.now().hour;
    if (h < 10) return '早餐';
    if (h < 14) return '午餐';
    if (h < 17) return '加餐';
    if (h < 21) return '晚餐';
    return '加餐';
  }

  Future<void> search(String q) async {
    try {
      final p = await ApiClient.instance.foods(q: q, pageSize: 40);
      if (mounted) setState(() { results = p.items; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> log(FoodListItem f) async {
    try {
      await ApiClient.instance.addLog(
          foodId: f.id, date: todayStr(), time: nowHM(), meal: _meal);
      if (mounted) {
        setState(() => _logged.add(f.id));
        showAppToast(context, '已记录「${f.nameCn}」到$_meal');
      }
    } catch (_) {
      if (mounted) showAppToast(context, '记录失败，检查网络/后端');
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 22),
              Row(children: [
                Text('记录食物', style: AppText.display(22)),
                const Spacer(),
                // 手动录入食材 → 生成菜卡分享到饭圈
                GestureDetector(
                    onTap: () async {
                      await Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const ManualDishPage()));
                      if (mounted) Navigator.pop(context);
                    },
                    child: const Icon(Icons.edit_outlined, size: 20, color: AppColors.accent)),
                const SizedBox(width: 18),
                // 拍照识别
                GestureDetector(
                    onTap: () async {
                      await Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const ScanPage()));
                      if (mounted) Navigator.pop(context); // 扫描里记录后回到今日
                    },
                    child: const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.accent)),
                const SizedBox(width: 18),
                GestureDetector(onTap: () => Navigator.pop(context),
                    child: const Icon(Icons.close, size: 18, color: AppColors.carbon)),
              ]),
              const SizedBox(height: 14),
              // 餐段选择
              Row(children: [
                for (final m in _meals) ...[
                  _mealChip(m),
                  if (m != _meals.last) const SizedBox(width: 8),
                ],
              ]),
              const SizedBox(height: 14),
              // 搜索
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                child: Row(children: [
                  const Icon(Icons.search, size: 18, color: AppColors.silver),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(
                    autofocus: false,
                    decoration: const InputDecoration(border: InputBorder.none, hintText: '搜索食物或别名', isDense: true),
                    style: AppText.body(15, color: AppColors.carbon),
                    onChanged: search,
                  )),
                ]),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 400,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : results.isEmpty
                        ? Center(child: Text('没有匹配的食物', style: AppText.body(14, color: AppColors.silver)))
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (_, __) => const HairLine(),
                            itemBuilder: (_, i) => _foodRow(results[i]),
                          ),
              ),
            ]),
          ),
        ),
      );

  Widget _mealChip(String m) {
    final on = _meal == m;
    return Expanded(child: GestureDetector(
      onTap: () => setState(() => _meal = m),
      child: Container(
        height: 38, alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? AppColors.accent : AppColors.ash,
          borderRadius: BorderRadius.circular(AppRadius.r),
        ),
        child: Text(m, style: AppText.body(13.5,
            color: on ? Colors.white : AppColors.carbon, w: on ? FontWeight.w600 : FontWeight.w400)),
      ),
    ));
  }

  Widget _foodRow(FoodListItem f) {
    final done = _logged.contains(f.id);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Row(children: [
      FoodThumb(size: 44, name: f.nameCn),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(f.nameCn, style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(f.systemSet.map((s) => s.short).join(' · '),
            style: AppText.body(12, color: AppColors.pewter)),
      ])),
      GestureDetector(
        onTap: done ? null : () => log(f),
        child: Icon(done ? Icons.check_circle : Icons.add_circle_outline,
            size: 26, color: AppColors.accent),
      ),
    ]));
  }
}
