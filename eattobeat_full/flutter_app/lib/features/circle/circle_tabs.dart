import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import 'circle_widgets.dart';
import 'post_detail_page.dart';

// ======================= 关注 Tab =======================

/// 关注：无关注时显示空态 + 推荐关注；有关注时显示「今天在吃」头像条 + 关注流。
class FollowingTab extends StatefulWidget {
  const FollowingTab({super.key});
  @override
  State<FollowingTab> createState() => FollowingTabState();
}

class FollowingTabState extends State<FollowingTab> with AutomaticKeepAliveClientMixin {
  static const _kSeen = 'following_seen_ms';
  List<FollowingUser> _users = [];
  List<CirclePost> _feed = [];
  List<SuggestedUser> _suggest = [];
  int _seenMs = 0; // 上次查看关注流的时间戳；比它新的动态才显示蓝圈
  bool _loading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> reload() => _load();

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final sp = await SharedPreferences.getInstance();
      final seen = sp.getInt(_kSeen) ?? 0;
      final users = await ApiClient.instance.followingUsers();
      List<CirclePost> feed = [];
      List<SuggestedUser> suggest = [];
      if (users.isEmpty) {
        suggest = await ApiClient.instance.suggestedUsers();
      } else {
        feed = await ApiClient.instance.circleFeed(tab: 'following');
        // 本次以「查看前的 seen」判定蓝圈，随后把 seen 推进到最新动态时间——下次进来就不再有蓝圈
        final maxMs = users.fold<int>(seen, (m, u) => u.lastPostMs > m ? u.lastPostMs : m);
        if (maxMs > seen) await sp.setInt(_kSeen, maxMs);
      }
      if (mounted) setState(() { _users = users; _feed = feed; _suggest = suggest; _seenMs = seen; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _followSuggested(SuggestedUser s) async {
    setState(() => s.followed = !s.followed);
    try {
      final r = await ApiClient.instance.toggleFollow(s.id);
      if (mounted) setState(() => s.followed = r['followed'] ?? s.followed);
    } catch (_) {
      if (mounted) setState(() => s.followed = !s.followed);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: _users.isEmpty ? _emptyWithSuggestions() : _activeFeed(),
    );
  }

  // ---- 空态 + 推荐关注 ----
  Widget _emptyWithSuggestions() => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
        children: [
          const SizedBox(height: 36),
          Center(child: Column(children: [
            Container(
              width: 76, height: 76,
              decoration: const BoxDecoration(color: AppColors.ash, shape: BoxShape.circle),
              child: const Icon(Icons.group_outlined, size: 36, color: AppColors.silver),
            ),
            const SizedBox(height: 20),
            Text('还没关注谁', style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 9),
            Text('关注同好，追他们每天吃出多少防御力，也给自己找点坚持的劲头。',
                textAlign: TextAlign.center,
                style: AppText.body(13, color: AppColors.pewter).copyWith(height: 1.6)),
          ])),
          const SizedBox(height: 30),
          if (_suggest.isNotEmpty)
            Text('为你推荐 · 同类饮食目标', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
          for (final s in _suggest) _suggestRow(s),
          if (_suggest.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 30),
                child: Center(child: Text('还没有可推荐的用户，去推荐流看看吧',
                    style: AppText.body(13, color: AppColors.silver)))),
        ],
      );

  Widget _suggestRow(SuggestedUser s) => Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.cloud))),
        child: Row(children: [
          CircleAvatar2(size: 46, userId: s.id, hasAvatar: s.hasAvatar),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(s.name, overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500))),
              if (s.tag.isNotEmpty) ...[
                const SizedBox(width: 7),
                _pill(s.tag),
              ],
            ]),
            const SizedBox(height: 4),
            Text(s.reason, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.body(12, color: AppColors.pewter)),
          ])),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => _followSuggested(s),
            child: Container(
              height: 32, alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                  color: s.followed ? AppColors.ash : AppColors.accent,
                  borderRadius: BorderRadius.circular(AppRadius.r)),
              child: Text(s.followed ? '已关注' : '关注',
                  style: AppText.body(13,
                      color: s.followed ? AppColors.pewter : Colors.white, w: FontWeight.w500)),
            ),
          ),
        ]),
      );

  Widget _pill(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: const Color(0x143E6AE1), borderRadius: BorderRadius.circular(4)),
        child: Text(t, style: AppText.body(10.5, color: AppColors.accent, w: FontWeight.w500)),
      );

  // ---- 活跃态：今天在吃 + 关注流 ----
  Widget _activeFeed() => ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 120),
        children: [
          const SizedBox(height: 6),
          Text('今天在吃 · 蓝圈=有新动态',
              style: AppText.body(11.5, color: AppColors.silver)),
          const SizedBox(height: 12),
          SizedBox(height: 78, child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _users.length,
            separatorBuilder: (_, __) => const SizedBox(width: 15),
            itemBuilder: (_, i) => _followUser(_users[i]),
          )),
          const SizedBox(height: 6),
          const HairLine(),
          if (_feed.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 60),
                child: Center(child: Text('关注的人还没有新动态，过会儿再来看看',
                    style: AppText.body(13, color: AppColors.silver))))
          else
            for (int i = 0; i < _feed.length; i++) ...[
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 20 : 22, bottom: 0),
                child: PostCard(
                  post: _feed[i],
                  onOpen: () async {
                    await Navigator.push(context, MaterialPageRoute(
                        builder: (_) => PostDetailPage(postId: _feed[i].id)));
                    _load();
                  },
                ),
              ),
              if (i < _feed.length - 1) const Padding(
                  padding: EdgeInsets.only(top: 22), child: HairLine()),
            ],
        ],
      );

  Widget _followUser(FollowingUser u) {
    final ring = u.lastPostMs > 0 && u.lastPostMs > _seenMs; // 已读（seen 已推进）则不再显示蓝圈
    return SizedBox(
        width: 54,
        child: Column(children: [
          Container(
            padding: EdgeInsets.all(ring ? 2 : 0),
            decoration: ring
                ? BoxDecoration(shape: BoxShape.circle,
                    border: Border.all(color: AppColors.accent, width: 2))
                : null,
            child: CircleAvatar2(size: ring ? 48 : 52, userId: u.id, hasAvatar: u.hasAvatar),
          ),
          const SizedBox(height: 7),
          Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppText.body(10.5, color: AppColors.pewter)),
        ]),
      );
  }
}

