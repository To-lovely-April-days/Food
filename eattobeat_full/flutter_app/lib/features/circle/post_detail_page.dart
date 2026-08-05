import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import 'circle_widgets.dart';

class PostDetailPage extends StatefulWidget {
  final String postId;
  const PostDetailPage({super.key, required this.postId});
  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  CirclePost? post;
  List<CircleComment> comments = [];
  final _input = TextEditingController();
  bool _sending = false;
  bool _following = false;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { _input.dispose(); super.dispose(); }

  bool _isMe(String id) => id.isNotEmpty && id == ApiClient.instance.userId;

  Future<void> _load() async {
    try {
      final p = await ApiClient.instance.circlePost(widget.postId);
      final c = await ApiClient.instance.circleComments(widget.postId);
      if (mounted) setState(() { post = p; comments = c; _following = p.author.followed; });
    } catch (_) {}
  }

  Future<void> _toggleFollow() async {
    final p = post; if (p == null) return;
    setState(() => _following = !_following);
    try {
      final r = await ApiClient.instance.toggleFollow(p.author.id);
      if (mounted) setState(() => _following = r['followed'] ?? _following);
    } catch (_) {
      if (mounted) setState(() => _following = !_following); // 失败回滚
    }
  }

  Future<void> _deletePost() async {
    final p = post; if (p == null) return;
    final ok = await _confirm('删除动态', '删除后这条动态及其评论、点赞都会被移除，且无法恢复。');
    if (ok != true) return;
    try {
      await ApiClient.instance.deletePost(p.id);
      if (mounted) { showAppToast(context, '已删除'); Navigator.pop(context); }
    } catch (_) {
      if (mounted) showAppToast(context, '删除失败，请稍后再试');
    }
  }

  Future<void> _deleteComment(CircleComment c) async {
    final ok = await _confirm('删除评论', '确定删除这条评论吗？');
    if (ok != true) return;
    try {
      await ApiClient.instance.deleteComment(c.id);
      if (mounted) { setState(() => comments.removeWhere((x) => x.id == c.id)); _load(); }
    } catch (_) {
      if (mounted) showAppToast(context, '删除失败，请稍后再试');
    }
  }

