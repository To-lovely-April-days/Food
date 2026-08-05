import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../foods/food_detail_page.dart';
import '../foods/ai_food_detail_page.dart';
import '../foods/recipe_page.dart';

/// 历史记录 · 日历 + 当日打卡明细。
/// 日历点：实心 = 当日达标（覆盖系统数 ≥ 目标），空心 = 部分覆盖。
class HistoryCalendarPage extends StatefulWidget {
  final int initialStreak;
  const HistoryCalendarPage({super.key, this.initialStreak = 0});
  @override
  State<HistoryCalendarPage> createState() => _HistoryCalendarPageState();
}

class _HistoryCalendarPageState extends State<HistoryCalendarPage> {
  late int _year, _month;
  late DateTime _today;
  DateTime? _selected;
  final Map<int, int> _cov = {}; // 日 → 覆盖系统数
  DaySummary? _detail;
  int _goal = 5;
  bool _loadingMonth = true;
  bool _loadingDay = false;

  @override
  void initState() {
    super.initState();
    _today = DateTime.now();
    _year = _today.year;
    _month = _today.month;
    _selected = DateTime(_today.year, _today.month, _today.day);
    _init();
  }

  Future<void> _init() async {
    final sp = await SharedPreferences.getInstance();
    _goal = sp.getInt('pref_goal_systems') ?? 5;
    await _loadMonth();
    if (_selected != null) _loadDay(_selected!);
  }

