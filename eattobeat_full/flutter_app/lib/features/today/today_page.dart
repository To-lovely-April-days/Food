import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../foods/food_detail_page.dart';
import '../foods/ai_food_detail_page.dart';
import '../foods/recipe_page.dart';
import '../history/history_calendar_page.dart';
import '../circle/post_detail_page.dart';
import '../health/health_auth_page.dart';
import '../../services/nudge_controller.dart';
import '../../services/body_status_controller.dart';
import '../../i18n/l10n.dart';

class TodayPage extends StatefulWidget {
  final VoidCallback? onOpenRecipes;
  final VoidCallback? onQuickAdd;
  const TodayPage({super.key, this.onOpenRecipes, this.onQuickAdd});
  @override
  State<TodayPage> createState() => TodayPageState();
}

class TodayPageState extends State<TodayPage> {
  DaySummary? day;
  int streak = 0;
  Map<String, String> sugNames = {};

  /// 供外部（如记录后）刷新今日数据。
  void reload() => load();

  @override
  void initState() {
    super.initState();
    load();
    // 身体状态：先显示后端已算好的，再后台读手表同步一次
    BodyStatusController.instance.loadCached();
    BodyStatusController.instance.sync();
  }

  Future<void> load() async {
    try {
      final d = await ApiClient.instance.day(todayStr());
      final w = await ApiClient.instance.weekInsights(todayStr());
      final names = <String, String>{};
      for (final id in d.suggestions.foodIds.take(3)) {
        try { names[id] = (await ApiClient.instance.food(id)).nameCn; } catch (_) {}
      }
      if (mounted) setState(() { day = d; streak = w.streak; sugNames = names; });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final rings = day?.rings ?? DefenseSystem.values.map((s) => RingState(s, false)).toList();
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // AI 顾问 nudge 提示条（每天最多一条）
        ValueListenableBuilder<AppNudge?>(
          valueListenable: NudgeController.instance.current,
          builder: (_, n, __) => n == null ? const SizedBox.shrink() : _nudgeBanner(n),
        ),
        // 固定顶部：日期 + 大数字 + 系统圆 + 补强建议
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text(_dateLabel(), style: AppText.body(13, color: AppColors.pewter)),
              const Spacer(),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(
                      builder: (_) => HistoryCalendarPage(initialStreak: streak)));
                  load();
                },
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr('连续 $streak 天','$streak-day streak'), style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500)),
                  const Icon(Icons.chevron_right, size: 15, color: AppColors.accent),
                ]),
              ),
            ]),
            const SizedBox(height: 28),
            Center(child: Column(children: [
              Text(tr('今日 5×5×5 覆盖','Today · 5×5×5 Coverage'), style: AppText.body(13, color: AppColors.pewter)),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic, children: [
                Text('${day?.coverageCount ?? 0}', style: AppText.numeral(72)),
                Text('/5', style: AppText.numeral(30, color: AppColors.silver)),
              ]),
              const SizedBox(height: 8),
              Text(tr('个防御系统已覆盖','defense systems covered'), style: AppText.body(14, color: AppColors.graphite)),
            ])),
            const SizedBox(height: 26),
            Row(children: [
              for (final r in rings)
                Expanded(child: Column(children: [
                  SystemCircle(r.system, r.filled),
                  const SizedBox(height: 7),
                  Text(r.system.short, style: AppText.body(11, color: r.filled ? AppColors.carbon : AppColors.silver)),
                ])),
            ]),
            const SizedBox(height: 24),
            const HairLine(),
            if (day?.suggestions.system != null)
              _suggestions(day!.suggestions)
            else if ((day?.coverageCount ?? 0) >= 5)
              _allCoveredCard(),
          ]),
        ),
        // 仅「今日已记录」滚动
        Expanded(child: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 120),
            children: [_bodyStatusCard(), _logged(day?.logs ?? [])],
          ),
        )),
      ]),
    );
  }

  // ===== 身体状态卡（可穿戴 · 恢复力）=====
  Widget _bodyStatusCard() => ValueListenableBuilder<BodyStatus?>(
        valueListenable: BodyStatusController.instance.status,
        builder: (_, s, __) => ValueListenableBuilder<bool>(
          valueListenable: BodyStatusController.instance.connected,
          builder: (_, conn, __) => Container(
            margin: const EdgeInsets.only(bottom: 22),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
                border: Border.all(color: AppColors.cloud), borderRadius: BorderRadius.circular(14)),
            child: s?.hasData == true
                ? _bsData(s!)
                : conn
                    ? _bsWaiting()
                    : _bsEmpty(),
          ),
        ),
      );

  // 已授权但手表还没有数据（新装 / 没戴表睡觉 / 小米运动健康还没同步）：
  // 不退回「连接手表」，而是明确告诉用户「已连接，在等数据」，并给一个手动重新同步。
  Widget _bsWaiting() => Row(children: [
        Container(width: 38, height: 38,
            decoration: BoxDecoration(color: AppColors.accent.withOpacity(.10), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.watch_outlined, size: 20, color: AppColors.accent)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 6, height: 6,
                decoration: const BoxDecoration(color: Color(0xFF00B386), shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(tr('已连接 · 等待手表数据', 'Connected · waiting for data'),
                style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
          ]),
          const SizedBox(height: 3),
          Text(tr('戴表睡一晚，或在小米运动健康里手动同步一次', 'Wear it overnight, or sync once in Mi Fitness'),
              style: AppText.body(11.5, color: AppColors.pewter).copyWith(height: 1.4)),
        ])),
        const SizedBox(width: 8),
        ValueListenableBuilder<bool>(
          valueListenable: BodyStatusController.instance.syncing,
          builder: (_, b, __) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: b ? null : () => BodyStatusController.instance.sync(force: true),
            child: b
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(9)),
                    child: const Icon(Icons.refresh, size: 18, color: AppColors.graphite)),
          ),
        ),
      ]);

  Widget _bsData(BodyStatus s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(tr('身体状态', 'Body state'), style: AppText.body(13.5, color: AppColors.carbon, w: FontWeight.w500)),
        const Spacer(),
        Text(tr('来自手表', 'From watch'), style: AppText.body(11.5, color: AppColors.silver)),
      ]),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${s.recovery}', style: AppText.numeral(52)),
        Padding(padding: const EdgeInsets.only(bottom: 8, left: 2),
            child: Text('/100', style: AppText.numeral(20, color: AppColors.silver))),
        const SizedBox(width: 12),
        Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('恢复力 · ${s.word}', 'Recovery · ${s.word}'),
                style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(s.deltaText, style: AppText.body(12.5, color: AppColors.accent)),
          ]))),
      ]),
      const SizedBox(height: 14),
      SizedBox(
        height: 6, width: double.infinity,
        child: Stack(fit: StackFit.expand, children: [
          DecoratedBox(decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(3))),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: (s.recovery / 100).clamp(0.0, 1.0),
            child: DecoratedBox(decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(3))),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: _bsMetric(Icons.nightlight_round, tr('睡眠', 'Sleep'), s.sleepText,
            s.deepMin != null ? tr('深睡 ${s.deepMin}m', 'deep ${s.deepMin}m') : '')),
        Container(width: 1, height: 34, color: AppColors.cloud),
        Expanded(child: _bsMetric(Icons.favorite_border, tr('静息心率', 'Resting HR'),
            s.restingHr != null ? '${s.restingHr}${tr(' bpm', ' bpm')}' : '--',
            s.restingHrDelta != null
                ? '${s.restingHrDelta! > 0 ? '+' : ''}${s.restingHrDelta}${s.restingHrDelta! <= 0 ? tr(' · 更稳', ' · steady') : ''}'
                : '')),
      ]),
    ]);
  }

  Widget _bsMetric(IconData icon, String label, String value, String sub) => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.graphite),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: AppText.body(11, color: AppColors.pewter)),
            Text(value, style: AppText.body(18, color: AppColors.carbon, w: FontWeight.w500)),
            if (sub.isNotEmpty) Text(sub, style: AppText.body(10.5, color: AppColors.silver)),
          ]),
        ]),
      );

  Widget _bsEmpty() => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          await Navigator.push(context,
              MaterialPageRoute(builder: (_) => const HealthAuthPage()));
          if (mounted) BodyStatusController.instance.loadCached();
        },
        child: Row(children: [
          Container(width: 38, height: 38,
              decoration: BoxDecoration(color: AppColors.accent.withOpacity(.10), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.watch_outlined, size: 20, color: AppColors.accent)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('连接手表 · 身体状态', 'Connect watch · Body state'),
                style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(tr('读取睡眠与静息心率，生成恢复力', 'Read sleep & resting HR to get recovery'),
                style: AppText.body(11.5, color: AppColors.pewter)),
          ])),
          ValueListenableBuilder<bool>(
            valueListenable: BodyStatusController.instance.syncing,
            builder: (_, b, __) => b
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chevron_right, size: 20, color: AppColors.silver),
          ),
        ]),
      );

  // 顾问提示条：补全型偏行动（带 CTA），连击偏庆祝，趋势偏温和。
  Widget _nudgeBanner(AppNudge n) {
    final isComplete = n.type == 'complete';
    final isStreak = n.type == 'streak';
    final accent = isComplete ? AppColors.accent : isStreak ? const Color(0xFF2FA35A) : const Color(0xFFB4842E);
    final tint = accent.withOpacity(.08);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: tint, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withOpacity(.20)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1),
            child: Icon(isComplete ? Icons.radio_button_unchecked : isStreak ? Icons.local_fire_department : Icons.trending_up,
                size: 18, color: accent)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.title, style: AppText.body(13.5, color: AppColors.carbon, w: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(n.body, style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.45)),
          if (isComplete && n.cta != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onQuickAdd?.call(),
              child: Text('${n.cta} →', style: AppText.body(12.5, color: accent, w: FontWeight.w600)),
            ),
          ],
        ])),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => NudgeController.instance.dismiss(),
          child: const Padding(padding: EdgeInsets.all(4),
              child: Icon(Icons.close, size: 16, color: AppColors.silver)),
        ),
      ]),
    );
  }

  Widget _suggestions(Suggestion s) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('补强建议 · ${s.system!.nameCn}','Boost · ${s.system!.nameCn}'), style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(tr('今天还差这一个系统','One system left today'), style: AppText.body(13, color: AppColors.pewter)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, children: [
            for (final id in s.foodIds.take(3)) FTag(sugNames[id] ?? '…'),
          ]),
          const SizedBox(height: 13),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onOpenRecipes,
            child: Text(tr('把它们做成一餐 →','Cook them into a meal →'),
                style: AppText.body(12.5, color: AppColors.accent, w: FontWeight.w500)),
          ),
        ]),
      );

  Widget _logged(List<LogItem> logs) {
    final sorted = [...logs]..sort((a, b) => a.time.compareTo(b.time));
    final groups = <String, List<LogItem>>{};
    for (final l in sorted) {
      (groups[mealGroupOf(l)] ??= []).add(l);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('今日已记录','Logged Today'), style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
      if (logs.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(tr('还没有记录，点下方 ＋ 添加第一笔','No logs yet — tap ＋ below to add your first'),
              style: AppText.body(13, color: AppColors.silver)),
        ),
      for (final g in mealOrder)
        if (groups[g]?.isNotEmpty ?? false) ...[
          const SizedBox(height: 16),
          Row(children: [
            Text(g, style: AppText.body(13, color: AppColors.graphite, w: FontWeight.w500)),
            const SizedBox(width: 8),
            Text(tr('${groups[g]!.length} 项','${groups[g]!.length} items'), style: AppText.body(12, color: AppColors.silver)),
          ]),
          for (int i = 0; i < groups[g]!.length; i++) ...[
            if (i > 0) const HairLine(),
            _logRow(groups[g]![i]),
          ],
        ],
    ]);
  }

  Future<void> _deleteLog(LogItem l) async {
    day?.logs.remove(l);
    if (mounted) {
      setState(() {});
      showAppToast(context, '已删除「${l.nameCn}」');
    }
    try { await ApiClient.instance.deleteLog(l.id); } catch (_) {}
    load();
  }

  Widget _allCoveredCard() => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('今天 5 个防御系统全部点亮','All 5 defense systems lit today'), style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 6),
            Text(tr('保持住这个节奏，明天继续。','Keep this rhythm — carry on tomorrow.'),
                style: AppText.body(13, color: AppColors.pewter).copyWith(height: 1.5)),
          ]),
        ),
      );

  // 饭圈同步的记录用真实菜照片作缩略图，其余用食物图标
  Widget _thumb(LogItem l) {
    if (l.fromCircle && l.foodId.startsWith('post:')) {
      final pid = l.foodId.substring('post:'.length);
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          ApiClient.instance.circleImageUrl(pid),
          width: 44, height: 44, fit: BoxFit.cover, gaplessPlayback: true,
          errorBuilder: (_, __, ___) => FoodThumb(size: 44, name: l.nameCn),
        ),
      );
    }
    return FoodThumb(size: 44, name: l.nameCn);
  }

  Widget _detailFor(LogItem l) {
    if (l.foodId.startsWith('post:')) {
      return PostDetailPage(postId: l.foodId.substring('post:'.length));
    }
    if (l.foodId.startsWith('recipe:')) {
      return RecipeDetailPage(recipeId: l.foodId.substring('recipe:'.length));
    }
    if (!l.inLibrary) return AiFoodDetailPage(name: l.nameCn);
    return FoodDetailPage(foodId: l.foodId);
  }

  Widget _logRow(LogItem l) => Dismissible(
        key: ValueKey(l.id),
        direction: DismissDirection.endToStart, // 向左滑动删除
        onDismissed: (_) => _deleteLog(l),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 6),
          child: const Icon(Icons.delete_outline, size: 22, color: Color(0xFFE0463D)),
        ),
        child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => _detailFor(l)));
          load();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(children: [
            _thumb(l),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(l.nameCn, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500))),
                if (l.fromCircle)
                  Padding(padding: const EdgeInsets.only(left: 8), child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0x143E6AE1), borderRadius: BorderRadius.circular(4)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.blur_on, size: 11, color: AppColors.accent),
                      const SizedBox(width: 4),
                      Text('饭圈同步${l.score != null ? " · ${l.score}" : ""}',
                          style: AppText.body(10.5, color: AppColors.accent, w: FontWeight.w500)),
                    ]),
                  ))
                else if (!l.inLibrary)
                  Padding(padding: const EdgeInsets.only(left: 8), child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(4)),
                    child: Text(tr('库外','Custom'), style: AppText.body(10.5, color: AppColors.pewter)),
                  )),
              ]),
              const SizedBox(height: 2),
              Text(l.time, style: AppText.body(12, color: AppColors.pewter)),
            ])),
            SysDots(l.systems),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.silver),
          ]),
        ),
      ),
      );

  String _dateLabel() => DateFormat('M 月 d 日 · EEEE', 'zh_CN').format(DateTime.now());
}
