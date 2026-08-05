import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api/api_client.dart';
import 'i18n/l10n.dart';
import 'theme/theme.dart';
import 'features/root_scaffold.dart';
import 'features/onboarding/welcome_page.dart';
import 'features/auth/onetap.dart';
import 'features/legal/legal_pages.dart';
import 'services/reminders.dart';

const _kOnboarded = 'onboarded';
const _kAgreed = 'privacy_agreed';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 状态栏透明 + 深色图标，让白色内容延伸到顶部（去掉灰条）
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark, // Android
    statusBarBrightness: Brightness.light,    // iOS
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  await initializeDateFormatting('zh_CN', null); // 中文日期
  await initializeDateFormatting('en', null);    // 英文日期
  await L10n.load();                             // 语言偏好

  final sp = await SharedPreferences.getInstance();
  final agreed = sp.getBool(_kAgreed) ?? false;

  // 合规：仅在用户同意《隐私政策》后才进行会话/网络等个人信息相关初始化
  bool onboarded = false;
  if (agreed) {
    await _postConsentInit(sp);
    onboarded = (sp.getBool(_kOnboarded) ?? false) || ApiClient.instance.isLoggedIn;
  }

  runApp(EatToBeatApp(agreed: agreed, onboarded: onboarded));
}

/// 同意隐私政策后的初始化：恢复/创建会话、预热一键登录、按设置重排提醒。
Future<void> _postConsentInit(SharedPreferences sp) async {
  try { await ApiClient.instance.ensureSession(); } catch (_) {}
  OneTap.preload();
  if (sp.getBool('pref_reminder_on') ?? false) {
    final t = (sp.getString('pref_reminder_time') ?? '20:00').split(':');
    Reminders.scheduleDaily(int.tryParse(t.first) ?? 20, int.tryParse(t.last) ?? 0);
  }
}

class EatToBeatApp extends StatefulWidget {
  final bool agreed;
  final bool onboarded;
  const EatToBeatApp({super.key, this.agreed = false, this.onboarded = false});
  @override
  State<EatToBeatApp> createState() => _EatToBeatAppState();
}

class _EatToBeatAppState extends State<EatToBeatApp> {
  late bool agreed = widget.agreed;
  late bool onboarded = widget.onboarded;
  final _navKey = GlobalKey<NavigatorState>();

  /// 用户首次同意隐私政策：持久化、做合规后初始化、进入正常流程。
  Future<void> _onAgreed() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kAgreed, true);
    await _postConsentInit(sp);
    onboarded = (sp.getBool(_kOnboarded) ?? false) || ApiClient.instance.isLoggedIn;
    if (mounted) setState(() => agreed = true);
  }

  /// 登录/评估完成：持久化标志，切到主界面，并清掉压在栈上的登录/评估页。
  void _finishOnboarding() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kOnboarded, true);
    if (!mounted) return;
    setState(() => onboarded = true);
    _navKey.currentState?.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppLang>(
        valueListenable: L10n.lang,
        builder: (_, __, ___) => MaterialApp(
          title: '吃了么',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navKey,
          theme: buildTheme(),
          home: !agreed
              ? ConsentGate(onAgreed: _onAgreed)
              : onboarded
                  ? const RootScaffold()
                  : WelcomePage(onDone: _finishOnboarding),
        ),
      );
}
