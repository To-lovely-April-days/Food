import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/food_art.dart';
import '../../widgets/feedback.dart';

/// 食谱列表（嵌在「食物」Tab 的食谱分段里）。源自原书第16章。
class RecipeListView extends StatefulWidget {
  const RecipeListView({super.key});
  @override
  State<RecipeListView> createState() => _RecipeListViewState();
}

class _RecipeListViewState extends State<RecipeListView> {
  final List<DefenseSystem?> filters = [null, DefenseSystem.angiogenesis, DefenseSystem.regeneration, DefenseSystem.microbiome, DefenseSystem.dna, DefenseSystem.immunity];
  DefenseSystem? sys;
  List<RecipeListItem> items = [];
  bool _loaded = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final list = await ApiClient.instance.recipes(system: sys);
      if (mounted) setState(() { items = list; _loaded = true; });
    } catch (_) { if (mounted) setState(() => _loaded = true); }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // 固定筛选条
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(children: [for (final f in filters) _chip(f)]),
        ),
        const SizedBox(height: 10),
        // 仅卡片列表滚动
        Expanded(child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
                ? Center(child: Text('暂无相关食谱', style: AppText.body(14, color: AppColors.silver)))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
                    children: [for (final r in items) _row(r)],
                  )),
      ]);

  Widget _chip(DefenseSystem? f) {
    final on = sys == f;
    return GestureDetector(
      onTap: () { setState(() => sys = f); load(); },
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
        child: Text(f?.short ?? '全部',
            style: AppText.body(13, color: on ? AppColors.accent : AppColors.graphite,
                w: on ? FontWeight.w500 : FontWeight.w400)),
      ),
    );
  }

  // 食谱卡片：名称 + 时间 + 简介 + 系统彩点标签
  Widget _row(RecipeListItem r) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => RecipeDetailPage(recipeId: r.id)));
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            border: Border.all(color: AppColors.cloud),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(r.name, style: AppText.body(16.5, color: AppColors.carbon, w: FontWeight.w500))),
              const SizedBox(width: 12),
              Text(r.time, style: AppText.body(12, color: AppColors.silver)),
            ]),
            if (r.intro.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(r.intro, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppText.body(12.5, color: AppColors.pewter).copyWith(height: 1.5)),
            ],
            const SizedBox(height: 13),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final s in r.systems) _tag(s)]),
          ]),
        ),
      );

  Widget _tag(DefenseSystem s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(5)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(s.short, style: AppText.body(10.5, color: AppColors.graphite)),
        ]),
      );
}

/// 食谱详情：强化系统 · 食材 · 做法 · 记录这道菜。
class RecipeDetailPage extends StatefulWidget {
  final String recipeId;
  const RecipeDetailPage({super.key, required this.recipeId});
  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  Recipe? r;
  bool _logged = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try { final x = await ApiClient.instance.recipe(widget.recipeId); if (mounted) setState(() => r = x); }
    catch (_) {}
  }

  Future<void> _log() async {
    try {
      await ApiClient.instance.logRecipe(widget.recipeId, date: todayStr(), time: nowHM());
      if (mounted) { setState(() => _logged = true); showAppToast(context, '已记录「${r?.name ?? '这道菜'}」，计入今日'); }
    } catch (_) {
      if (mounted) showAppToast(context, '记录失败，检查网络/登录');
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = r;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: f == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(children: [
                ListView(padding: const EdgeInsets.fromLTRB(24, 6, 24, 110), children: [
                  const BackChevron(),
                  const SizedBox(height: 10),
                  Text(f.name, style: AppText.display(26)),
                  const SizedBox(height: 11),
                  Text([f.servings, '制作 ${f.time}', f.cook].where((e) => e.isNotEmpty).join(' · '),
                      style: AppText.body(13, color: AppColors.pewter)),
                  if (f.intro.isNotEmpty) ...[
                    const SizedBox(height: 13),
                    Text(f.intro, style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.6)),
                  ],
                  const SizedBox(height: 26),
                  Text('强化这些防御系统', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
                  const SizedBox(height: 13),
                  Row(children: [
                    for (final s in f.systems) Expanded(child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: _sysBlock(s))),
                  ]),
                  const SizedBox(height: 28),
                  Text('食材 · ${f.servings}', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
                  for (final ing in f.ingredients) Container(
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.cloud))),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(children: [
                      Expanded(child: Text(ing.name, style: AppText.body(15, color: AppColors.carbon))),
                      Text(ing.amount, style: AppText.body(15, color: AppColors.pewter)),
                    ]),
                  ),
                  const SizedBox(height: 28),
                  Text('做法', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
                  const SizedBox(height: 4),
                  for (int i = 0; i < f.steps.length; i++) Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 22, height: 22, alignment: Alignment.center,
                        decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                        child: Text('${i + 1}', style: AppText.body(12, color: Colors.white, w: FontWeight.w500))),
                      const SizedBox(width: 12),
                      Expanded(child: Text(f.steps[i],
                          style: AppText.body(14, color: AppColors.graphite).copyWith(height: 1.55))),
                    ]),
                  ),
                  if (f.why.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(10)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('为什么推荐', style: AppText.body(13, color: AppColors.carbon, w: FontWeight.w500)),
                        const SizedBox(height: 6),
                        Text(f.why, style: AppText.body(13, color: AppColors.pewter).copyWith(height: 1.65)),
                      ]),
                    ),
                  ],
                ]),
                Align(alignment: Alignment.bottomCenter, child: Container(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  color: AppColors.white,
                  child: PrimaryButton(_logged ? '已记录 · 已计入今日' : '记录这道菜 · 计入今日',
                      onTap: _logged ? null : _log),
                )),
              ]),
      ),
    );
  }

  Widget _sysBlock(DefenseSystem s) => Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(10)),
        child: Column(children: [
          SystemArt(s, size: 30),
          const SizedBox(height: 8),
          Text(s.nameCn, textAlign: TextAlign.center, style: AppText.body(12, color: AppColors.graphite)),
        ]),
      );
}
