import 'package:flutter/material.dart';
import '../api/api_client.dart';
import '../models/models.dart';
import '../theme/theme.dart';
import 'today/today_page.dart';
import 'today/quick_add_page.dart';
import 'foods/food_library_page.dart';
import 'circle/circle_page.dart';
import 'circle/notifications_page.dart';
import 'circle/post_detail_page.dart';
import 'me/me_page.dart';
import 'advisor/advisor_chat_page.dart';
import 'onboarding/username_dialog.dart';
import '../services/update_service.dart';
import '../services/nudge_controller.dart';
import '../services/notification_controller.dart';
import '../i18n/l10n.dart';

/// 底部导航：今日 / 食物 / [＋] / 饭圈 / 我的（中央电光蓝 ＋）。
class RootScaffold extends StatefulWidget {
  const RootScaffold({super.key});
  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  int index = 0;
  final _todayKey = GlobalKey<TodayPageState>();
  final _circleKey = GlobalKey<CirclePageState>();
  // 通知食物 Tab 切到「食谱」分段（今日页「把它们做成一餐」用）
  final _recipeSignal = ValueNotifier<int>(0);
  late final List<Widget> pages = [
    TodayPage(key: _todayKey, onOpenRecipes: _openRecipes, onQuickAdd: _add),
    FoodLibraryPage(jumpToRecipes: _recipeSignal),
    CirclePage(key: _circleKey),
    const MePage(),
  ];

  void _openRecipes() { setState(() => index = 1); _recipeSignal.value++; }

