import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../services/notification_controller.dart';
import '../../i18n/l10n.dart';
import 'post_detail_page.dart';
import 'circle_widgets.dart';
import 'circle_tabs.dart';
import 'notifications_page.dart';

/// 饭圈信息流：推荐 / 高分榜 / 关注 / 我的。可左右滑动切换。
class CirclePage extends StatefulWidget {
  const CirclePage({super.key});
  @override
  State<CirclePage> createState() => CirclePageState();
}

class CirclePageState extends State<CirclePage> {
  static const _tabs = [
    ('recommend', '推荐'), ('top', '高分榜'), ('following', '关注'), ('mine', '我的'),
  ];
  final _pc = PageController();
  // 推荐/我的用通用信息流；高分榜、关注为定制页
  final _recKey = GlobalKey<_TabFeedState>();
  final _topKey = GlobalKey<LeaderboardTabState>();
  final _folKey = GlobalKey<FollowingTabState>();
  final _mineKey = GlobalKey<_TabFeedState>();
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    NotificationController.instance.refresh();  // 铃铛未读数
  }

  /// 外部（切到饭圈 / 发帖后）刷新当前 tab。
  void reload() {
    NotificationController.instance.refresh();
    switch (_tab) {
      case 0: _recKey.currentState?.reload(); break;
      case 1: _topKey.currentState?.reload(); break;
      case 2: _folKey.currentState?.reload(); break;
      case 3: _mineKey.currentState?.reload(); break;
    }
  }

  @override
  void dispose() { _pc.dispose(); super.dispose(); }

  void _go(int i) {
    _pc.animateToPage(i, duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
  }

  /// 铃铛 + 未读角标 → 消息中心。
  Widget _bell() => ValueListenableBuilder<int>(
        valueListenable: NotificationController.instance.unread,
        builder: (_, count, __) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => const NotificationsPage()));
            NotificationController.instance.refresh();
          },
          child: Padding(
            padding: const EdgeInsets.only(top: 6, left: 8),
            child: Stack(clipBehavior: Clip.none, children: [
              const Icon(Icons.notifications_none, size: 25, color: AppColors.carbon),
              if (count > 0)
                Positioned(right: -4, top: -3, child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0463D), borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white, width: 1.4)),
                  child: Center(child: Text(count > 99 ? '99+' : '$count',
                      style: const TextStyle(color: Colors.white, fontSize: 9.5,
                          fontWeight: FontWeight.w600, height: 1))),
                )),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(tr('饭圈', 'Circle'), style: AppText.display(28))),
                _bell(),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                for (int i = 0; i < _tabs.length; i++)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _go(i),
                    child: Container(
                      margin: const EdgeInsets.only(right: 20),
                      padding: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(
                          color: _tab == i ? AppColors.accent : Colors.transparent, width: 2))),
                      child: Text(_tabs[i].$2, style: AppText.body(15,
                          color: _tab == i ? AppColors.carbon : AppColors.pewter,
                          w: _tab == i ? FontWeight.w600 : FontWeight.w400)),
                    ),
                  ),
              ]),
              const SizedBox(height: 2),
              const HairLine(),
            ]),
          ),
          Expanded(child: PageView(
            controller: _pc,
            onPageChanged: (i) => setState(() => _tab = i),
            children: [
              _TabFeed(key: _recKey, tab: 'recommend'),
              LeaderboardTab(key: _topKey),
              FollowingTab(key: _folKey),
              _TabFeed(key: _mineKey, tab: 'mine', mine: true),
            ],
          )),
        ]),
      );
}

/// 单个 tab 的信息流（各自加载、保留状态）。
class _TabFeed extends StatefulWidget {
  final String tab;
  final bool mine;
  const _TabFeed({super.key, required this.tab, this.mine = false});
  @override
  State<_TabFeed> createState() => _TabFeedState();
}

class _TabFeedState extends State<_TabFeed> with AutomaticKeepAliveClientMixin {
  List<CirclePost> _posts = [];
  bool _loading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> reload() => _load();

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final p = await ApiClient.instance.circleFeed(tab: widget.tab);
      if (mounted) setState(() { _posts = p; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _posts = []; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.only(top: 90),
            child: Center(child: Text(
                widget.mine ? '你还没有发布过动态，拍一道菜分享吧'
                    : widget.tab == 'following' ? '还没有关注的人，去推荐里看看吧'
                        : '还没有动态，拍一道菜分享给大家吧',
                style: AppText.body(13, color: AppColors.silver))),
          ),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 120),
        itemCount: _posts.length,
        separatorBuilder: (_, __) => const Padding(
            padding: EdgeInsets.symmetric(vertical: 22), child: HairLine()),
        itemBuilder: (_, i) => PostCard(
          post: _posts[i],
          onOpen: () async {
            await Navigator.push(context, MaterialPageRoute(
                builder: (_) => PostDetailPage(postId: _posts[i].id)));
            _load();
          },
        ),
      ),
    );
  }
}
