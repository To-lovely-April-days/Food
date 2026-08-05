import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../services/notification_controller.dart';
import '../../i18n/l10n.dart';
import 'circle_widgets.dart';
import 'post_detail_page.dart';

/// 消息中心：饭圈互动通知（评论 / 赞和收藏 / 关注）。
/// 进入即全部已读；点评论/赞 → 落到该帖详情。
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const _filters = [
    ('all', '全部', 'All'),
    ('comment', '评论', 'Comments'),
    ('like', '赞和收藏', 'Likes'),
    ('follow', '关注', 'Follows'),
  ];
  int _fi = 0;
  List<AppNotification> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    // 打开消息中心即视为已读
    NotificationController.instance.markAllRead();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final list = await ApiClient.instance.notifications(filter: _filters[_fi].$1);
      if (mounted) setState(() { _items = list; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _items = []; _loading = false; });
    }
  }

  void _pick(int i) { if (i == _fi) return; setState(() => _fi = i); _load(); }

  Future<void> _open(AppNotification n) async {
    if (!n.read) NotificationController.instance.markRead(n.id);
    if (n.postId != null && n.postId!.isNotEmpty) {
      await Navigator.push(context, MaterialPageRoute(
          builder: (_) => PostDetailPage(postId: n.postId!)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // 顶栏
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
              child: Row(children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: AppColors.carbon)),
                Expanded(child: Text(tr('消息', 'Messages'),
                    style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w600))),
                GestureDetector(
                  onTap: () { NotificationController.instance.markAllRead(); _load(); },
                  child: Text(tr('全部已读', 'Mark all read'),
                      style: AppText.body(13.5, color: AppColors.accent, w: FontWeight.w500)),
                ),
              ]),
            ),
            // 过滤 tab
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 2),
              child: Row(children: [
                for (int i = 0; i < _filters.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pick(i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 22),
                      padding: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(
                          color: _fi == i ? AppColors.accent : Colors.transparent, width: 2))),
                      child: Text(tr(_filters[i].$2, _filters[i].$3), style: AppText.body(15,
                          color: _fi == i ? AppColors.carbon : AppColors.pewter,
                          w: _fi == i ? FontWeight.w600 : FontWeight.w400)),
                    ),
                  ),
              ]),
            ),
            const HairLine(),
            Expanded(child: _body()),
          ]),
        ),
      );

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.only(top: 96),
            child: Center(child: Text(tr('还没有新消息', 'No messages yet'),
                style: AppText.body(13, color: AppColors.silver))),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const HairLine(),
        itemBuilder: (_, i) => _row(_items[i]),
      ),
    );
  }

  Widget _row(AppNotification n) {
    final isFollow = n.kind == 'follow';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(n),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 0, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 未读点
          SizedBox(width: 13, child: !n.read
              ? Padding(padding: const EdgeInsets.only(top: 8),
                  child: Container(width: 7, height: 7, decoration: const BoxDecoration(
                      color: AppColors.accent, shape: BoxShape.circle)))
              : const SizedBox()),
          CircleAvatar2(size: 40, userId: n.actorId, hasAvatar: n.actorHasAvatar),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RichText(text: TextSpan(children: [
              TextSpan(text: n.actorName, style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
              const TextSpan(text: '  '),
              TextSpan(text: n.action, style: AppText.body(14, color: AppColors.pewter)),
            ])),
            if (n.kind == 'comment' && (n.text ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('「${n.text}」', style: AppText.body(13, color: AppColors.graphite).copyWith(height: 1.5),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 6),
            Text(n.createdAt, style: AppText.body(11.5, color: AppColors.silver)),
          ])),
          const SizedBox(width: 11),
          if (!isFollow && n.postId != null && n.postHasImage)
            _thumb(n.postId!)
          else if (isFollow)
            const Icon(Icons.chevron_right, size: 22, color: AppColors.pale),
        ]),
      ),
    );
  }

  Widget _thumb(String postId) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          ApiClient.instance.circleImageUrl(postId),
          width: 48, height: 48, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(width: 48, height: 48, color: AppColors.ash,
              child: const Icon(Icons.restaurant, size: 20, color: AppColors.pale)),
        ),
      );
}
