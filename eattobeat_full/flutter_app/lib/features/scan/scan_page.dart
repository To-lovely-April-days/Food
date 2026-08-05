import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../../widgets/ai_loading.dart';
import '../foods/food_detail_page.dart';
import '../foods/ai_food_detail_page.dart';
import '../circle/share_post_page.dart';

/// 拍照识别：调用系统相机拍照 → 上传后端（百度识别）→ 匹配食物库 → 一键记录。
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});
  @override
  State<ScanPage> createState() => _ScanPageState();
}

enum _Stage { idle, working, done }

class _ScanPageState extends State<ScanPage> {
  final _picker = ImagePicker();
  Uint8List? _photo;
  List<RecognitionCandidate> _results = [];
  _Stage _stage = _Stage.idle;
  String? _error;
  final Set<String> _logged = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _chooseSource());
  }

  /// 进入时让用户选择：拍照 或 从相册选择。
  Future<void> _chooseSource() async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 8),
        _sheetItem(Icons.camera_alt_outlined, '拍照', () => Navigator.pop(ctx, ImageSource.camera)),
        const HairLine(),
        _sheetItem(Icons.photo_library_outlined, '从相册选择', () => Navigator.pop(ctx, ImageSource.gallery)),
        const SizedBox(height: 8),
      ])),
    );
    if (src == null) {
      if (_photo == null && mounted) Navigator.pop(context);
      return;
    }
    _capture(src);
  }

  Widget _sheetItem(IconData ic, String label, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          child: Row(children: [
            Icon(ic, size: 22, color: AppColors.carbon),
            const SizedBox(width: 16),
            Text(label, style: AppText.body(16, color: AppColors.carbon)),
          ]),
        ),
      );

  String _defaultMeal() {
    final h = DateTime.now().hour;
    if (h < 10) return '早餐';
    if (h < 14) return '午餐';
    if (h < 17) return '加餐';
    if (h < 21) return '晚餐';
    return '加餐';
  }

  Future<void> _capture(ImageSource source) async {
    try {
      final x = await _picker.pickImage(source: source, imageQuality: 70, maxWidth: 1280);
      if (x == null) { if (_photo == null && mounted) Navigator.pop(context); return; }
      final bytes = await x.readAsBytes();
      setState(() { _photo = bytes; _stage = _Stage.working; _error = null; _results = []; });
      final res = await ApiClient.instance.recognize(bytes, filename: x.name);
      if (mounted) setState(() { _results = res; _stage = _Stage.done; });
    } catch (e) {
      if (mounted) setState(() {
        _stage = _Stage.done;
        _error = '识别失败：后端可能未配置百度密钥，或网络异常。可改用搜索记录。';
      });
    }
  }

  void _openDetail(RecognitionCandidate c, bool inLib) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => inLib
        ? FoodDetailPage(foodId: c.foodId!)
        : AiFoodDetailPage(name: c.name)));
  }

  /// 分享到饭圈：取首个识别结果作为菜名，库内食物带出其防御系统。
  Future<void> _share() async {
    if (_photo == null || _results.isEmpty) return;
    final top = _results.first;
    final name = top.nameCn ?? top.name;
    // 命中的库内食材 id 作为评分依据来源
    final ids = _results.where((c) => c.foodId != null).map((c) => c.foodId!).toSet().toList();
    List<DefenseSystem> systems = const [];
    if (top.foodId != null) {
      try {
        final f = await ApiClient.instance.food(top.foodId!);
        systems = f.systems.map((t) => t.system).toSet().toList();
      } catch (_) {}
    }
    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => SharePostPage(
            imageBytes: _photo!, foodName: name, systems: systems, ingredients: ids)));
  }

  Future<void> _log(RecognitionCandidate c) async {
    final key = c.foodId ?? 'name:${c.name}';
    try {
      await ApiClient.instance.addLog(
          foodId: c.foodId, name: c.foodId == null ? c.name : null,
          date: todayStr(), time: nowHM(), meal: _defaultMeal());
      if (mounted) {
        setState(() => _logged.add(key));
        showAppToast(context, '已记录「${c.nameCn ?? c.name}」');
      }
    } catch (_) {
      if (mounted) showAppToast(context, '记录失败');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 6),
              Row(children: [
                const BackChevron(),
                const Spacer(),
                Text('拍照识别', style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
                const Spacer(),
                const SizedBox(width: 26),
              ]),
              const SizedBox(height: 12),
              // 识别中用「判图」扫描动画（含照片），完成后展示整张照片
              if (_photo != null && _stage != _Stage.working)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.img),
                  child: Image.memory(_photo!, height: 200, width: double.infinity, fit: BoxFit.cover),
                ),
              const SizedBox(height: 16),
              Expanded(child: _body()),
              if (_photo != null && _stage == _Stage.done && _results.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: PrimaryButton('分享到饭圈', onTap: _share),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Expanded(child: SecondaryButton('重拍', onTap: () => _capture(ImageSource.camera))),
                  const SizedBox(width: 12),
                  Expanded(child: SecondaryButton('从相册选', onTap: () => _capture(ImageSource.gallery))),
                ]),
              ),
            ]),
          ),
        ),
      );

  Widget _libTag() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
            color: AppColors.ash, borderRadius: BorderRadius.circular(4)),
        child: Text('库外', style: AppText.body(10.5, color: AppColors.pewter)),
      );

  Widget _body() {
    if (_stage == _Stage.working) {
      return Center(child: SingleChildScrollView(
        child: _photo != null
            ? ScanLoading(image: _photo!)
            : const Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('识别中…', style: TextStyle(color: AppColors.pewter)),
              ]),
      ));
    }
    if (_stage == _Stage.idle) {
      return Center(child: Text('选择拍照或从相册选择照片', style: AppText.body(14, color: AppColors.silver)));
    }
    // done
    if (_error != null && _results.isEmpty) {
      return Center(child: Text(_error!, textAlign: TextAlign.center,
          style: AppText.body(13.5, color: AppColors.pewter).copyWith(height: 1.6)));
    }
    if (_results.isEmpty) {
      return Center(child: Text('没识别到结果，换个角度/更清晰地重拍。',
          textAlign: TextAlign.center,
          style: AppText.body(13.5, color: AppColors.pewter).copyWith(height: 1.6)));
    }
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, __) => const HairLine(),
      itemBuilder: (_, i) {
        final c = _results[i];
        final inLib = c.foodId != null;
        final key = c.foodId ?? 'name:${c.name}';
        final done = _logged.contains(key);
        return Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Row(children: [
          Expanded(child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openDetail(c, inLib),
            child: Row(children: [
              FoodThumb(size: 44, name: inLib ? (c.nameCn ?? c.name) : c.name),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(inLib ? (c.nameCn ?? c.name) : c.name,
                      style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500))),
                  if (!inLib) Padding(padding: const EdgeInsets.only(left: 8),
                      child: _libTag()),
                ]),
                const SizedBox(height: 2),
                Text(inLib ? '匹配度 ${(c.score * 100).round()}%' : '匹配度 ${(c.score * 100).round()}% · 点按看 AI 介绍',
                    style: AppText.body(12, color: AppColors.silver)),
              ])),
            ]),
          )),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: done ? null : () => _log(c),
            child: Icon(done ? Icons.check_circle : Icons.add_circle_outline,
                size: 26, color: AppColors.accent),
          ),
        ]));
      },
    );
  }
}
