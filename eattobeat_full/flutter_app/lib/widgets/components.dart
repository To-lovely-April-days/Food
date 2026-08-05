import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/theme.dart';
import 'food_art.dart';

/// 主按钮（电光蓝底白字）
class PrimaryButton extends StatelessWidget {
  final String title;
  final VoidCallback? onTap;
  const PrimaryButton(this.title, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity, height: 46,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            backgroundColor: AppColors.accent, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.r)),
          ),
          child: Text(title, style: AppText.body(15, color: Colors.white, w: FontWeight.w500)),
        ),
      );
}

/// 次按钮（ash 底深字）
class SecondaryButton extends StatelessWidget {
  final String title;
  final VoidCallback? onTap;
  const SecondaryButton(this.title, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity, height: 46,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            backgroundColor: AppColors.ash, foregroundColor: AppColors.carbon,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.r)),
          ),
          child: Text(title, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
        ),
      );
}

/// 进度环（系统覆盖）
class RingView extends StatelessWidget {
  final DefenseSystem system;
  final bool filled;
  final double size;
  const RingView(this.system, this.filled, {super.key, this.size = 50});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size, height: size,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(
            width: size, height: size,
            child: CircularProgressIndicator(
              value: 1, strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation(filled ? AppColors.accent : AppColors.cloud),
              backgroundColor: AppColors.cloud,
            ),
          ),
          SystemArt(system, size: size * 0.5, dim: !filled),
        ]),
      );
}

/// 今日页系统圆：彩色 tint 圆底 + 系统插画；未覆盖=ash 底 + 变暗图标。
class SystemCircle extends StatelessWidget {
  final DefenseSystem system;
  final bool covered;
  final double size;
  const SystemCircle(this.system, this.covered, {super.key, this.size = 48});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: covered ? system.color.withValues(alpha: 0.12) : AppColors.ash,
        ),
        child: Center(child: SystemArt(system, size: size * 0.62, dim: !covered)),
      );
}

/// 系统圆点（食物作用的系统）
class SysDots extends StatelessWidget {
  final List<DefenseSystem> systems;
  const SysDots(this.systems, {super.key});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final _ in systems)
            Container(width: 5, height: 5, margin: const EdgeInsets.only(left: 5),
                decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle)),
        ],
      );
}

/// 食物缩略图：自然色手绘矢量图标（食物本色），无灰底、放大。
class FoodThumb extends StatelessWidget {
  final double size;
  final String name;
  const FoodThumb({super.key, this.size = 44, this.name = ''});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size, height: size,
        child: Center(child: FoodArt(name: name, size: size)),
      );
}

/// ash 胶囊标签；蓝色为系统标签
class FTag extends StatelessWidget {
  final String text;
  final bool blue;
  final IconData? icon;
  const FTag(this.text, {super.key, this.blue = false, this.icon});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 12, color: blue ? AppColors.accent : AppColors.graphite), const SizedBox(width: 6)],
          Text(text, style: AppText.body(13, color: blue ? AppColors.accent : AppColors.graphite)),
        ]),
      );
}

/// 多选项（问卷）
class PickRow extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;
  const PickRow(this.title, this.selected, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 50, padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : AppColors.ash,
            borderRadius: BorderRadius.circular(AppRadius.r),
          ),
          child: Row(children: [
            Text(title, style: AppText.body(15, color: selected ? Colors.white : AppColors.carbon)),
            const Spacer(),
            if (selected) const Icon(Icons.check, size: 16, color: Colors.white),
          ]),
        ),
      );
}

class HairLine extends StatelessWidget {
  const HairLine({super.key});
  @override
  Widget build(BuildContext context) => Container(height: 1, color: AppColors.cloud);
}

/// 左对齐返回箭头。放进 ListView/Column 也始终靠左（裸 Icon 会被拉宽后字形居中）。
class BackChevron extends StatelessWidget {
  final VoidCallback? onTap;
  const BackChevron({super.key, this.onTap});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap ?? () => Navigator.pop(context),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Icon(Icons.chevron_left, size: 26, color: AppColors.carbon),
          ),
        ),
      );
}

/// 单选项（风险评估 .opt）：ash 底；选中=电光蓝底白字 + 勾。
class OptRow extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const OptRow(this.label, this.selected, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : AppColors.ash,
            borderRadius: BorderRadius.circular(AppRadius.r),
          ),
          child: Row(children: [
            Expanded(child: Text(label,
                style: TextStyle(fontSize: 14.5, height: 1.4,
                    color: selected ? Colors.white : AppColors.carbon))),
            const SizedBox(width: 12),
            if (selected) const Icon(Icons.check, size: 18, color: Colors.white),
          ]),
        ),
      );
}

/// 顶部进度条（返回箭头 + 进度 + 计数），风险评估各题用。
class StepBar extends StatelessWidget {
  final double progress; // 0..1
  final String counter;
  final VoidCallback? onBack;
  const StepBar({super.key, required this.progress, required this.counter, this.onBack});
  @override
  Widget build(BuildContext context) => Row(children: [
        GestureDetector(
          onTap: onBack,
          child: const Icon(Icons.chevron_left, size: 24, color: AppColors.carbon)),
        const SizedBox(width: 16),
        Expanded(child: Stack(children: [
          Container(height: 2, color: AppColors.cloud),
          FractionallySizedBox(widthFactor: progress.clamp(0.0, 1.0),
              child: Container(height: 2, color: AppColors.accent)),
        ])),
        const SizedBox(width: 16),
        Text(counter, style: AppText.body(13, color: AppColors.pewter)),
      ]);
}
