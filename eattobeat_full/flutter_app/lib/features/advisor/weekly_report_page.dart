import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../i18n/l10n.dart';
import 'persona_card.dart';

/// 周报页 · 1:1 还原「深色证件 hero + 白页体检报告 + 晒到饭圈」。
class WeeklyReportPage extends StatefulWidget {
  const WeeklyReportPage({super.key});
  @override
  State<WeeklyReportPage> createState() => _WeeklyReportPageState();
}

// 报告白页用到的浅色（对应设计稿 CSS 变量）
const _en = Color(0xFFBCBCC1);

class _WeeklyReportPageState extends State<WeeklyReportPage> {
  WeeklyReport? r;
  bool _loading = true, _error = false;
  bool _sharing = false;
  String _holder = '持证人';
  final _cardKey = GlobalKey();

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() { _loading = true; _error = false; });
    try {
      final res = await ApiClient.instance.advisorWeekly();
      String holder = _holder;
      try { holder = (await ApiClient.instance.fetchUsername()) ?? holder; } catch (_) {}
      if (mounted) setState(() { r = res; _holder = holder; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = true; _loading = false; });
    }
  }

  String get _issueDate {
    final n = DateTime.now();
    return '${n.year}.${n.month.toString().padLeft(2, '0')}.${n.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.accent, strokeWidth: 2))
            : _error
                ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(tr('周报暂时加载不出来', 'Weekly report unavailable'), style: AppText.body(14, color: AppColors.pewter)),
                    const SizedBox(height: 12),
                    SecondaryButton(tr('重试', 'Retry'), onTap: load),
                  ]))
                : _body(r!),
      ),
    );
  }

  Widget _nav() => SizedBox(
        height: 44,
        child: Row(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).maybePop(),
            child: const Icon(Icons.chevron_left, size: 26, color: AppColors.carbon),
          ),
          const Spacer(),
          Text(tr('本周体检', 'Weekly Check'), style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
          const Spacer(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: r?.ready == true ? _share : null,
            child: Icon(Icons.ios_share, size: 20,
                color: r?.ready == true ? AppColors.carbon : AppColors.silver),
          ),
        ]),
      );

  Widget _body(WeeklyReport w) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 34),
        children: [
          _nav(),
          if (!w.ready) _coldNote(w) else ...[
            // HERO 证件卡
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: RepaintBoundary(
                key: _cardKey,
                child: PersonaCard(w: w, holderName: _holder, issueDate: _issueDate),
              ),
            ),
            // 白页体检报告
            _reportHeader(w),
            _kpis(w),
            _didWell(w),
            _nextOneThing(w),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 16, 2, 0),
              child: Text(tr('每周日 24:00 结算 · 仅供饮食参考，不构成医疗建议',
                  'Settles Sun 24:00 · Dietary reference only, not medical advice'),
                  style: AppText.body(9.5, color: AppColors.silver).copyWith(
                      fontFamily: 'monospace', letterSpacing: .2)),
            ),
            _shareCta(),
          ],
        ],
      );

  // ---- 冷启动 ----
  Widget _coldNote(WeeklyReport w) => Container(
        margin: const EdgeInsets.only(top: 40),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('再记 ${w.needDays} 天解锁本周证件', 'Log ${w.needDays} more days to unlock your card'),
              style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(w.blurb, style: AppText.body(13, color: AppColors.pewter).copyWith(height: 1.6)),
        ]),
      );

  // ---- 报告小标题 + 日期 ----
  Widget _reportHeader(WeeklyReport w) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 26, 2, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (!L10n.isEn) ...[
            Text('本周体检', style: AppText.body(11, color: AppColors.silver)),
            const SizedBox(width: 6),
          ],
          Text('WEEKLY CHECK', style: AppText.body(11, color: _en, w: FontWeight.w400).copyWith(letterSpacing: 1.3)),
          const Spacer(),
          Text(w.rangeShort, style: AppText.body(10, color: AppColors.pewter).copyWith(
              fontFamily: 'monospace', letterSpacing: .2)),
        ]),
      );

  // ---- 4 项 KPI ----
  Widget _kpis(WeeklyReport w) {
    String sign(int n) => '${n >= 0 ? '+' : ''}$n';
    final items = [
      [sign(w.wowHealth), tr('较上周', 'vs last wk'), 'WoW'],
      ['${w.recordDays}·7', tr('打卡天', 'Days'), 'DAYS'],
      [sign(w.diversityDelta), tr('多样性', 'Variety'), 'VARIETY'],
      ['${w.avgSystems}·5', tr('系统', 'Systems'), 'SYSTEMS'],
    ];
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: const BoxDecoration(border: Border(
        top: BorderSide(color: AppColors.cloud), bottom: BorderSide(color: AppColors.cloud))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < items.length; i++)
          Expanded(child: Container(
            padding: EdgeInsets.only(left: i > 0 ? 13 : 0),
            decoration: i > 0 ? const BoxDecoration(border: Border(
              left: BorderSide(color: AppColors.cloud))) : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(items[i][0], style: TextStyle(fontFamily: 'monospace', fontSize: 20,
                  fontWeight: FontWeight.w500, color: AppColors.accent)),
              const SizedBox(height: 6),
              Text(items[i][1], style: AppText.body(10, color: AppColors.pewter)),
              const SizedBox(height: 1),
              Text(items[i][2], style: TextStyle(fontSize: 7.5, color: _en, letterSpacing: 1)),
            ]),
          )),
      ]),
    );
  }

  // ---- 做得好 ----
  Widget _didWell(WeeklyReport w) {
    final good = w.trends.where((t) => t.good).map((t) => t.label).toList();
    final title = good.isNotEmpty
        ? (L10n.isEn ? '${good.take(2).join(', ')} on track' : '${good.take(2).join('、')} 到位')
        : tr('记录很稳，继续保持', 'Steady logging — keep it up');
    return _pblk('做得好', 'DID WELL', title, w.blurb);
  }

  Widget _pblk(String cn, String en, String head, String body) => Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.cloud))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _kLabel(cn, en),
          const SizedBox(height: 7),
          Text(head, style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
          const SizedBox(height: 5),
          Text(body, style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.55)),
        ]),
      );

  // ---- 下周就做这一件 ----
  Widget _nextOneThing(WeeklyReport w) {
    final tip = w.tips.isNotEmpty ? w.tips.first : null;
    final head = tip?.title ?? tr('保持这个节奏', 'Keep this rhythm');
    final target = tip?.body ?? tr('继续每天记录，多点花样就好。', 'Keep logging daily and add some variety.');
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.cloud))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _kLabel('下周就做这一件', 'NEXT ONE THING'),
        const SizedBox(height: 7),
        Text(head, style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
        const SizedBox(height: 8),
        Container(width: 40, height: 2, decoration: BoxDecoration(
          color: AppColors.accent, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 8),
        Text(target, style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500).copyWith(height: 1.5)),
      ]),
    );
  }

  Widget _kLabel(String cn, String en) => L10n.isEn
      ? Text(en, style: TextStyle(fontSize: 10.5, color: AppColors.silver, letterSpacing: .5))
      : Text.rich(TextSpan(children: [
          TextSpan(text: cn, style: AppText.body(10.5, color: AppColors.silver)),
          TextSpan(text: '  $en', style: TextStyle(fontSize: 10.5, color: _en, letterSpacing: 1.3)),
        ]));

  // ---- 晒到饭圈 ----
  Widget _shareCta() => Padding(
        padding: const EdgeInsets.only(top: 20),
        child: GestureDetector(
          onTap: _sharing ? null : _share,
          child: Container(
            height: 46, alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cloud)),
            child: _sharing
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.pewter)),
                    const SizedBox(width: 10),
                    Text(tr('生成中…', 'Generating…'), style: AppText.body(13.5, color: AppColors.pewter, w: FontWeight.w500)),
                  ])
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.ios_share, size: 17, color: AppColors.carbon),
                    const SizedBox(width: 8),
                    Text(tr('晒到饭圈 · 生成分享卡', 'Share to Circle · Make card'),
                        style: AppText.body(13.5, color: AppColors.carbon, w: FontWeight.w500)),
                  ]),
          ),
        ),
      );

  // 截图证件卡 → 预览（直接发饭圈的后端支路下一批接入）
  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    Uint8List? bytes;
    try {
      bytes = await _capture();
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
    if (bytes == null || !mounted) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('生成分享卡失败，请重试', 'Failed to make card, try again'))));
      return;
    }
    final data = bytes;
    final w = MediaQuery.of(context).size.width;
    showDialog(context: context, builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: w * .82, maxHeight: 560),
          child: ClipRRect(borderRadius: BorderRadius.circular(14),
              child: Image.memory(data, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
        ),
        const SizedBox(height: 16),
        Text(tr('分享卡已生成', 'Share card ready'), style: AppText.body(13, color: Colors.white, w: FontWeight.w500)),
        const SizedBox(height: 4),
        Text(tr('「直接发到饭圈」将在下一版接入', 'Direct posting coming next'),
            style: AppText.body(11, color: Colors.white70)),
      ]),
    ));
  }

  // 稳健截图：卡已在屏上（已绘制），直接光栅化；限制像素比 + 超时兜底，绝不无限卡住
  Future<Uint8List?> _capture() async {
    try {
      // 让「生成中…」先渲染一帧
      await Future<void>.delayed(const Duration(milliseconds: 32));
      final ctx = _cardKey.currentContext;
      if (ctx == null) return null;
      final ro = ctx.findRenderObject();
      if (ro is! RenderRepaintBoundary) return null;
      // 2x 采样足够清晰，又不至于让 PNG 编码拖垮模拟器
      final img = await ro.toImage(pixelRatio: 2).timeout(const Duration(seconds: 8));
      final bd = await img.toByteData(format: ui.ImageByteFormat.png)
          .timeout(const Duration(seconds: 8));
      img.dispose();
      return bd?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}
