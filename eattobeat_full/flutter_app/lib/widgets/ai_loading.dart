import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/theme.dart';

const _trk = Color(0xFFE6E6E8);

/// 判图 · AI 读这盘菜：扫描当前菜照片 + 健康指数递增 + 逐个点亮防御系统。
/// 用于拍照识别等待期（调用较慢的视觉大模型时）。循环播放直到父级移除本组件。
class ScanLoading extends StatefulWidget {
  final Uint8List image;
  const ScanLoading({super.key, required this.image});
  @override
  State<ScanLoading> createState() => _ScanLoadingState();
}

class _ScanLoadingState extends State<ScanLoading> with SingleTickerProviderStateMixin {
  late final AnimationController _scan =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  Timer? _t;
  double _p = 0; // 0..100 循环
  static const _steps = ['看看这是什么…', '拆解食材中…', '比对循证营养库…', '点亮防御系统…', '打分中…'];
  static const _dotAt = [16.0, 34, 52, 70, 88];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 28), (_) {
      if (!mounted) return;
      setState(() { _p += 1.4; if (_p >= 100) _p = 0; });
    });
  }

  @override
  void dispose() { _t?.cancel(); _scan.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final sysColors = DefenseSystem.values.map((s) => s.color).toList();
    final n = (_p / 100 * 92).round();
    final si = (_p / 20).floor().clamp(0, _steps.length - 1);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      // 扫描窗：显示当前这道菜的照片 + 扫描线
      SizedBox(width: 150, height: 150, child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(children: [
          Positioned.fill(child: Image.memory(widget.image, fit: BoxFit.cover, gaplessPlayback: true)),
          AnimatedBuilder(animation: _scan, builder: (_, __) {
            final y = _scan.value * 150 - 6;
            return Stack(children: [
              Positioned(top: y, left: 0, right: 0,
                  child: Container(height: 40, color: AppColors.accent.withOpacity(0.10))),
              Positioned(top: y, left: 0, right: 0,
                  child: Container(height: 2, color: AppColors.accent)),
            ]);
          }),
        ]),
      )),
      const SizedBox(height: 24),
      Text('$n', style: AppText.numeral(56, color: AppColors.accent)),
      const SizedBox(height: 6),
      Text('健康指数评估中', style: AppText.body(12, color: AppColors.pewter)),
      const SizedBox(height: 20),
      Row(mainAxisSize: MainAxisSize.min, children: [
        for (int i = 0; i < 5; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 11, height: 11,
            decoration: BoxDecoration(shape: BoxShape.circle,
                color: _p >= _dotAt[i] ? sysColors[i] : _trk),
          ),
        ],
      ]),
      const SizedBox(height: 22),
      SizedBox(height: 20, child: Text(_steps[si],
          style: AppText.body(14, color: AppColors.graphite, w: FontWeight.w500))),
      const SizedBox(height: 16),
      SizedBox(width: 200, child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(value: _p / 100, minHeight: 5,
            backgroundColor: _trk, valueColor: const AlwaysStoppedAnimation(AppColors.accent)),
      )),
    ]);
  }
}

/// 发布 · 送进饭圈：环形进度 + 中间这道菜的照片卡。用于发帖等待期。
class PublishLoading extends StatefulWidget {
  final Uint8List image;
  final String foodName;
  const PublishLoading({super.key, required this.image, required this.foodName});
  @override
  State<PublishLoading> createState() => _PublishLoadingState();
}

class _PublishLoadingState extends State<PublishLoading> {
  Timer? _t;
  double _p = 0;
  static const _steps = ['打包这一餐…', '生成评分卡…', '送进饭圈…'];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 26), (_) {
      if (!mounted) return;
      setState(() { _p += 1.5; if (_p >= 100) _p = 0; });
    });
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final si = (_p / 34).floor().clamp(0, _steps.length - 1);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(width: 180, height: 180, child: Stack(alignment: Alignment.center, children: [
        SizedBox(width: 180, height: 180, child: CircularProgressIndicator(
            value: _p / 100, strokeWidth: 4, backgroundColor: _trk,
            valueColor: const AlwaysStoppedAnimation(AppColors.accent))),
        Container(
          width: 120, padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(borderRadius: BorderRadius.circular(10),
                child: Image.memory(widget.image, width: 56, height: 56, fit: BoxFit.cover, gaplessPlayback: true)),
            const SizedBox(height: 8),
            Text(widget.foodName, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.body(12, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 4),
            Text('AI 评分中', style: AppText.body(11, color: AppColors.accent, w: FontWeight.w600)),
          ]),
        ),
      ])),
      const SizedBox(height: 34),
      SizedBox(height: 20, child: Text(_steps[si],
          style: AppText.body(14, color: AppColors.graphite, w: FontWeight.w500))),
      const SizedBox(height: 16),
      SizedBox(width: 200, child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(value: _p / 100, minHeight: 5,
            backgroundColor: _trk, valueColor: const AlwaysStoppedAnimation(AppColors.accent)),
      )),
    ]);
  }
}

bool _pubShown = false;

/// 发帖等待：全屏遮罩上显示「发布 · 送进饭圈」动画。
void showPublishLoading(BuildContext context, Uint8List image, String foodName) {
  if (_pubShown) return;
  _pubShown = true;
  showDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withOpacity(0.28),
    useRootNavigator: true,
    builder: (_) => Center(child: Material(
      color: Colors.transparent,
      child: Container(
        width: 320, padding: const EdgeInsets.symmetric(vertical: 40),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
        child: PublishLoading(image: image, foodName: foodName),
      ),
    )),
  );
}

void hidePublishLoading(BuildContext context) {
  if (!_pubShown) return;
  _pubShown = false;
  Navigator.of(context, rootNavigator: true).pop();
}
