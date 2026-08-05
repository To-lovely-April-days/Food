import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/food_art.dart';
import '../../widgets/feedback.dart';
import 'circle_widgets.dart';
import 'share_post_page.dart';

/// 手动录入食材 → 生成一张「菜卡」作为图片 → 分享到饭圈。
/// 没有照片时用所选食材的图标合成一张卡片当作帖子配图（后端对生成图跳过判图）。
class ManualDishPage extends StatefulWidget {
  const ManualDishPage({super.key});
  @override
  State<ManualDishPage> createState() => _ManualDishPageState();
}

class _ManualDishPageState extends State<ManualDishPage> {
  final _name = TextEditingController();
  final _cardKey = GlobalKey();
  List<FoodListItem> _results = [];
  final List<FoodListItem> _selected = [];   // 库内食材
  final List<String> _custom = [];           // 库外（用户手输）食材
  final Map<String, String> _customIcon = {}; // 库外食材 → AI 匹配到的图标键
  final Set<String> _iconLoading = {};        // 正在匹配图标的库外食材
  String? _checking;                          // 正在 AI 校验是否食材的名字
  String _query = '';
  bool _loading = true;
  bool _busy = false;

  static const _max = 9;
  int get _total => _selected.length + _custom.length;

  @override
  void initState() { super.initState(); _search(''); }

  @override
  void dispose() { _name.dispose(); super.dispose(); }

  // 系统只来自库内食材；库外食材靠 AI 逐成分分析体现，不直接点亮系统
  List<DefenseSystem> get _systems =>
      _selected.expand((f) => f.systemSet).toSet().toList();