// ======================= 高分榜 Tab =======================

class LeaderboardTab extends StatefulWidget {
  const LeaderboardTab({super.key});
  @override
  State<LeaderboardTab> createState() => LeaderboardTabState();
}

class LeaderboardTabState extends State<LeaderboardTab> with AutomaticKeepAliveClientMixin {
  static const _periods = [('week', '本周'), ('month', '本月'), ('all', '总榜')];
  String _period = 'week';
  LeaderboardResult? _data;
  bool _loading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> reload() => _load();

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final d = await ApiClient.instance.leaderboard(period: _period);
      if (mounted) setState(() { _data = d; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setPeriod(String p) {
    if (_period == p) return;
    setState(() { _period = p; });
    _load();
  }

  Future<void> _open(String postId) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PostDetailPage(postId: postId)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = _data;
    final entries = d?.entries ?? [];
    final me = d?.me;
    return Stack(children: [
      RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.fromLTRB(24, 8, 24, me != null && me.ranked ? 190 : 120),
          children: [
            const SizedBox(height: 6),
            _segment(),
            const SizedBox(height: 12),
            Text(d?.periodLabel ?? '按 AI 健康指数排名',
                style: AppText.body(11.5, color: AppColors.silver)),
            if (_loading)
              const Padding(padding: EdgeInsets.only(top: 80),
                  child: Center(child: CircularProgressIndicator()))
            else if (entries.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 80),
                  child: Center(child: Text('这个周期还没有上榜的菜，快去发一道吧',
                      style: AppText.body(13, color: AppColors.silver))))
            else ...[
              const SizedBox(height: 12),
              _champion(entries.first),
              if (entries.length > 1) ...[
                const SizedBox(height: 24),
                Text('完整榜单', style: AppText.body(11.5, color: AppColors.silver)),
                for (int i = 1; i < entries.length; i++) _rankRow(entries[i]),
              ],
            ],
          ],
        ),
      ),
      if (me != null && me.ranked)
        Positioned(left: 0, right: 0, bottom: 12, child: _myRank(me)),
    ]);
  }

  Widget _segment() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(9)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (key, label) in _periods)
            GestureDetector(
              onTap: () => _setPeriod(key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
                decoration: BoxDecoration(
                    color: _period == key ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(6)),
                child: Text(label, style: AppText.body(13,
                    color: _period == key ? AppColors.carbon : AppColors.pewter,
                    w: _period == key ? FontWeight.w500 : FontWeight.w400)),
              ),
            ),
        ]),
      );

  Widget _champion(LeaderboardEntry e) {
    final p = e.post;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(p.id),
      child: Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cloud)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            PostImage(postId: p.id, height: 158),
            Positioned(top: 12, left: 12, child: Container(
              padding: const EdgeInsets.fromLTRB(9, 4, 11, 4),
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_period == 'all' ? '总榜冠军 · ' : _period == 'month' ? '本月冠军 · ' : '本周冠军 · ',
                    style: AppText.body(12, color: Colors.white, w: FontWeight.w600)),
                Text('1', style: AppText.body(15, color: Colors.white, w: FontWeight.w700)),
              ]),
            )),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.foodName.isEmpty ? '一道美食' : p.foodName,
                    style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w500)),
                const SizedBox(height: 6),
                Row(children: [
                  Flexible(child: Text('@${p.author.name}', overflow: TextOverflow.ellipsis,
                      style: AppText.body(12, color: AppColors.pewter))),
                ]),
              ])),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${p.health}', style: AppText.numeral(34, color: AppColors.accent)),
                const SizedBox(height: 3),
                Text(p.grade, style: AppText.body(12, color: AppColors.pewter)),
              ]),
            ]),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.cloud))),
            child: Row(children: [
              const AiBadge(),
              const SizedBox(width: 8),
              Expanded(child: Text(_championFoot(p), maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppText.body(11.5, color: AppColors.pewter).copyWith(height: 1.5))),
            ]),
          ),
        ]),
      ),
    );
  }

  String _championFoot(CirclePost p) {
    final sys = p.systems.map((s) => s.short).join(' · ');
    final n = p.systems.length;
    final gly = p.glycemic == '低' ? '，升糖负荷低' : '';
    return sys.isEmpty ? '综合营养表现优异$gly' : '覆盖 $sys 共 $n 个系统$gly';
  }

  Widget _rankRow(LeaderboardEntry e) {
    final p = e.post;
    final top3 = e.rank <= 3;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(p.id),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.cloud))),
        child: Row(children: [
          SizedBox(width: 26, child: Text('${e.rank}', textAlign: TextAlign.center,
              style: AppText.body(18, color: top3 ? AppColors.accent : AppColors.graphite, w: FontWeight.w600))),
          const SizedBox(width: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.network(
              ApiClient.instance.circleImageUrl(p.id),
              width: 44, height: 44, fit: BoxFit.cover, gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Container(width: 44, height: 44, color: AppColors.ash,
                  child: const Icon(Icons.restaurant, size: 20, color: AppColors.pale)),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.foodName.isEmpty ? '一道美食' : p.foodName, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.body(14.5, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text('@${p.author.name}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.body(11.5, color: AppColors.pewter)),
          ])),
          const SizedBox(width: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text('${p.health}', style: AppText.numeral(17)),
            const SizedBox(width: 4),
            Text(p.grade, style: AppText.body(10.5, color: AppColors.silver)),
          ]),
        ]),
      ),
    );
  }

  Widget _myRank(MyRankInfo me) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), shape: BoxShape.circle),
            clipBehavior: Clip.antiAlias,
            child: ApiClient.instance.userId.isEmpty
                ? const Icon(Icons.person, size: 22, color: Colors.white)
                : Image.network(
                    ApiClient.instance.userAvatarUrl(ApiClient.instance.userId),
                    width: 38, height: 38, fit: BoxFit.cover, gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 22, color: Colors.white),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('你 · ${me.dishName.isEmpty ? "还没上榜的菜" : me.dishName}',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppText.body(13, color: Colors.white, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(me.toTop10 > 0 ? '再高 ${me.toTop10} 分就进前 10' : '已在前 10，继续保持',
                style: AppText.body(11, color: Colors.white.withOpacity(0.85))),
          ])),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('#${me.rank}', style: AppText.body(20, color: Colors.white, w: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('${me.score} 分', style: AppText.body(10, color: Colors.white.withOpacity(0.85))),
          ]),
        ]),
      );
}
