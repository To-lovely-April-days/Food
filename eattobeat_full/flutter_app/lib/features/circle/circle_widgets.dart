import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';

/// 饭圈头像：有头像则读取该用户的真实头像，否则剪影占位。
class CircleAvatar2 extends StatelessWidget {
  final double size;
  final String? userId;
  final bool hasAvatar;
  const CircleAvatar2({super.key, this.size = 40, this.userId, this.hasAvatar = false});

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(Icons.person, size: size * 0.62, color: AppColors.pale);
    return Container(
      width: size, height: size,
      decoration: const BoxDecoration(color: AppColors.ash, shape: BoxShape.circle),
      clipBehavior: Clip.antiAlias,
      child: (hasAvatar && userId != null && userId!.isNotEmpty)
          ? Image.network(
              ApiClient.instance.userAvatarUrl(userId!),
              width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true,
              errorBuilder: (_, __, ___) => placeholder,
            )
          : placeholder,
    );
  }
}

/// 系统小标签（彩点 + 短名）。
class SysChip extends StatelessWidget {
  final DefenseSystem system;
  const SysChip(this.system, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(5)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: system.color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(system.short, style: AppText.body(11.5, color: AppColors.graphite)),
        ]),
      );
}

/// 评级胶囊（优=蓝；良/中/差=灰）。
class GradePill extends StatelessWidget {
  final String grade;
  const GradePill(this.grade, {super.key});
  @override
  Widget build(BuildContext context) {
    final hot = grade == '优';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: hot ? const Color(0x143E6AE1) : const Color(0xFFE6E6E8),
        borderRadius: BorderRadius.circular(4)),
      child: Text(grade, style: AppText.body(11,
          color: hot ? AppColors.accent : AppColors.graphite, w: FontWeight.w600)),
    );
  }
}

class AiBadge extends StatelessWidget {
  const AiBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(3)),
        child: Text('AI', style: AppText.body(9.5, color: Colors.white, w: FontWeight.w700)),
      );
}

/// AI 评分读数条（信息流用，仪表式一行）。
class AiScoreRow extends StatelessWidget {
  final CirclePost post;
  const AiScoreRow(this.post, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 13),
        padding: const EdgeInsets.only(top: 12),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.cloud))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const AiBadge(),
            const SizedBox(width: 7),
            Expanded(child: Text('营养评分', style: AppText.body(11.5, color: AppColors.pewter))),
            GradePill(post.grade),
          ]),
          const SizedBox(height: 11),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            _metric('${post.health}', '健康', AppColors.accent, lead: true),
            Container(width: 1, height: 17, color: AppColors.cloud, margin: const EdgeInsets.symmetric(horizontal: 13)),
            _metric('${post.antiInflam}', '抗炎', AppColors.carbon),
            const SizedBox(width: 15),
            _metric('${post.antiOxidant}', '抗氧化', AppColors.carbon),
            const SizedBox(width: 15),
            _metric(post.glycemic, '升糖', post.glycemic == '低' ? const Color(0xFF00B386) : AppColors.pewter),
          ]),
        ]),
      );

  Widget _metric(String v, String k, Color c, {bool lead = false}) =>
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(v, style: AppText.numeral(lead ? 21 : 18, color: c)),
        const SizedBox(width: 5),
        Text(k, style: AppText.body(11, color: AppColors.pewter)),
      ]);
}

/// 帖子图片（网络加载，失败兜底）。
class PostImage extends StatelessWidget {
  final String postId;
  final double height;
  const PostImage({super.key, required this.postId, this.height = 206});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.img),
        child: Image.network(
          ApiClient.instance.circleImageUrl(postId),
          height: height, width: double.infinity, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            height: height, color: AppColors.ash,
            child: const Icon(Icons.restaurant, size: 40, color: AppColors.pale)),
          loadingBuilder: (c, child, p) => p == null ? child : Container(
            height: height, color: AppColors.ash,
            child: const Center(child: CircularProgressIndicator(strokeWidth: 2))),
        ),
      );
}

/// 信息流里的一张帖子卡。
class PostCard extends StatefulWidget {
  final CirclePost post;
  final VoidCallback onOpen;
  const PostCard({super.key, required this.post, required this.onOpen});
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late CirclePost p = widget.post;
  late bool _following = widget.post.author.followed;

  Future<void> _like() async {
    setState(() { p.liked = !p.liked; p.likes += p.liked ? 1 : -1; });
    try {
      final r = await ApiClient.instance.toggleLike(p.id);
      if (mounted) setState(() { p.liked = r['liked'] ?? p.liked; p.likes = r['likeCount'] ?? p.likes; });
    } catch (_) {}
  }

  Future<void> _toggleFollow() async {
    setState(() => _following = !_following);
    try {
      final r = await ApiClient.instance.toggleFollow(p.author.id);
      if (mounted) setState(() => _following = r['followed'] ?? _following);
    } catch (_) {
      if (mounted) setState(() => _following = !_following);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMe = p.author.id.isNotEmpty && p.author.id == ApiClient.instance.userId;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar2(userId: p.author.id, hasAvatar: p.author.hasAvatar),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.author.name, style: AppText.body(14.5, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(p.createdAt, style: AppText.body(11.5, color: AppColors.silver)),
          ])),
          if (!isMe)
            GestureDetector(
              onTap: _toggleFollow,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                    color: _following ? AppColors.ash : AppColors.accent,
                    borderRadius: BorderRadius.circular(AppRadius.r)),
                child: Text(_following ? '已关注' : '关注',
                    style: AppText.body(12.5,
                        color: _following ? AppColors.pewter : Colors.white, w: FontWeight.w500)),
              ),
            ),
        ]),
        const SizedBox(height: 13),
        GestureDetector(onTap: widget.onOpen, child: PostImage(postId: p.id)),
        if (p.foodName.isNotEmpty || p.systems.isNotEmpty) ...[
          const SizedBox(height: 13),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (p.foodName.isNotEmpty)
              Text(p.foodName, style: AppText.body(15.5, color: AppColors.carbon, w: FontWeight.w500)),
            for (final s in p.systems) SysChip(s),
          ]),
        ],
        AiScoreRow(p),
        if (p.caption.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(p.caption, style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.6)),
        ],
        if (p.topic != null && p.topic!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('#${p.topic!.replaceAll('#', '')}', style: AppText.body(12.5, color: AppColors.accent, w: FontWeight.w500)),
        ],
        const SizedBox(height: 14),
        Row(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _like,
            child: Row(children: [
              Icon(p.liked ? Icons.favorite : Icons.favorite_border,
                  size: 18, color: p.liked ? const Color(0xFFE0463D) : AppColors.pewter),
              const SizedBox(width: 6),
              Text('${p.likes}', style: AppText.body(13, color: AppColors.pewter)),
            ]),
          ),
          const SizedBox(width: 24),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onOpen,
            child: Row(children: [
              const Icon(Icons.mode_comment_outlined, size: 18, color: AppColors.pewter),
              const SizedBox(width: 6),
              Text('${p.commentCount}', style: AppText.body(13, color: AppColors.pewter)),
            ]),
          ),
        ]),
      ]);
  }
}
