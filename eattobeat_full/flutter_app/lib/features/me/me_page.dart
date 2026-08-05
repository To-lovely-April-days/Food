import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../api/api_client.dart';
import '../../services/update_service.dart';
import '../../services/nudge_controller.dart';
import '../../i18n/l10n.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../auth/onetap.dart';
import '../auth/register_page.dart';
import '../insights/insights_page.dart';
import '../onboarding/username_dialog.dart';
import 'profile_page.dart';
import 'settings_pages.dart';

const _danger = Color(0xFFE0463D); // 注销等不可逆操作的警示红

class MePage extends StatefulWidget {
  const MePage({super.key});
  @override
  State<MePage> createState() => _MePageState();
}

class _MePageState extends State<MePage> {
  static const rows = ['洞察', '编辑防御画像', '每日提醒', '目标设置', '检查更新', '关于与免责声明'];
  String _rowLabel(String k) => switch (k) {
        '洞察' => tr('洞察', 'Insights'),
        '编辑防御画像' => tr('编辑防御画像', 'Edit Defense Profile'),
        '每日提醒' => tr('每日提醒', 'Daily Reminder'),
        '目标设置' => tr('目标设置', 'Goals'),
        '检查更新' => tr('检查更新', 'Check for Updates'),
        '关于与免责声明' => tr('关于与免责声明', 'About & Disclaimer'),
        _ => k,
      };

  ApiClient get api => ApiClient.instance;
  WeekInsights? _week;
  bool _loading = true;
  Uint8List? _avatarBytes; // 头像存后台数据库，这里只缓存当前账号的字节
  String? _username;
  bool _nudgeEnabled = true;

  @override
  void initState() {
    super.initState();
    _load();
    _loadAvatar();
    _loadUsername();
    NudgeController.instance.loadPref().then((_) {
      if (mounted) setState(() => _nudgeEnabled = NudgeController.instance.enabled);
    });
  }

  Future<void> _loadUsername() async {
    if (!api.isLoggedIn) return;
    try {
      final n = await api.fetchUsername();
      if (mounted) setState(() => _username = n);
      // 已登录但没有用户名 → 弹出设置框
      if (n == null && mounted) {
        final ok = await ensureUsername(context);
        if (ok) _loadUsername();
      }
    } catch (_) {}
  }

  Future<void> _loadAvatar() async {
    try {
      final b = await api.getAvatar();
      if (mounted) setState(() => _avatarBytes = b);
    } catch (_) {
      if (mounted) setState(() => _avatarBytes = null);
    }
  }

