import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../legal/legal_pages.dart';
import 'onetap.dart';
import 'register_page.dart';

/// 登录 · 手机号一键登录
class LoginPage extends StatefulWidget {
  final VoidCallback onDone;
  const LoginPage({super.key, required this.onDone});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _agree = false;

  bool _ensureAgree() {
    if (_agree) return true;
    showAppToast(context, '请先阅读并同意《服务协议》与《隐私政策》');
    return false;
  }

  // 本机号码一键登录：拉起阿里云授权页 → 取号 → 后端校验 → onDone。
  void _oneKey() {
    if (!_ensureAgree()) return;
    OneTap.start(
      onSuccess: widget.onDone,
      onFail: (msg) {
        if (!mounted) return;
        showAppToast(context, '$msg，请用验证码登录');
        Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterPage(onDone: widget.onDone)));
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 6),
              const BackChevron(),
              const SizedBox(height: 44),
              Center(child: Column(children: [
                Text('吃了么',
                    style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w600).copyWith(letterSpacing: 4)),
                const SizedBox(height: 34),
                Text('188 **** 8888',
                    style: AppText.display(32).copyWith(letterSpacing: 4)),
                const SizedBox(height: 12),
                Text('中国移动提供认证 · 未注册将自动创建账号',
                    style: AppText.body(12.5, color: AppColors.silver)),
              ])),
              const Spacer(),
              PrimaryButton('本机号码一键登录', onTap: _oneKey),
              const SizedBox(height: 12),
              SecondaryButton('其他手机号 / 验证码登录',
                  onTap: () {
                    if (!_ensureAgree()) return;
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => RegisterPage(onDone: widget.onDone)));
                  }),
              const SizedBox(height: 18),
              Row(children: [
                const Expanded(child: HairLine()),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('或', style: AppText.body(12, color: AppColors.silver))),
                const Expanded(child: HairLine()),
              ]),
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, height: 46, child: TextButton.icon(
                onPressed: () { if (_ensureAgree()) widget.onDone(); },
                icon: const Icon(Icons.apple, size: 20, color: Colors.white),
                label: Text('通过 Apple 登录', style: AppText.body(15, color: Colors.white, w: FontWeight.w500)),
                style: TextButton.styleFrom(backgroundColor: AppColors.carbon,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.r))),
              )),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: () => setState(() => _agree = !_agree),
                behavior: HitTestBehavior.opaque,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 16, height: 16, margin: const EdgeInsets.only(top: 1),
                      decoration: BoxDecoration(shape: BoxShape.circle,
                          color: _agree ? AppColors.accent : Colors.transparent,
                          border: Border.all(color: _agree ? AppColors.accent : AppColors.pale, width: 1.5)),
                      child: _agree ? const Icon(Icons.check, size: 11, color: Colors.white) : null),
                  const SizedBox(width: 8),
                  Expanded(child: legalRichText(context)),
                ]),
              ),
              const SizedBox(height: 16),
              GestureDetector(onTap: widget.onDone, child: Center(child: Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Text.rich(TextSpan(
                  style: AppText.body(13, color: AppColors.pewter),
                  children: [const TextSpan(text: '暂不登录，'),
                    TextSpan(text: '先体验', style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500))],
                )),
              ))),
            ]),
          ),
        ),
      );
}