  Future<bool?> _confirm(String title, String body) => showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(title, style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w600)),
          content: Text(body, style: AppText.body(14, color: AppColors.pewter).copyWith(height: 1.6)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
                child: Text('取消', style: AppText.body(15, color: AppColors.pewter))),
            TextButton(onPressed: () => Navigator.pop(ctx, true),
                child: Text('删除', style: AppText.body(15, color: const Color(0xFFE0463D), w: FontWeight.w600))),
          ],
        ),
      );

  Future<void> _like() async {
    final p = post; if (p == null) return;
    setState(() { p.liked = !p.liked; p.likes += p.liked ? 1 : -1; });
    try {
      final r = await ApiClient.instance.toggleLike(p.id);
      if (mounted) setState(() { p.liked = r['liked'] ?? p.liked; p.likes = r['likeCount'] ?? p.likes; });
    } catch (_) {}
  }

  Future<void> _send() async {
    final t = _input.text.trim();
    if (t.isEmpty) return;
    setState(() => _sending = true);
    try {
      final c = await ApiClient.instance.addComment(widget.postId, t);
      if (c != null && mounted) {
        setState(() { comments.insert(0, c); _input.clear(); });
        FocusScope.of(context).unfocus();
      }
    } catch (e) {
      if (mounted) showAppToast(context, '评论失败');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = post;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
            child: Row(children: [
              const BackChevron(),
              const Spacer(),
              Text('动态', style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
              const Spacer(),
              (p != null && _isMe(p.author.id))
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _deletePost,
                      child: const Icon(Icons.delete_outline, size: 22, color: AppColors.pewter))
                  : const SizedBox(width: 26),
            ]),
          ),
          Expanded(child: p == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
                  Row(children: [
                    CircleAvatar2(size: 48, userId: p.author.id, hasAvatar: p.author.hasAvatar),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.author.name, style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
                      const SizedBox(height: 3),
                      Text(p.createdAt, style: AppText.body(12, color: AppColors.silver)),
                    ])),
                    if (!_isMe(p.author.id))
                      GestureDetector(
                        onTap: _toggleFollow,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                          decoration: BoxDecoration(
                              color: _following ? AppColors.ash : AppColors.accent,
                              borderRadius: BorderRadius.circular(AppRadius.r)),
                          child: Text(_following ? '已关注' : '关注',
                              style: AppText.body(13,
                                  color: _following ? AppColors.pewter : Colors.white, w: FontWeight.w500)),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 16),
                  PostImage(postId: p.id, height: 220),
                  const SizedBox(height: 16),
                  if (p.foodName.isNotEmpty)
                    Text(p.foodName, style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w500)),
                  if (p.caption.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(p.caption, style: AppText.body(14.5, color: AppColors.graphite).copyWith(height: 1.65)),
                  ],
                  if (p.systems.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, children: [for (final s in p.systems) SysChip(s)]),
                  ],
                  _scoreDetail(p),
                  const SizedBox(height: 18),
                  Row(children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _like,
                      child: Row(children: [
                        Icon(p.liked ? Icons.favorite : Icons.favorite_border,
                            size: 19, color: p.liked ? const Color(0xFFE0463D) : AppColors.pewter),
                        const SizedBox(width: 6),
                        Text('${p.likes}', style: AppText.body(13.5, color: AppColors.pewter)),
                      ]),
                    ),
                    const SizedBox(width: 24),
                    Row(children: [
                      const Icon(Icons.mode_comment_outlined, size: 19, color: AppColors.pewter),
                      const SizedBox(width: 6),
                      Text('${p.commentCount}', style: AppText.body(13.5, color: AppColors.pewter)),
                    ]),
                  ]),
                  const SizedBox(height: 18),
                  const HairLine(),
                  const SizedBox(height: 16),
                  Text('评论 ${comments.length}', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
                  if (comments.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text('还没有评论，来说点什么吧', style: AppText.body(13, color: AppColors.silver)))
                  else
                    for (final c in comments) _commentRow(c),
                ])),
          _composer(),
        ]),
      ),
    );
  }

  static const _trk = Color(0xFFE0E0E2);
  static const _good = Color(0xFF00B386);

  Widget _scoreDetail(CirclePost p) {
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const AiBadge(),
          const SizedBox(width: 7),
          Text('营养评分 · 基于循证营养库评估', style: AppText.body(12, color: AppColors.pewter)),
        ]),
        const SizedBox(height: 13),
        // 健康指数 + 评级 + 击败
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p.health}', style: AppText.numeral(42, color: AppColors.accent)),
          const SizedBox(width: 12),
          Expanded(child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text.rich(TextSpan(
              style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.5),
              children: [
                const TextSpan(text: '健康指数 / 100\n综合评级 '),
                TextSpan(text: p.grade, style: AppText.body(12, color: AppColors.accent, w: FontWeight.w600)),
                if (p.beat > 0) const TextSpan(text: ' · 击败同类餐 '),
                if (p.beat > 0) TextSpan(text: '${p.beat}%', style: AppText.body(12, color: AppColors.accent, w: FontWeight.w600)),
              ],
            )),
          )),
        ]),
        const SizedBox(height: 15),
        _band(p.grade),
        const SizedBox(height: 20),
        Text('各项评分依据', style: AppText.body(11, color: AppColors.silver)),
        const SizedBox(height: 2),
        for (final m in p.metrics) _metricRow(m),
        if (p.formula.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.only(top: 14),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: _trk))),
            child: Text(p.formula, style: AppText.body(11.5, color: AppColors.pewter).copyWith(height: 1.75)),
          ),
        ],
      ]),
    );
  }

  Widget _band(String grade) {
    const gs = ['差', '中', '良', '优'];
    return Row(children: [
      for (final g in gs) Expanded(child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        padding: const EdgeInsets.symmetric(vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: g == grade ? AppColors.accent : _trk, borderRadius: BorderRadius.circular(5)),
        child: Text(g, style: AppText.body(11.5,
            color: g == grade ? Colors.white : AppColors.silver,
            w: g == grade ? FontWeight.w500 : FontWeight.w400)),
      )),
    ]);
  }

  Widget _metricRow(MetricEvidence m) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: _trk))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(width: 64, child: Text(m.key,
                style: AppText.body(13.5, color: AppColors.carbon, w: FontWeight.w500))),
            const SizedBox(width: 12),
            Expanded(child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: m.pct.clamp(0, 100) / 100, minHeight: 6,
                backgroundColor: _trk,
                valueColor: AlwaysStoppedAnimation(m.good ? _good : AppColors.accent)),
            )),
            const SizedBox(width: 12),
            SizedBox(width: 34, child: Text(m.show, textAlign: TextAlign.right,
                style: AppText.body(14, color: m.good ? _good : AppColors.carbon, w: FontWeight.w600))),
          ]),
          const SizedBox(height: 9),
          Text(m.why, style: AppText.body(12, color: AppColors.pewter).copyWith(height: 1.7)),
        ]),
      );

  Widget _commentRow(CircleComment c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar2(size: 34, userId: c.author.id, hasAvatar: c.author.hasAvatar),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.author.name, style: AppText.body(13, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(c.text, style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.55)),
            const SizedBox(height: 6),
            Text(c.createdAt, style: AppText.body(11.5, color: AppColors.silver)),
          ])),
          if (_isMe(c.author.id))
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _deleteComment(c),
              child: const Padding(
                padding: EdgeInsets.only(left: 8, top: 2),
                child: Icon(Icons.delete_outline, size: 17, color: AppColors.silver)),
            ),
        ]),
      );

  Widget _composer() => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
            color: Colors.white, border: Border(top: BorderSide(color: AppColors.cloud))),
        child: SafeArea(top: false, child: Row(children: [
          Expanded(child: Container(
            height: 44, padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
            child: TextField(
              controller: _input,
              style: AppText.body(14, color: AppColors.carbon),
              decoration: const InputDecoration(
                  border: InputBorder.none, isCollapsed: true, hintText: '写评论…'),
              onSubmitted: (_) => _send(),
            ),
          )),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: _sending ? null : _send,
            child: Text('发送', style: AppText.body(15,
                color: _sending ? AppColors.silver : AppColors.accent, w: FontWeight.w600)),
          ),
        ])),
      );
}