  Future<void> _pickAvatar() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      await api.uploadAvatar(bytes, filename: x.name);
      if (mounted) setState(() => _avatarBytes = bytes);
    } catch (_) {
      if (mounted) showAppToast(context, '换头像失败');
    }
  }

  Future<void> _load() async {
    try {
      final w = await api.weekInsights(todayStr());
      if (mounted) setState(() { _week = w; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _displayName {
    if (_username != null && _username!.isNotEmpty) return _username!;
    if (api.isLoggedIn) return '设置用户名';
    return '游客';
  }

  String get _subtitle {
    if (!api.isLoggedIn) return '游客模式 · 登录后云端同步保存';
    final p = api.phone;
    final masked = (p != null && p.length == 11) ? '${p.substring(0, 3)}****${p.substring(7)} · ' : '';
    return '$masked手机号账号 · 云端同步';
  }

  Future<void> _editUsername() async {
    if (!api.isLoggedIn) { _login(); return; }
    final n = await editUsername(context, _username);
    if (n != null && mounted) setState(() => _username = n);
  }

  void _login() {
    OneTap.start(
      onLoading: (show) {
        if (!mounted) return;
        show ? showAppLoading(context) : hideAppLoading(context);
      },
      onSuccess: () { if (mounted) { setState(() {}); _load(); _loadAvatar(); _loadUsername(); } },
      onSwitch: _sms,
      onFail: (msg) {
        if (mounted) showAppToast(context, '改用验证码登录');
        _sms();
      },
    );
  }

  Future<void> _sms() async {
    if (!mounted) return;
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => RegisterPage(onDone: () => Navigator.pop(context))));
    if (mounted) { setState(() {}); _load(); _loadAvatar(); _loadUsername(); }
  }

  Future<void> _logout() async {
    // 先把界面切到游客态，别等网络（慢时像卡死）
    setState(() { _avatarBytes = null; _username = null; _week = null; _loading = true; });
    await api.logout();
    // 头像存后台：退登变游客后清空显示，再登录原账号会从数据库取回
    if (mounted) { setState(() {}); _load(); _loadAvatar(); }
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('注销账户', style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w600)),
        content: Text(
          '注销后将永久删除你的账号及全部数据（打卡记录、防御画像、评估历史、头像），且无法恢复。确定要继续吗？',
          style: AppText.body(14, color: AppColors.pewter).copyWith(height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text('取消', style: AppText.body(15, color: AppColors.pewter))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('确认注销', style: AppText.body(15, color: _danger, w: FontWeight.w600))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await api.deleteAccount();
      if (mounted) {
        setState(() { _avatarBytes = null; _username = null; });
        _load(); _loadAvatar();
        showAppToast(context, '账号已注销');
      }
    } catch (e) {
      if (mounted) showAppToast(context, '注销失败，请稍后重试');
    }
  }

  Future<void> _openRow(String label) async {
    switch (label) {
      case '洞察':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const InsightsPage()));
        break;
      case '编辑防御画像':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfilePage()));
        if (mounted) _load();
        break;
      case '每日提醒':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ReminderPage()));
        break;
      case '目标设置':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const GoalPage()));
        break;
      case '检查更新':
        await _checkUpdate();
        break;
      case '关于与免责声明':
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutPage()));
        break;
    }
  }

  Future<void> _checkUpdate() async {
    showAppToast(context, '正在检查更新…');
    final info = await UpdateService.check();
    if (!mounted) return;
    if (info != null) {
      showUpdateDialog(context, info, force: UpdateService.forceUpdate);
    } else {
      showAppToast(context, '已是最新版本');
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 120), children: [
          Text(tr('我的', 'Profile'), style: AppText.display(28)),
          const SizedBox(height: 24),
          Row(children: [
            GestureDetector(
              onTap: _pickAvatar,
              child: Container(width: 64, height: 64,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(color: AppColors.ash, shape: BoxShape.circle),
                  child: _avatarBytes != null
                      ? Image.memory(_avatarBytes!, fit: BoxFit.cover, gaplessPlayback: true)
                      : const Icon(Icons.person, size: 30, color: AppColors.pale)),
            ),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(
                onTap: api.isLoggedIn ? _editUsername : null,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text(_displayName,
                      style: AppText.body(20, color: AppColors.carbon, w: FontWeight.w500))),
                  if (api.isLoggedIn) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.edit_outlined, size: 15, color: AppColors.silver),
                  ],
                ]),
              ),
              const SizedBox(height: 3),
              Text(_subtitle, style: AppText.body(13, color: AppColors.pewter)),
            ])),
            if (!api.isLoggedIn)
              GestureDetector(onTap: _login,
                  child: Text(tr('登录', 'Log in'), style: AppText.body(14, color: AppColors.accent, w: FontWeight.w500))),
          ]),
          const SizedBox(height: 30),
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.cloud), bottom: BorderSide(color: AppColors.cloud)),
            ),
            padding: const EdgeInsets.symmetric(vertical: 22),
            child: Row(children: [
              _mini(_loading ? '—' : '${_week?.streak ?? 0}', tr('连续打卡', 'Streak')),
              _mini(_loading ? '—' : '${_week?.metDays ?? 0}', tr('本周达标', 'Met Days')),
              _mini(_loading ? '—' : '${(( _week?.avgCoverage ?? 0) * 100).round()}%', tr('平均覆盖', 'Avg Cover')),
            ]),
          ),
          const SizedBox(height: 8),
          // 语言 / Language 切换
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async { await L10n.toggle(); if (mounted) setState(() {}); },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(children: [
                Expanded(child: Text(tr('语言', 'Language'), style: AppText.body(15, color: AppColors.carbon))),
                Text(L10n.isEn ? 'English' : '中文', style: AppText.body(14, color: AppColors.pewter)),
                const SizedBox(width: 6),
                const Icon(Icons.swap_horiz, size: 18, color: AppColors.silver),
              ]),
            ),
          ),
          const HairLine(),
          // 智能提醒（AI 顾问 nudge）总开关
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('智能提醒', 'Smart Nudge'), style: AppText.body(15, color: AppColors.carbon)),
                const SizedBox(height: 2),
                Text(tr('顾问在合适时机给你一句提醒，每天最多一条',
                    'A timely tip from your advisor, at most one a day'),
                    style: AppText.body(12, color: AppColors.silver)),
              ])),
              Switch(
                value: _nudgeEnabled,
                activeColor: AppColors.accent,
                onChanged: (v) async {
                  setState(() => _nudgeEnabled = v);
                  await NudgeController.instance.setEnabled(v);
                  if (v) NudgeController.instance.refresh();
                },
              ),
            ]),
          ),
          const HairLine(),
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) const HairLine(),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openRow(rows[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(children: [
                  Expanded(child: Text(_rowLabel(rows[i]), style: AppText.body(15, color: AppColors.carbon))),
                  if (rows[i] == '检查更新')
                    ValueListenableBuilder<bool>(
                      valueListenable: UpdateService.hasUpdate,
                      builder: (_, has, __) => has
                          ? Container(
                              margin: const EdgeInsets.only(right: 8),
                              width: 8, height: 8,
                              decoration: const BoxDecoration(color: _danger, shape: BoxShape.circle))
                          : const SizedBox.shrink(),
                    ),
                  const Icon(Icons.chevron_right, size: 18, color: AppColors.silver),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 24),
          if (api.isLoggedIn) ...[
            SecondaryButton(tr('退出登录', 'Log out'), onTap: _logout),
            const SizedBox(height: 14),
            Center(child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _deleteAccount,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
                child: Text(tr('注销账户', 'Delete account'), style: AppText.body(13, color: _danger)),
              ),
            )),
          ] else
            PrimaryButton(tr('登录 / 注册', 'Log in / Sign up'), onTap: _login),
        ]),
      );

  Widget _mini(String v, String l) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v, style: AppText.numeral(24)),
          const SizedBox(height: 4),
          Text(l, style: AppText.body(12, color: AppColors.pewter)),
        ]),
      );
}