  Future<void> _search(String q) async {
    setState(() => _query = q.trim());
    try {
      final p = await ApiClient.instance.foods(q: q, pageSize: 40);
      if (mounted) setState(() { _results = p.items; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _autoName(String first) {
    if (_name.text.trim().isEmpty && _total == 1) _name.text = first;
  }

  void _toggle(FoodListItem f) {
    setState(() {
      final i = _selected.indexWhere((x) => x.id == f.id);
      if (i >= 0) {
        _selected.removeAt(i);
      } else if (_total < _max) {
        _selected.add(f);
        _autoName(f.nameCn);
      } else {
        showAppToast(context, '最多选 $_max 样食材');
      }
    });
  }

  // 过滤乱输入：只接受 1–10 个纯中文字（可含间隔号），挡掉数字/字母/符号/表情/超长
  static final _foodNameReg = RegExp(r'^[一-龥·]{1,10}$');
  bool _validFoodName(String s) => _foodNameReg.hasMatch(s.trim());

  Future<void> _toggleCustom(String name) async {
    name = name.trim();
    if (name.isEmpty) return;
    final i = _custom.indexWhere((x) => x == name);
    if (i >= 0) {
      setState(() { _custom.removeAt(i); _customIcon.remove(name); _iconLoading.remove(name); });
      return;
    }
    if (!_validFoodName(name)) { showAppToast(context, '请输入有效的食材名（中文）'); return; }
    if (_selected.any((f) => f.nameCn == name)) return; // 已在库内选中
    if (_total >= _max) { showAppToast(context, '最多选 $_max 样食材'); return; }
    // AI 校验是否食材（免费 glm-4v-flash；返回 false 才拦，unknown/超时放行）
    setState(() => _checking = name);
    final ok = await ApiClient.instance.isFoodName(name);
    if (!mounted) return;
    setState(() => _checking = null);
    if (ok == false) { showAppToast(context, '「$name」看起来不是食材，换一个试试'); return; }
    setState(() { _custom.add(name); _autoName(name); });
    _resolveIcon(name); // 生成同款风格图标（带 loading）
  }

  /// 为库外食材匹配图标：关键词命中直接用；否则调 AI 从图标集里挑最接近的一个。
  Future<void> _resolveIcon(String name) async {
    final local = foodIconKeyOrNull(name);
    if (local != null) { setState(() => _customIcon[name] = local); return; }
    setState(() => _iconLoading.add(name));
    String key = '';
    try { key = await ApiClient.instance.suggestFoodIcon(name, foodIconKeys); } catch (_) {}
    if (!mounted) return;
    setState(() {
      _iconLoading.remove(name);
      if (_custom.contains(name)) _customIcon[name] = key.isNotEmpty ? key : 'leafy';
    });
  }

  bool _isSelected(String id) => _selected.any((x) => x.id == id);
  bool _customAdded(String name) => _custom.contains(name.trim());

  Future<Uint8List?> _capture() async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      final ro = _cardKey.currentContext?.findRenderObject();
      if (ro is! RenderRepaintBoundary) return null;
      final img = await ro.toImage(pixelRatio: 3);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      return bd?.buffer.asUint8List();
    } catch (_) { return null; }
  }

  Future<void> _next() async {
    if (_total == 0) { showAppToast(context, '先选或输入几样食材吧'); return; }
    final name = _name.text.trim().isEmpty ? '我的一餐' : _name.text.trim();
    setState(() => _busy = true);
    final bytes = await _capture();
    if (!mounted) return;
    setState(() => _busy = false);
    if (bytes == null) { showAppToast(context, '图片生成失败，请重试'); return; }
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => SharePostPage(
        imageBytes: bytes,
        foodName: name,
        systems: _systems,
        ingredients: _selected.map((f) => f.id).toList(),
        customIngredients: _custom,
        generated: true,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Stack(children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                child: Row(children: [
                  const BackChevron(),
                  const Spacer(),
                  Text('手动录入食材', style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
                  const Spacer(),
                  const SizedBox(width: 26),
                ]),
              ),
              Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
                Text('给这道菜起个名字', style: AppText.body(13, color: AppColors.pewter)),
                const SizedBox(height: 10),
                Container(
                  height: 44, padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                  child: TextField(
                    controller: _name,
                    maxLength: 20,
                    onChanged: (_) => setState(() {}),
                    style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500),
                    decoration: const InputDecoration(
                        counterText: '', border: InputBorder.none, isCollapsed: true,
                        hintText: '例如 番茄炒蛋、莓果燕麦碗'),
                  ),
                ),
                const SizedBox(height: 18),
                // 预览卡（就是会生成的图片样子）
                Text('配图预览 · 由所选食材自动生成', style: AppText.body(12, color: AppColors.silver)),
                const SizedBox(height: 10),
                AspectRatio(aspectRatio: 360 / 240, child: _dishCard()),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                  child: Row(children: [
                    const Icon(Icons.search, size: 18, color: AppColors.silver),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(
                      decoration: const InputDecoration(
                          border: InputBorder.none, hintText: '搜索食材，或输入库里没有的自己加', isDense: true),
                      style: AppText.body(15, color: AppColors.carbon),
                      onChanged: _search,
                    )),
                  ]),
                ),
                const SizedBox(height: 6),
                // 库外食材：输入了库里没有的“有效”名字时，置顶「添加自定义」
                if (_validFoodName(_query) && !_results.any((f) => f.nameCn == _query)) ...[
                  _customAddRow(_query),
                  const HairLine(),
                ],
                if (_loading)
                  const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
                else if (_results.isEmpty && _query.isEmpty)
                  Padding(padding: const EdgeInsets.only(top: 30),
                      child: Center(child: Text('搜索食材加入这道菜', style: AppText.body(14, color: AppColors.silver))))
                else
                  for (int i = 0; i < _results.length; i++) ...[
                    if (i > 0) const HairLine(),
                    _foodRow(_results[i]),
                  ],
              ])),
              Container(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                decoration: const BoxDecoration(
                    color: Colors.white, border: Border(top: BorderSide(color: AppColors.cloud))),
                child: SafeArea(top: false, child: PrimaryButton(
                  _busy ? '生成中…'
                      : _iconLoading.isNotEmpty ? '图标生成中…'
                          : '下一步 · 分享到饭圈（$_total）',
                  onTap: (_busy || _iconLoading.isNotEmpty) ? null : _next)),
              ),
            ]),
            // 离屏的高清截图卡（固定尺寸、始终绘制），用于生成图片
            Positioned(
              left: 0, top: -3000,
              child: RepaintBoundary(
                key: _cardKey,
                child: SizedBox(width: 360, height: 240, child: _dishCard()),
              ),
            ),
          ]),
        ),
      );

  Widget _foodRow(FoodListItem f) {
    final on = _isSelected(f.id);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggle(f),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Row(children: [
        FoodThumb(size: 44, name: f.nameCn),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.nameCn, style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
          const SizedBox(height: 2),
          Text(f.systemSet.map((s) => s.short).join(' · '),
              style: AppText.body(12, color: AppColors.pewter)),
        ])),
        Icon(on ? Icons.check_circle : Icons.add_circle_outline,
            size: 26, color: on ? AppColors.accent : AppColors.silver),
      ])),
    );
  }

  /// 库外（自定义）食材：把搜索框里输入但库里没有的名字加进去。
  Widget _customAddRow(String name) {
    final added = _customAdded(name);
    final checking = _checking == name;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: checking ? null : () => _toggleCustom(name),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.add, size: 22, color: AppColors.accent),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('添加「$name」', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
          const SizedBox(height: 2),
          Text(checking ? '正在校验是否食材…' : '库里没有 · 作为自定义食材',
              style: AppText.body(12, color: AppColors.pewter)),
        ])),
        checking
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(added ? Icons.check_circle : Icons.add_circle_outline,
                size: 26, color: added ? AppColors.accent : AppColors.silver),
      ])),
    );
  }

  Widget _cardItem(String name, {String? iconKey, bool loading = false}) => SizedBox(
        width: 46,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
                boxShadow: const [BoxShadow(color: Color(0x11000000), blurRadius: 8, offset: Offset(0, 2))]),
            child: Center(child: loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : FoodArt(name: name, iconKey: iconKey, size: 30)),
          ),
          const SizedBox(height: 5),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: AppText.body(10, color: AppColors.graphite)),
        ]),
      );

  /// 菜卡：所选食材图标 + 菜名 + 系统 + 水印，内容整体居中。固定比例，避免被裁切。
  Widget _dishCard() {
    final name = _name.text.trim().isEmpty ? '我的一餐' : _name.text.trim();
    return Container(
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFF6F8FF), Color(0xFFE9F0FF)],
        ),
        borderRadius: BorderRadius.circular(AppRadius.img),
        border: Border.all(color: const Color(0xFFE3EAFF)),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: AppText.body(20, color: AppColors.carbon, w: FontWeight.w600)),
        if (_systems.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center,
              children: [for (final s in _systems) SysChip(s)]),
        ],
        const SizedBox(height: 14),
        Flexible(child: Center(child: _total == 0
            ? Text('选择或输入食材后，这里会生成配图',
                textAlign: TextAlign.center, style: AppText.body(13, color: AppColors.silver))
            : Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, runAlignment: WrapAlignment.center, children: [
                for (final f in _selected) _cardItem(f.nameCn),
                for (final n in _custom)
                  _cardItem(n, iconKey: _customIcon[n], loading: _iconLoading.contains(n)),
              ]))),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(3)),
            child: Text('吃了么', style: AppText.body(9.5, color: Colors.white, w: FontWeight.w700)),
          ),
          const SizedBox(width: 7),
          Text('手动录入 · 5×5×5 防御餐', style: AppText.body(11, color: AppColors.pewter)),
        ]),
      ]),
    );
  }
}
