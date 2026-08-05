import 'dart:async';
import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../legal/legal_pages.dart';
import '../../i18n/l10n.dart';

/// 注册 / 登录 · 手机号 + 短信验证码（真实接口）
/// 开发模式验证码固定 123456（后端日志也会打印）。
class RegisterPage extends StatefulWidget {
  final VoidCallback onDone;
  const RegisterPage({super.key, required this.onDone});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _agree = false;
  bool _busy = false;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _phoneOk => RegExp(r'^\d{11}$').hasMatch(_phone.text.trim());

  void _toast(String msg) => showAppToast(context, msg);

  Future<void> _getCode() async {
    if (!_phoneOk) { _toast(tr('请输入 11 位手机号','Enter your 11-digit phone number')); return; }
    if (_cooldown > 0) return;
    setState(() => _busy = true);
    try {
      await ApiClient.instance.sendSmsCode(_phone.text.trim());
      _toast(tr('验证码已发送，请查收短信','Code sent — check your SMS'));
      setState(() => _cooldown = 60);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_cooldown <= 1) { t.cancel(); }
        if (mounted) setState(() => _cooldown = (_cooldown - 1).clamp(0, 60));
      });
    } catch (e) {
      _toast(tr('发送失败：检查后端是否启动','Send failed — is the backend running?'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_phoneOk) { _toast(tr('请输入 11 位手机号','Enter your 11-digit phone number')); return; }
    if (_code.text.trim().length < 4) { _toast(tr('请输入验证码','Enter the code')); return; }
    if (!_agree) { _toast(tr('请先同意服务协议与隐私政策','Please accept the Terms & Privacy Policy first')); return; }
    setState(() => _busy = true);
    try {
      await ApiClient.instance.verifySmsCode(_phone.text.trim(), _code.text.trim());
      if (mounted) widget.onDone();
    } catch (e) {
      _toast(tr('验证码错误或已过期','Wrong or expired code'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        // 可滚动布局：键盘弹出时内容不再溢出、动画不卡（原来 Column+Spacer 会卡死）
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const SizedBox(height: 6),
                      const BackChevron(),
                      const SizedBox(height: 22),
                      Text(tr('手机号登录', 'Phone Login'), style: AppText.display(26)),
                      const SizedBox(height: 8),
                      Text(tr('未注册的手机号将自动创建账号，登录后多设备同步',
                          'New numbers create an account automatically; log in to sync across devices'),
                          style: AppText.body(14, color: AppColors.pewter)),
                      const SizedBox(height: 28),
                      _field(child: Row(children: [
                        Text('+86', style: AppText.body(15, color: AppColors.carbon)),
                        Container(width: 1, height: 18, color: AppColors.pale,
                            margin: const EdgeInsets.symmetric(horizontal: 12)),
                        Expanded(child: TextField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          maxLength: 11,
                          style: AppText.body(15, color: AppColors.carbon),
                          decoration: InputDecoration(
                              counterText: '', border: InputBorder.none, isCollapsed: true,
                              hintText: tr('手机号', 'Phone number')),
                        )),
                      ])),
                      const SizedBox(height: 12),
                      _field(child: Row(children: [
                        Expanded(child: TextField(
                          controller: _code,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          style: AppText.body(15, color: AppColors.carbon),
                          decoration: InputDecoration(
                              counterText: '', border: InputBorder.none, isCollapsed: true,
                              hintText: tr('短信验证码', 'SMS code')),
                        )),
                        GestureDetector(
                          onTap: _cooldown > 0 ? null : _getCode,
                          child: Text(_cooldown > 0
                                  ? tr('$_cooldown s 后重发', 'Resend in ${_cooldown}s')
                                  : tr('获取验证码', 'Get code'),
                              style: AppText.body(13,
                                  color: _cooldown > 0 ? AppColors.silver : AppColors.accent,
                                  w: FontWeight.w500)),
                        ),
                      ])),
                      const SizedBox(height: 20),
                      GestureDetector(
                        onTap: () => setState(() => _agree = !_agree),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(width: 16, height: 16, margin: const EdgeInsets.only(top: 1),
                              decoration: BoxDecoration(shape: BoxShape.circle,
                                  color: _agree ? AppColors.accent : Colors.transparent,
                                  border: Border.all(
                                      color: _agree ? AppColors.accent : AppColors.pale, width: 1.5)),
                              child: _agree
                                  ? const Icon(Icons.check, size: 11, color: Colors.white)
                                  : null),
                          const SizedBox(width: 8),
                          Expanded(child: legalRichText(context)),
                        ]),
                      ),
                      const SizedBox(height: 22),
                      PrimaryButton(_busy ? tr('请稍候…', 'Please wait…') : tr('登录 / 注册', 'Log in / Sign up'),
                          onTap: _busy ? null : _submit),
                      const Spacer(),
                      GestureDetector(onTap: () => Navigator.pop(context), child: Center(child: Padding(
                        padding: const EdgeInsets.only(bottom: 22),
                        child: Text.rich(TextSpan(
                          style: AppText.body(13, color: AppColors.pewter),
                          children: [TextSpan(text: tr('返回', 'Back to ')),
                            TextSpan(text: tr('其他登录方式', 'other login options'), style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500))],
                        )),
                      ))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _field({required Widget child}) => Container(
        height: 50, padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
        child: child,
      );
}
