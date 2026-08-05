import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../../widgets/ai_loading.dart';
import '../../widgets/emotion_overlay.dart';
import 'circle_widgets.dart';
import 'post_detail_page.dart';

/// 分享到饭圈：识别完成后进入，编辑文案/话题并发布。AI 在发布后自动评分。
class SharePostPage extends StatefulWidget {
  final Uint8List imageBytes;
  final String foodName;
  final List<DefenseSystem> systems;
  final List<String> ingredients;
  final List<String> customIngredients; // 库外（手输）食材名
  final bool generated; // 配图为手动录入自动生成（后端跳过判图）
  const SharePostPage({super.key, required this.imageBytes, required this.foodName,
      this.systems = const [], this.ingredients = const [], this.customIngredients = const [],
      this.generated = false});
  @override
  State<SharePostPage> createState() => _SharePostPageState();
}

class _SharePostPageState extends State<SharePostPage> {
  final _cap = TextEditingController();
  late final _name = TextEditingController(text: widget.foodName);
  String? _topic;
  bool _busy = false;
  static const _topics = ['今日防御打卡', '高分一餐', '血管养护餐', '抗糖一餐', '控炎食谱'];

  @override
  void dispose() { _cap.dispose(); _name.dispose(); super.dispose(); }

  Future<void> _publish() async {
    final name = _name.text.trim();
    if (name.isEmpty) { showAppToast(context, '请给这道菜起个名字'); return; }
    setState(() => _busy = true);
    showPublishLoading(context, widget.imageBytes, name);
    try {
      final post = await ApiClient.instance.createPost(
        imageBytes: widget.imageBytes,
        foodName: name,
        caption: _cap.text.trim(),
        systems: widget.systems,
        ingredients: widget.ingredients,
        customIngredients: widget.customIngredients,
        topic: _topic,
        generated: widget.generated,
      );
      if (!mounted) return;
      hidePublishLoading(context);
      // 根据 AI 健康分弹 3 秒全屏反馈：≥50 开心蹦跳，<50 悲伤抽泣
      await showEmotionOverlay(context, happy: post.health >= 50);
      if (!mounted) return;
      await _askSyncToToday(post, name);
      if (!mounted) return;
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => PostDetailPage(postId: post.id)));
    } catch (e) {
      if (mounted) {
        hidePublishLoading(context);
        showAppToast(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _defaultMeal() {
    final h = DateTime.now().hour;
    if (h < 10) return '早餐';
    if (h < 14) return '午餐';
    if (h < 17) return '加餐';
    if (h < 21) return '晚餐';
    return '加餐';
  }

  /// 发布成功后询问是否把这道菜同步为今日打卡。
  Future<void> _askSyncToToday(CirclePost post, String name) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('同步到今日打卡', style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w600)),
        content: Text('已发布到饭圈。要把「$name」同时记入今日打卡吗？它会带上评分与命中的防御系统。',
            style: AppText.body(14, color: AppColors.pewter).copyWith(height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text('暂不', style: AppText.body(15, color: AppColors.pewter))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('同步', style: AppText.body(15, color: AppColors.accent, w: FontWeight.w600))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ApiClient.instance.savePostToToday(post.id,
          date: todayStr(), time: nowHM(), meal: _defaultMeal());
      if (mounted) showAppToast(context, '已同步到今日打卡');
    } catch (_) {
      if (mounted) showAppToast(context, '同步失败，可稍后在今日页手动记录');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
              child: Row(children: [
                const BackChevron(),
                const Spacer(),
                Text('分享到饭圈', style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
                const Spacer(),
                const SizedBox(width: 26),
              ]),
            ),
            Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.img),
                child: Image.memory(widget.imageBytes, height: 200, width: double.infinity, fit: BoxFit.cover),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _cap,
                maxLines: 4, maxLength: 300,
                style: AppText.body(15, color: AppColors.carbon).copyWith(height: 1.6),
                decoration: const InputDecoration(
                    border: InputBorder.none, hintText: '说说这道菜好在哪、怎么做的…'),
              ),
              const HairLine(),
              const SizedBox(height: 16),
              Text('这道菜叫什么', style: AppText.body(13, color: AppColors.pewter)),
              const SizedBox(height: 10),
              Container(
                height: 44, padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                child: TextField(
                  controller: _name,
                  maxLength: 20,
                  style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500),
                  decoration: const InputDecoration(
                      counterText: '', border: InputBorder.none, isCollapsed: true,
                      hintText: '例如 番茄炒蛋、蓝莓燕麦碗'),
                ),
              ),
              if (widget.systems.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final s in widget.systems) SysChip(s)]),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(3)),
                    child: Text('AI', style: AppText.body(9.5, color: Colors.white, w: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text('发布后 AI 会自动给这道菜评分（健康/抗炎/抗氧化/升糖），随帖展示。',
                      style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.5))),
                ]),
              ),
              const SizedBox(height: 20),
              Text('话题', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
              const SizedBox(height: 11),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final t in _topics)
                  GestureDetector(
                    onTap: () => setState(() => _topic = _topic == t ? null : t),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: _topic == t ? AppColors.accent : AppColors.ash,
                        borderRadius: BorderRadius.circular(AppRadius.r)),
                      child: Text('#$t', style: AppText.body(13,
                          color: _topic == t ? Colors.white : AppColors.graphite)),
                    ),
                  ),
              ]),
            ])),
            Container(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
              decoration: const BoxDecoration(
                  color: Colors.white, border: Border(top: BorderSide(color: AppColors.cloud))),
              child: SafeArea(top: false, child: PrimaryButton(
                _busy ? '发布中…' : '发布到饭圈', onTap: _busy ? null : _publish)),
            ),
          ]),
        ),
      );
}