  @override
  void initState() {
    super.initState();
    // 手机号登录但没有用户名 → 强制设置（带 AI 随机起名）
    if (ApiClient.instance.isLoggedIn && !ApiClient.instance.isGuest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ensureUsername(context);
      });
    }
    // 开屏检查更新：有更新弹一次；点「稍后」后改在「我的·检查更新」处显红点
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) UpdateService.autoCheck(context);
    });
    // AI 顾问 nudge：开屏拉一次（非「刚打完卡」，只出提示条/红点，不弹窗）
    NudgeController.instance.loadPref().then((_) => NudgeController.instance.refresh());
    NudgeController.instance.pendingPopup.addListener(_onPendingPopup);
    // 饭圈互动通知：开屏拉未读；有未读评论则弹一次窗触达（无后台推送的兜底）
    NotificationController.instance.pendingPopup.addListener(_onPendingNotif);
    NotificationController.instance.refresh(openApp: true);
  }

  void _onPendingPopup() {
    final n = NudgeController.instance.pendingPopup.value;
    if (n != null && n.popup && mounted) {
      NudgeController.instance.pendingPopup.value = null;
      _showNudgePopup(n);
    }
  }

  void _onPendingNotif() {
    final n = NotificationController.instance.pendingPopup.value;
    if (n != null && mounted) {
      NotificationController.instance.pendingPopup.value = null;
      // 等首帧渲染完再弹，避免与更新弹窗抢焦点
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showNotifPopup(n);
      });
    }
  }

  @override
  void dispose() {
    NudgeController.instance.pendingPopup.removeListener(_onPendingPopup);
    NotificationController.instance.pendingPopup.removeListener(_onPendingNotif);
    _recipeSignal.dispose();
    super.dispose();
  }

  void _add() {
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => const QuickAddSheet(),
    ).then((_) {
      _todayKey.currentState?.reload(); // 记录后刷新今日
      setState(() {});
      // 刚打完卡这一时机：补全型此时才允许弹窗
      NudgeController.instance.refresh(justLogged: true);
    });
  }

  void _showNudgePopup(AppNudge n) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 34, height: 34,
                  decoration: BoxDecoration(color: AppColors.accent.withOpacity(.10), shape: BoxShape.circle),
                  child: const Icon(Icons.radio_button_unchecked, size: 18, color: AppColors.accent)),
              const SizedBox(width: 12),
              Expanded(child: Text(n.title, style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w700))),
            ]),
            const SizedBox(height: 14),
            Text(n.body, style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.55)),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () { Navigator.pop(ctx); NudgeController.instance.dismiss(); },
                child: Container(height: 44, alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
                    child: Text('知道了', style: AppText.body(14, color: AppColors.pewter, w: FontWeight.w500))),
              )),
              const SizedBox(width: 12),
              Expanded(child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () { Navigator.pop(ctx); _add(); },
                child: Container(height: 44, alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.carbon, borderRadius: BorderRadius.circular(12)),
                    child: Text(n.cta ?? '去记一笔', style: AppText.body(14, color: Colors.white, w: FontWeight.w600))),
              )),
            ]),
          ]),
        ),
      ),
    );
  }

  /// 开屏评论触达弹窗（无后台推送时的兜底），风格对齐系统横幅推送。
  void _showNotifPopup(AppNotification n) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 34, height: 34,
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(9)),
                  child: const Icon(Icons.notifications, size: 18, color: Colors.white)),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('食力 · 新评论', 'FoodPower · New comment'), style: AppText.body(11.5, color: AppColors.silver)),
                const SizedBox(height: 2),
                Text('${n.actorName} ${n.action}', maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w600)),
              ])),
            ]),
            if ((n.text ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('「${n.text}」', maxLines: 3, overflow: TextOverflow.ellipsis,
                  style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.5)),
            ],
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(ctx),
                child: Container(height: 44, alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(12)),
                    child: Text(tr('知道了', 'Dismiss'), style: AppText.body(14, color: AppColors.pewter, w: FontWeight.w500))),
              )),
              const SizedBox(width: 12),
              Expanded(child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Navigator.pop(ctx);
                  NotificationController.instance.markRead(n.id);
                  final page = (n.postId != null && n.postId!.isNotEmpty)
                      ? PostDetailPage(postId: n.postId!) as Widget
                      : const NotificationsPage();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
                },
                child: Container(height: 44, alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.carbon, borderRadius: BorderRadius.circular(12)),
                    child: Text(tr('去看看', 'View'), style: AppText.body(14, color: Colors.white, w: FontWeight.w600))),
              )),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(children: [
          IndexedStack(index: index, children: pages),
          // 全局 AI 管家入口：四个 Tab 上都常驻，随手可问
          Positioned(right: 16, bottom: 16, child: _aiButton()),
        ]),
        bottomNavigationBar: _tabBar(),
      );

  Widget _aiButton() => GestureDetector(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AdvisorChatPage())),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.carbon,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: AppColors.carbon.withOpacity(.28), blurRadius: 16, offset: const Offset(0, 6))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.auto_awesome, size: 17, color: Colors.white),
            const SizedBox(width: 7),
            Text(tr('问管家', 'Ask AI'), style: AppText.body(13.5, color: Colors.white, w: FontWeight.w600)),
          ]),
        ),
      );

  Widget _tabBar() {
    // 固定一条较矮的底栏（比原来的 92 矮），并按系统手势条/三键高度留白贴底。
    // 内容垂直居中，图标落在底部而非悬在偏上。
    final navInset = MediaQuery.of(context).padding.bottom;
    return Container(
      height: 60 + navInset,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.cloud)),
      ),
      padding: EdgeInsets.only(top: 9, bottom: navInset),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _tab(0, Icons.home_outlined, tr('今日', 'Today')),
        _tab(1, Icons.eco_outlined, tr('食物', 'Foods')),
        _addButton(),
        _tab(2, Icons.blur_on, tr('饭圈', 'Circle')),
        _tab(3, Icons.person_outline, tr('我的', 'Me')),
      ]),
    );
  }

  Widget _tab(int i, IconData icon, String label) {
    final on = index == i;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(() => index = i);
          if (i == 0) { _todayKey.currentState?.reload(); NudgeController.instance.refresh(); } // 切回今日时刷新
          if (i == 2) _circleKey.currentState?.reload(); // 切到饭圈刷新
        },
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          i == 0
              ? ValueListenableBuilder<AppNudge?>(
                  valueListenable: NudgeController.instance.current,
                  builder: (_, n, __) => _iconWithDot(icon, on, n != null && index != 0))
              : i == 2
                  ? ValueListenableBuilder<int>(
                      valueListenable: NotificationController.instance.unread,
                      builder: (_, c, __) => _iconWithDot(icon, on, c > 0 && index != 2))
                  : Icon(icon, size: 23, color: on ? AppColors.accent : AppColors.silver),
          const SizedBox(height: 5),
          Text(label, style: AppText.body(11, color: on ? AppColors.accent : AppColors.silver)),
        ]),
      ),
    );
  }

  Widget _iconWithDot(IconData icon, bool on, bool dot) => Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, size: 23, color: on ? AppColors.accent : AppColors.silver),
          if (dot) Positioned(right: -2, top: -1, child: Container(
            width: 7, height: 7,
            decoration: BoxDecoration(
              color: const Color(0xFFE0463D), shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1),
            ),
          )),
        ],
      );

  Widget _addButton() => Expanded(
        child: Align(
          alignment: Alignment.topCenter,
          child: Transform.translate(
            offset: const Offset(0, 4), // 与标签「图标+文字」整体垂直居中（对齐设计稿 margin-top:4）
            child: GestureDetector(
              onTap: _add,
              child: Container(width: 46, height: 34,
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.r)),
                  child: const Icon(Icons.add, size: 22, color: Colors.white)),
            ),
          ),
        ),
      );
}
