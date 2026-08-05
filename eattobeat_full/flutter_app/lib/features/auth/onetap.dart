import 'package:flutter/foundation.dart';
import 'package:flutter_ali_auth/flutter_ali_auth.dart';
import '../../api/api_client.dart';

/// 阿里云一键登录封装。
/// - preload()：App 启动时预初始化，保证用户首次点登录就能用（解决“首次失败、重启才行”）。
/// - 授权页样式配成与 App 一致（白底、深色号码、电光蓝按钮文案）。
/// - 事件分辨：600000=成功；msg 含“切换”=换其他方式；含“失败/不支持/错误”=失败；其它忽略。
class OneTap {
  static const String androidSecret =
      'RY4h6qJ8M+fgq12SJ6SwF7R8jcovs1t3nXkhUm/u9I0/W5DX9kScQjI6B9t2gIqjdHyO5ON9bWk1KscNHM8v5tCQsltWN3jzALJDYhsXk2VitBERRDrdq0Fgy5I6mtqliamIOA4yr2IRFeO0urjMgOpt9N6KVQiqdH1vpe37/r3AAo74G5AihzAuxchF50ylwnsKAkhU6pT7YY2IDQrgCxK1uAo+r/Xpa9aOu8yvnjwvBtz3mwodUhYx3vh77X+SZg1kXkeVBau5Jz4cKAdmq7dvAUCw9AYIdaAJVVYxy1yuPgqQTYSsdg==';

  static Future<void>? _initFuture;
  static VoidCallback? _onSuccess;
  static VoidCallback? _onSwitch;
  static void Function(String msg)? _onFail;
  static void Function(bool show)? _onLoading;
  static bool _loadingActive = false;

  /// App 启动时调用：提前初始化 SDK（首次点登录就 ready）。失败静默。
  static Future<void> preload() async {
    try { await _ensureInit(); } catch (_) {}
  }

  static Future<void> _ensureInit() => _initFuture ??= _doInit();

  static Future<void> _doInit() async {
    AliAuthClient.handleEvent(onEvent: _onEvent);
    await AliAuthClient.initSdk(
      authConfig: AuthConfig(
        androidSdk: androidSecret,
        iosSdk: '',
        enableLog: true,
        authUIStyle: AuthUIStyle.fullScreen,
        authUIConfig: FullScreenUIConfig(
          backgroundColor: '#FFFFFF',
          navConfig: NavConfig(navTitle: '登录', navColor: '#FFFFFF', navTitleColor: '#171A20'),
          logoConfig: LogoConfig(logoIsHidden: false),
          sloganConfig: SloganConfig(sloganTextColor: '#8E8E8E'),
          phoneNumberConfig: PhoneNumberConfig(numberColor: '#171A20'),
          loginButtonConfig: LoginButtonConfig(
              loginBtnText: '本机号码一键登录', loginBtnTextColor: '#FFFFFF'),
          changeButtonConfig: ChangeButtonConfig(
              changeBtnTitle: '切换其他登录方式', changeBtnTextColor: '#3E6AE1'),
        ),
      ),
    );
  }

  /// 拉起一键登录授权页。onLoading(true/false)：点击后到授权页弹出前显示加载。
  static Future<void> start({
    required VoidCallback onSuccess,
    required VoidCallback onSwitch,
    required void Function(String msg) onFail,
    void Function(bool show)? onLoading,
  }) async {
    _onSuccess = onSuccess;
    _onSwitch = onSwitch;
    _onFail = onFail;
    _onLoading = onLoading;
    _loadingActive = true;
    onLoading?.call(true);
    try {
      await _ensureInit();
      await AliAuthClient.login(timeout: 5);
    } catch (e) {
      _initFuture = null; // 允许重试
      _stopLoading();
      _fail('一键登录失败：$e');
    }
  }

  static void _stopLoading() {
    if (_loadingActive) { _loadingActive = false; _onLoading?.call(false); }
  }

  static Future<void> _onEvent(AuthResponseModel event) async {
    // 收到第一个事件即说明授权页已弹出或已出结果 → 关掉点击时的加载
    _stopLoading();
    final code = event.resultCode ?? '';
    final msg = event.msg ?? '';

    if (code == '600000') {
      final token = event.token;
      if (token == null || token.isEmpty) { await _quit(); _fail('未获取到一键登录凭证'); return; }
      _onLoading?.call(true); // 校验取号期间显示加载
      try {
        await ApiClient.instance.onekeyVerify(token);
        _onLoading?.call(false);
        await _quit();
        final cb = _onSuccess; _clear(); cb?.call();
      } catch (e) {
        _onLoading?.call(false);
        await _quit();
        _fail('登录校验失败：$e');
      }
      return;
    }

    if (msg.contains('切换')) {
      await _quit();
      final cb = _onSwitch; _clear(); cb?.call();
      return;
    }

    if (msg.contains('失败') || msg.contains('不支持') || msg.contains('错误')) {
      await _quit();
      _fail(msg);
      return;
    }
    // 其它（唤起授权页成功/点击登录/勾选协议/点击返回）忽略
  }

  static Future<void> _quit() async {
    try { await AliAuthClient.quitLoginPage(); } catch (_) {}
  }

  static void _fail(String msg) {
    final cb = _onFail; _clear(); cb?.call(msg);
  }

  static void _clear() { _onSuccess = null; _onSwitch = null; _onFail = null; _onLoading = null; }
}