  Future<void> _loadMonth() async {
    setState(() => _loadingMonth = true);
    try {
      final list = await ApiClient.instance.monthHistory(_year, _month);
      _cov.clear();
      for (final d in list) {
        final day = int.tryParse(d.date.split('-').last) ?? 0;
        if (day > 0) _cov[day] = d.coverage;
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingMonth = false);
  }

  Future<void> _loadDay(DateTime d) async {
    setState(() => _loadingDay = true);
    try {
      final s = await ApiClient.instance.day(_fmt(d));
      if (mounted) setState(() => _detail = s);
    } catch (_) {
      if (mounted) setState(() => _detail = null);
    }
    if (mounted) setState(() => _loadingDay = false);
  }

  void _shiftMonth(int delta) {
    var m = _month + delta, y = _year;
    if (m < 1) { m = 12; y--; }
    if (m > 12) { m = 1; y++; }
    setState(() { _year = y; _month = m; _selected = null; _detail = null; });
    _loadMonth();
  }

  bool get _isFuture => DateTime(_year, _month).isAfter(DateTime(_today.year, _today.month));

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final daysIn = DateUtils.getDaysInMonth(_year, _month);
    final lead = (DateTime(_year, _month, 1).weekday + 6) % 7; // 周一为首列
    final metDays = _cov.values.where((c) => c >= _goal).length;
    final logged = _cov.values.where((c) => c > 0).toList();
    final avg = logged.isEmpty ? 0 : (logged.reduce((a, b) => a + b) / logged.length / 5 * 100).round();

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 6, 24, 60), children: [
          const BackChevron(),
          const SizedBox(height: 10),
          Text('历史记录', style: AppText.display(28)),

          // 月份切换
          const SizedBox(height: 20),
          Row(children: [
            Text('$_year 年 $_month 月', style: AppText.body(18, color: AppColors.carbon, w: FontWeight.w500)),
            const Spacer(),
            _navBtn(Icons.chevron_left, () => _shiftMonth(-1)),
            const SizedBox(width: 8),
            _navBtn(Icons.chevron_right, _isFuture ? null : () => _shiftMonth(1)),
          ]),

          // 月度统计
          const SizedBox(height: 16),
          Row(children: [
            _stat('达标', '$metDays', '天'),
            _stat('连续', '${widget.initialStreak}', '天'),
            _stat('平均覆盖', '$avg', '%'),
          ]),

          // 星期表头
          const SizedBox(height: 20),
          Row(children: [
            for (final w in const ['一', '二', '三', '四', '五', '六', '日'])
              Expanded(child: Center(child: Text(w, style: AppText.body(11.5, color: AppColors.silver)))),
          ]),

          // 日历网格
          const SizedBox(height: 10),
          if (_loadingMonth)
            const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator()))
          else
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.92,
              children: [
                for (int i = 0; i < lead; i++) const SizedBox(),
                for (int d = 1; d <= daysIn; d++) _dayCell(d),
              ],
            ),

          const SizedBox(height: 14),
          Row(children: [
            _legend(true, '达标'),
            const SizedBox(width: 18),
            _legend(false, '部分覆盖'),
          ]),

          // 选中日明细
          if (_selected != null) ...[
            const SizedBox(height: 26),
            const HairLine(),
            const SizedBox(height: 18),
            _dayDetail(),
          ],
        ]),
      ),
    );
  }

  Widget _navBtn(IconData ic, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32, height: 32,
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
          child: Icon(ic, size: 18, color: onTap == null ? AppColors.pale : AppColors.carbon),
        ),
      );

  Widget _stat(String label, String value, String unit) => Expanded(
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text('$label ', style: AppText.body(13, color: AppColors.pewter)),
          Text(value, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w600)),
          Text(' $unit', style: AppText.body(13, color: AppColors.pewter)),
        ]),
      );

  Widget _dayCell(int d) {
    final cov = _cov[d] ?? 0;
    final done = cov >= _goal;
    final part = cov > 0 && cov < _goal;
    final isSel = _selected != null && _selected!.day == d;
    final isToday = _year == _today.year && _month == _today.month && d == _today.day;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final picked = DateTime(_year, _month, d);
        setState(() => _selected = picked);
        _loadDay(picked);
      },
      child: Container(
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: isSel ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.r),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('$d', style: AppText.body(14,
              color: isSel ? Colors.white : (isToday ? AppColors.accent : AppColors.carbon),
              w: isToday ? FontWeight.w600 : FontWeight.w400)),
          const SizedBox(height: 5),
          Container(
            width: 5, height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? (isSel ? Colors.white : AppColors.accent) : Colors.transparent,
              border: part ? Border.all(color: isSel ? Colors.white : AppColors.pale, width: 1) : null,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _legend(bool done, String label) => Row(children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.accent : Colors.transparent,
          border: done ? null : Border.all(color: AppColors.pale, width: 1),
        )),
        const SizedBox(width: 6),
        Text(label, style: AppText.body(11.5, color: AppColors.pewter)),
      ]);

  Widget _dayDetail() {
    final sel = _selected!;
    final dateLabel = DateFormat('M 月 d 日 · EEEE', 'zh_CN').format(sel);
    if (_loadingDay && _detail == null) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator()));
    }
    final detail = _detail;
    final covered = detail?.coveredSystems ?? [];
    final List<LogItem> logs = [...?detail?.logs]..sort((a, b) => a.time.compareTo(b.time));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(dateLabel, style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
        const Spacer(),
        Text('${covered.length} / 5 系统覆盖', style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500)),
      ]),
      const SizedBox(height: 12),
      for (final s in DefenseSystem.values) _todoRow(s, covered.contains(s), logs),

      const SizedBox(height: 24),
      Text('当日饮食记录', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
      if (logs.isEmpty)
        Padding(padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('这一天没有记录', style: AppText.body(13, color: AppColors.silver)))
      else
        for (int i = 0; i < logs.length; i++) ...[
          if (i > 0) const HairLine(),
          _foodRow(logs[i]),
        ],
    ]);
  }

  Widget _todoRow(DefenseSystem s, bool covered, List<LogItem> logs) {
    final foods = <String>{};
    for (final l in logs) {
      if (l.systems.contains(s)) foods.add(l.nameCn);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        SystemCircle(s, covered, size: 38),
        const SizedBox(width: 13),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.nameCn, style: AppText.body(15,
              color: covered ? AppColors.carbon : AppColors.silver, w: FontWeight.w500)),
          const SizedBox(height: 2),
          Text(covered ? foods.join(' · ') : '这天没覆盖',
              style: AppText.body(12, color: covered ? AppColors.pewter : AppColors.silver)),
        ])),
        Container(
          width: 24, height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: covered ? AppColors.accent : Colors.transparent,
            border: covered ? null : Border.all(color: AppColors.cloud, width: 1.5),
          ),
          child: covered ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
        ),
      ]),
    );
  }

  Widget _foodRow(LogItem l) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final Widget page = l.foodId.startsWith('recipe:')
              ? RecipeDetailPage(recipeId: l.foodId.substring('recipe:'.length))
              : !l.inLibrary
                  ? AiFoodDetailPage(name: l.nameCn)
                  : FoodDetailPage(foodId: l.foodId);
          Navigator.push(context, MaterialPageRoute(builder: (_) => page));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(children: [
            FoodThumb(size: 40, name: l.nameCn),
            const SizedBox(width: 13),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.nameCn, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
              const SizedBox(height: 2),
              Text('${l.time}${l.meal != null ? ' · ${l.meal}' : ''}',
                  style: AppText.body(12, color: AppColors.pewter)),
            ])),
            SysDots(l.systems),
          ]),
        ),
      );
}
