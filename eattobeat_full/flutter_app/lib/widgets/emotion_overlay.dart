import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 分享到饭圈后，根据分数弹一个 3 秒全屏反馈动画：
/// 分数≥50 → 开心豆丁蹦跳撒星星；<50 → 悲伤豆丁抽泣流泪。
Future<void> showEmotionOverlay(BuildContext context, {required bool happy}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'emotion',
    barrierColor: Colors.white,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    pageBuilder: (_, __, ___) => _EmotionScreen(happy: happy),
  );
}

class _EmotionScreen extends StatefulWidget {
  final bool happy;
  const _EmotionScreen({required this.happy});
  @override
  State<_EmotionScreen> createState() => _EmotionScreenState();
}

class _EmotionScreenState extends State<_EmotionScreen> with SingleTickerProviderStateMixin {
  static const _blue = Color(0xFF3E6AE1);
  late final AnimationController _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.happy ? 920 : 500))
    ..repeat();
  Timer? _close;

  @override
  void initState() {
    super.initState();
    // 3 秒后自动关闭
    _close = Timer(const Duration(seconds: 3), () {
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() { _close?.cancel(); _c.dispose(); super.dispose(); }

  // 关键帧线性插值：找到 t 所在区间并插值
  double _kf(double t, List<double> stops, List<double> vals) {
    for (var i = 0; i < stops.length - 1; i++) {
      if (t <= stops[i + 1]) {
        final f = (t - stops[i]) / (stops[i + 1] - stops[i]);
        return vals[i] + (vals[i + 1] - vals[i]) * f;
      }
    }
    return vals.last;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: SizedBox.expand(
        child: Stack(alignment: Alignment.center, children: [
          // 角色
          Align(
            alignment: const Alignment(0, -0.12),
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => widget.happy ? _happyBean() : _sadBean(),
            ),
          ),
          // 粒子
          if (widget.happy) ..._stars() else ..._tears(),
        ]),
      ),
    );
  }

  // 开心：蹦跳 + 挤压拉伸（原点在底部）
  Widget _happyBean() {
    final t = _c.value;
    const stops = [0.0, 0.16, 0.46, 0.62, 0.80, 1.0];
    final dy = _kf(t, stops, const [0, 0, -58, -40, 0, 0]);
    final sx = _kf(t, stops, const [1, 1.12, 0.94, 1, 1.10, 1]);
    final sy = _kf(t, stops, const [1, 0.86, 1.08, 1, 0.88, 1]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Transform.translate(
        offset: Offset(0, dy),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(sx, sy, 1),
          child: SvgPicture.asset('assets/brand/bean_happy.svg', width: 168, height: 168),
        ),
      ),
      const SizedBox(height: 6),
      // 影子随蹦跳变形
      Transform.scale(
        scaleX: _kf(t, stops, const [1, 1, 0.55, 0.7, 1.05, 1]),
        child: Container(width: 86, height: 15,
            decoration: BoxDecoration(
                color: Colors.black.withOpacity(_kf(t, stops, const [0.16, 0.16, 0.08, 0.1, 0.17, 0.16])),
                borderRadius: BorderRadius.circular(20))),
      ),
    ]);
  }

  // 悲伤：轻微摇摆抽泣
  Widget _sadBean() {
    final t = _c.value;
    const stops = [0.0, 0.25, 0.5, 0.75, 1.0];
    final rot = _kf(t, stops, const [-2, 2, -1.5, 2, -2]) * 3.14159 / 180;
    final dy = _kf(t, stops, const [0, -2, 0, -2, 0]);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Transform.translate(
        offset: Offset(0, dy),
        child: Transform.rotate(
          angle: rot,
          alignment: Alignment.bottomCenter,
          child: SvgPicture.asset('assets/brand/bean_sad.svg', width: 168, height: 168),
        ),
      ),
      const SizedBox(height: 6),
      Container(width: 86, height: 15,
          decoration: BoxDecoration(color: Colors.black.withOpacity(0.14),
              borderRadius: BorderRadius.circular(20))),
    ]);
  }

  List<Widget> _stars() {
    // 角色周围若干闪烁的星星
    const spots = [
      Alignment(-0.55, -0.45), Alignment(0.55, -0.5), Alignment(-0.35, -0.62),
      Alignment(0.4, -0.28), Alignment(-0.62, -0.2), Alignment(0.62, -0.35),
      Alignment(0.0, -0.7),
    ];
    return [
      for (var i = 0; i < spots.length; i++)
        Align(alignment: spots[i], child: _Twinkle(controller: _c, phase: i / spots.length,
            color: i % 4 == 0 ? const Color(0xFF1989FA) : _blue, size: 15.0 + (i % 3) * 6)),
    ];
  }

  List<Widget> _tears() {
    // 双眼位置滴落的眼泪
    return [
      _TearDrip(controller: _c, x: -0.11, color: _blue, phase: 0.0),
      _TearDrip(controller: _c, x: 0.11, color: _blue, phase: 0.5),
      _TearDrip(controller: _c, x: -0.11, color: const Color(0xFF1989FA), phase: 0.3),
      _TearDrip(controller: _c, x: 0.11, color: _blue, phase: 0.8),
    ];
  }
}

/// 闪烁的星星（缩放 + 淡入淡出 + 轻微旋转，循环）。
class _Twinkle extends StatelessWidget {
  final AnimationController controller;
  final double phase, size;
  final Color color;
  const _Twinkle({required this.controller, required this.phase, required this.color, required this.size});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, __) {
          final t = (controller.value + phase) % 1.0;
          final o = (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0); // 0→1→0
          return Opacity(
            opacity: o,
            child: Transform.rotate(
              angle: t * 1.2,
              child: Transform.scale(
                scale: 0.4 + o * 0.8,
                child: Icon(Icons.star_rounded, color: color, size: size),
              ),
            ),
          );
        },
      );
}

/// 一滴不断滑落的眼泪（从眼睛向下落，循环）。
class _TearDrip extends StatelessWidget {
  final AnimationController controller;
  final double x, phase;
  final Color color;
  const _TearDrip({required this.controller, required this.x, required this.color, required this.phase});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, __) {
          final t = (controller.value + phase) % 1.0;
          // 眼睛约在角色偏上（y≈-0.34），向下滑落约到 y≈0.32
          final y = -0.34 + t * 0.66;
          final o = t < 0.15 ? t / 0.15 : (1 - t).clamp(0.0, 1.0);
          return Align(
            alignment: Alignment(x, y),
            child: Opacity(
              opacity: o,
              child: Transform.rotate(
                angle: 0.785398, // 45°
                child: Container(
                  width: 11, height: 15,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.zero,
                      topRight: Radius.circular(8),
                      bottomLeft: Radius.circular(8),
                      bottomRight: Radius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}
