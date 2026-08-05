import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../i18n/l10n.dart';
import '../advisor/advisor_chat_page.dart';
import '../advisor/weekly_report_page.dart';

/// 洞察页 v2 · 由「洞察内核」确定性结论驱动。
/// 结论先行 → 4 项 KPI → 成分趋势 → 五系统长期覆盖 → 加法建议 → 问问顾问。
/// 记录不足时进入冷启动态（不硬造洞察）。
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  InsightCore? core;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { _loading = true; _error = false; });
    try {
      final r = await ApiClient.instance.advisorInsight();
      if (mounted) setState(() { core = r; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = true; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.accent,
          onRefresh: load,
          child: _loading
              ? const _Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2))
              : _error
                  ? _Center(child: _errorView())
                  : core == null || !core!.ready
                      ? _coldStart()
                      : _content(core!),
        ),
      ),
    );
  }

  Widget _errorView() => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr('洞察暂时加载不出来','Insights unavailable'), style: AppText.body(14, color: AppColors.pewter)),
        const SizedBox(height: 12),
        SecondaryButton(tr('重试', 'Retry'), onTap: load),
      ]);

  // ---- 冷启动：记录不足，不出洞察 ----
  Widget _coldStart() {
    final c = core;
    final need = c?.needDays ?? 5;
    final done = c?.recordDays ?? 0;
    final total = done + need;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
      children: [
        if (Navigator.of(context).canPop()) ...[const BackChevron(), const SizedBox(height: 8)],
        Text(tr('洞察','Insights'), style: AppText.display(28)),
        const SizedBox(height: 8),
        Text(tr('AI 营养顾问','AI Nutrition Advisor'), style: AppText.body(14, color: AppColors.pewter)),
        const SizedBox(height: 56),
        Text(tr('再记 $need 天', '$need more days'), style: AppText.numeral(40)),
        const SizedBox(height: 10),
        Text(tr('出你的完整饮食画像','to reveal your full diet profile'), style: AppText.body(15, color: AppColors.graphite)),
        const SizedBox(height: 24),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 6,
            backgroundColor: AppColors.ash,
            valueColor: const AlwaysStoppedAnimation(AppColors.accent),
          ),
        ),
        const SizedBox(height: 10),
        Text(tr('已记录 $done / $total 天', 'Logged $done / $total days'), style: AppText.body(12, color: AppColors.silver)),
        const SizedBox(height: 40),
        Text(tr('顾问会根据你每天的记录，找出正在变好的项、藏着的短板，再给几条只做加法的小建议。记得越全，看得越准。','From your daily logs, the advisor finds what is improving, hidden gaps, and a few add-only tips. The fuller your logs, the sharper it gets.'),
            style: AppText.body(13, color: AppColors.pewter).copyWith(height: 1.7)),
      ],
    );
  }

  // ---- 完整洞察 ----
  Widget _content(InsightCore c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
      children: [
        if (Navigator.of(context).canPop()) ...[const BackChevron(), const SizedBox(height: 8)],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('洞察','Insights'), style: AppText.display(28)),
          const Spacer(),
          Padding(padding: const EdgeInsets.only(top: 8),
              child: Text(tr('本周 · ${c.recordDays} 天记录', 'This week · ${c.recordDays} days'), style: AppText.body(13, color: AppColors.silver))),
        ]),
        const SizedBox(height: 28),

        // 结论先行
        _verdictBlock(c),
        const SizedBox(height: 30), const HairLine(), const SizedBox(height: 26),

        // 4 项 KPI
        _kpiRow(c),
        const SizedBox(height: 26),

        // 本周周报 · 人格卡入口
        _weeklyEntry(),
        const SizedBox(height: 30), const HairLine(), const SizedBox(height: 26),

        // 成分趋势
        Text(tr('成分趋势','Nutrient Trends'), style: AppText.body(13, color: AppColors.pewter, w: FontWeight.w500)),
        const SizedBox(height: 4),
        Text(tr('按你记录的食物估算，看倾向不看精确值','Estimated from your logs — trends, not exact values'), style: AppText.body(11.5, color: AppColors.silver)),
        const SizedBox(height: 20),
        for (final t in c.trends) _trendRow(t),
        const SizedBox(height: 12), const HairLine(), const SizedBox(height: 26),

        // 五系统长期覆盖
        Text(tr('五大系统 · 近 28 天覆盖','5 Systems · 28-day coverage'), style: AppText.body(13, color: AppColors.pewter, w: FontWeight.w500)),
        const SizedBox(height: 20),
        for (final s in c.systems) _systemRow(s),
        const SizedBox(height: 16), const HairLine(), const SizedBox(height: 26),

        // 加法建议
        Text(tr('给你的建议','Suggestions'), style: AppText.body(13, color: AppColors.pewter, w: FontWeight.w500)),
        const SizedBox(height: 18),
        for (final tip in c.tips) _tipRow(tip),
        const SizedBox(height: 30),

        // 问问顾问
        _advisorEntry(),
      ],
    );
  }

  Widget _verdictBlock(InsightCore c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 6, height: 6, decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(c.kicker, style: AppText.body(12, color: AppColors.accent, w: FontWeight.w600)),
        ]),
        const SizedBox(height: 14),
        Text(c.verdict, style: AppText.display(20).copyWith(height: 1.55)),
      ]);

  Widget _kpiRow(InsightCore c) {
    final divDelta = c.diversityDelta;
    final divSub = divDelta == 0
        ? tr('与上周持平', 'same as last week')
        : '${divDelta > 0 ? "+" : ""}$divDelta ${tr('较上周', 'vs last wk')}';
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _kpi('${c.weekHealth}', tr('周均健康分', 'Avg Health')),
      _kpi('${c.metDays}', tr('达标天数', 'Met Days')),
      _kpi('${c.streak}', tr('连续打卡', 'Streak')),
      _kpi('${c.foodKinds}', tr('食材种数', 'Food Kinds'), sub: divSub),
    ]);
  }

  Widget _kpi(String v, String l, {String? sub}) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v, style: AppText.numeral(30)),
          const SizedBox(height: 4),
          Text(l, style: AppText.body(11.5, color: AppColors.pewter)),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub, style: AppText.body(10, color: AppColors.silver)),
          ],
        ]),
      );

  // ---- 成分趋势行：标签 + 状态 + 迷你折线 + delta ----
  Widget _trendRow(InsightTrend t) {
    final stateColor = t.good ? AppColors.accent : t.warn ? const Color(0xFFB4842E) : AppColors.graphite;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(children: [
        SizedBox(width: 78, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.label, style: AppText.body(13.5, color: AppColors.carbon, w: FontWeight.w500)),
          const SizedBox(height: 3),
          Text(t.state, style: AppText.body(11, color: stateColor, w: FontWeight.w500)),
        ])),
        Expanded(child: SizedBox(height: 34, child: CustomPaint(
          painter: _SparkPainter(t.spark, t.good ? AppColors.accent : AppColors.pale),
        ))),
        const SizedBox(width: 14),
        SizedBox(width: 52, child: Text(t.delta, textAlign: TextAlign.right,
            style: AppText.body(12, color: AppColors.pewter))),
      ]),
    );
  }

  Widget _systemRow(InsightSystem s) {
    final color = s.weak ? const Color(0xFFB4842E) : AppColors.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(children: [
        SizedBox(width: 60, child: Row(children: [
          Text(s.nameCn, style: AppText.body(13.5, color: AppColors.carbon, w: FontWeight.w500)),
          if (s.weak) Padding(padding: const EdgeInsets.only(left: 4),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(color: const Color(0xFFB4842E).withOpacity(.12), borderRadius: BorderRadius.circular(3)),
                  child: Text(tr('弱','Low'), style: AppText.body(9, color: const Color(0xFFB4842E), w: FontWeight.w600)))),
        ])),
        Expanded(child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (s.pct / 100).clamp(0, 1).toDouble(),
            minHeight: 6, backgroundColor: AppColors.ash,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        )),
        const SizedBox(width: 12),
        SizedBox(width: 36, child: Text('${s.pct}%', textAlign: TextAlign.right,
            style: AppText.body(12, color: AppColors.pewter))),
      ]),
    );
  }

  Widget _tipRow(InsightTip t) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${t.idx}', style: AppText.numeral(15, color: AppColors.accent)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.title, style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(t.body, style: AppText.body(12.5, color: AppColors.pewter).copyWith(height: 1.55)),
          ])),
        ]),
      );

  Widget _weeklyEntry() => GestureDetector(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const WeeklyReportPage())),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cloud),
          ),
          child: Row(children: [
            const Text('🏅', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('本周周报 · 人格卡','Weekly Report · Persona Card'), style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(tr('看看这周你是哪种「吃货人格」','See which foodie persona you are'), style: AppText.body(12, color: AppColors.pewter)),
            ])),
            const Icon(Icons.chevron_right, color: AppColors.silver, size: 20),
          ]),
        ),
      );

  Widget _advisorEntry() => GestureDetector(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AdvisorChatPage())),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(color: AppColors.carbon, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('问问营养顾问','Ask the advisor'), style: AppText.body(15, color: AppColors.white, w: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(tr('基于你的记录，聊聊怎么吃','Chat about how to eat, from your logs'), style: AppText.body(12, color: AppColors.pale)),
            ])),
            const Icon(Icons.arrow_forward, color: AppColors.white, size: 18),
          ]),
        ),
      );
}

class _Center extends StatelessWidget {
  final Widget child;
  const _Center({required this.child});
  @override
  Widget build(BuildContext context) => ListView(children: [
        SizedBox(height: MediaQuery.of(context).size.height * .35),
        Center(child: child),
      ]);
}

/// 迷你折线（成分趋势 7 天倾向）。数据点被归一化到 [0,1]。
class _SparkPainter extends CustomPainter {
  final List<double> data;
  final Color color;
  _SparkPainter(this.data, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final maxV = data.reduce((a, b) => a > b ? a : b);
    final minV = data.reduce((a, b) => a < b ? a : b);
    final range = (maxV - minV).abs() < 1e-6 ? 1.0 : (maxV - minV);
    final n = data.length;
    final dx = n <= 1 ? 0.0 : size.width / (n - 1);
    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final norm = (data[i] - minV) / range; // 0..1
      final y = size.height - 4 - norm * (size.height - 8);
      pts.add(Offset(i * dx, y));
    }
    // 折线
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) { path.lineTo(pts[i].dx, pts[i].dy); }
    canvas.drawPath(path, line);
    // 末点强调
    canvas.drawCircle(pts.last, 2.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.data != data || old.color != color;
}
