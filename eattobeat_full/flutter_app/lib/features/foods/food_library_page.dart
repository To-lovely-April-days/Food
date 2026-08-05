import 'dart:async';
import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import 'food_detail_page.dart';
import 'recipe_page.dart';
import '../../i18n/l10n.dart';

class FoodLibraryPage extends StatefulWidget {
  final ValueNotifier<int>? jumpToRecipes;
  const FoodLibraryPage({super.key, this.jumpToRecipes});
  @override
  State<FoodLibraryPage> createState() => _FoodLibraryPageState();
}

class _FoodLibraryPageState extends State<FoodLibraryPage> {
  final List<DefenseSystem?> filters = [null, DefenseSystem.angiogenesis, DefenseSystem.microbiome, DefenseSystem.immunity, DefenseSystem.dna, DefenseSystem.regeneration];
  DefenseSystem? sys;
  int _seg = 0; // 0=食物，1=食谱
  bool grandSlam = false; // 大满贯：覆盖全部 5 个防御系统的食物
  String query = '';
  int total = 0;
  List<FoodListItem> items = [];
  Timer? _debounce;

  // 大满贯 = 同时作用于全部 5 个防御系统
  bool _isGrandSlam(FoodListItem f) => f.systemSet.length >= DefenseSystem.values.length;

  @override
  void initState() {
    super.initState();
    load();
    widget.jumpToRecipes?.addListener(_jumpToRecipes);
  }

  void _jumpToRecipes() { if (mounted) setState(() => _seg = 1); }

  @override
  void dispose() {
    widget.jumpToRecipes?.removeListener(_jumpToRecipes);
    _debounce?.cancel();
    super.dispose();
  }

  // 边输入边搜（防抖 300ms），不必再按回车
  void _onQueryChanged(String v) {
    query = v;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), load);
  }

  Future<void> load() async {
    try {
      final p = await ApiClient.instance.foods(system: grandSlam ? null : sys, q: query, pageSize: 300);
      var list = p.items;
      var count = p.total;
      if (grandSlam) { list = list.where(_isGrandSlam).toList(); count = list.length; }
      if (mounted) setState(() { items = list; total = count; });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 固定表头：标题 + 分段（食物/食谱）+ 搜索框 + 防御系统筛选
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_seg == 0 ? tr('食物库', 'Food Library') : tr('食谱', 'Recipes'), style: AppText.display(28)),
              const SizedBox(height: 8),
              Text(_seg == 0
                      ? (L10n.isEn
                          ? '$total ${grandSlam ? "grand-slam" : "evidence-based"} foods'
                          : '$total 种${grandSlam ? "大满贯" : "循证"}食物')
                      : tr('源自原书第 16 章 · 记录可计入今日', 'From the book · logs count toward today'),
                  style: AppText.body(14, color: AppColors.pewter)),
              const SizedBox(height: 16),
              _segControl(),
              const SizedBox(height: 16),
              if (_seg == 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                  child: Row(children: [
                    const Icon(Icons.search, size: 18, color: AppColors.silver),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(
                      decoration: InputDecoration(border: InputBorder.none, hintText: tr('搜索食物或别名', 'Search food or alias'), isDense: true),
                      style: AppText.body(14, color: AppColors.carbon),
                      textInputAction: TextInputAction.search,
                      onChanged: _onQueryChanged,
                      onSubmitted: (_) => load(),
                    )),
                  ]),
                ),
                const SizedBox(height: 18),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _filterTab(filters.first),   // 全部
                    _grandSlamTab(),             // 大满贯
                    for (final f in filters.skip(1)) _filterTab(f),
                  ]),
                ),
                const SizedBox(height: 6),
              ],
            ]),
          ),
          Expanded(
            child: _seg == 1
                ? const RecipeListView()
                : items.isEmpty
                    ? Center(child: Text(tr('没有匹配的食物', 'No matching foods'), style: AppText.body(14, color: AppColors.silver)))
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
                        children: [for (final f in items) _row(f)],
                      ),
          ),
        ]),
      );

  Widget _segControl() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
        child: Row(children: [_segItem(tr('食物', 'Foods'), 0), _segItem(tr('食谱', 'Recipes'), 1)]),
      );

  Widget _segItem(String label, int i) {
    final on = _seg == i;
    return Expanded(child: GestureDetector(
      onTap: () => setState(() => _seg = i),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? AppColors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(label, style: AppText.body(14, color: on ? AppColors.carbon : AppColors.pewter, w: on ? FontWeight.w500 : FontWeight.w400)),
      ),
    ));
  }

  Widget _filterTab(DefenseSystem? f) {
    final on = !grandSlam && sys == f;
    return GestureDetector(
      onTap: () { setState(() { sys = f; grandSlam = false; }); load(); },
      child: Padding(
        padding: const EdgeInsets.only(right: 22),
        child: Column(children: [
          Text(f?.nameL ?? tr('全部', 'All'),
              style: AppText.body(14, color: on ? AppColors.accent : AppColors.pewter, w: on ? FontWeight.w500 : FontWeight.w400)),
          const SizedBox(height: 6),
          Container(height: 2, width: 28, color: on ? AppColors.accent : Colors.transparent),
        ]),
      ),
    );
  }

  Widget _grandSlamTab() {
    final on = grandSlam;
    return GestureDetector(
      onTap: () { setState(() { grandSlam = true; sys = null; }); load(); },
      child: Padding(
        padding: const EdgeInsets.only(right: 22),
        child: Column(children: [
          Text(tr('大满贯', 'Grand Slam'),
              style: AppText.body(14, color: on ? AppColors.accent : AppColors.pewter, w: on ? FontWeight.w500 : FontWeight.w400)),
          const SizedBox(height: 6),
          Container(height: 2, width: 28, color: on ? AppColors.accent : Colors.transparent),
        ]),
      ),
    );
  }

  Widget _row(FoodListItem f) => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FoodDetailPage(foodId: f.id))),
        behavior: HitTestBehavior.opaque,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(children: [
              FoodThumb(size: 44, name: f.nameCn),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(f.nameL, style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500))),
                  if (_isGrandSlam(f)) Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(4)),
                      child: Text(tr('大满贯', 'Grand Slam'), style: AppText.body(10.5, color: Colors.white, w: FontWeight.w500)),
                    ),
                  ),
                ]),
                const SizedBox(height: 2),
                Text([L10n.isEn ? f.nameCn : f.nameEn, f.category].where((e) => e != null && e.toString().isNotEmpty).join(' · '),
                    style: AppText.body(12, color: AppColors.pewter)),
              ])),
              SysDots(f.systemSet),
              const SizedBox(width: 10),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.silver),
            ]),
          ),
          const HairLine(),
        ]),
      );
}
