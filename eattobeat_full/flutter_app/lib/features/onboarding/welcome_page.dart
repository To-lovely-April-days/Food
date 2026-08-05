import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/food_art.dart';
import '../../widgets/feedback.dart';
import '../auth/onetap.dart';
import '../auth/register_page.dart';
import 'method_page.dart';
import 'risk_assessment_page.dart';
import '../../i18n/l10n.dart';

class WelcomePage extends StatelessWidget {
  final VoidCallback onDone;
  const WelcomePage({super.key, required this.onDone});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        // 内容较高的机型/带系统导航栏时会超出一屏，用可滚动布局：
        // 内容够短时底部按钮贴底（Spacer 撑开），超高时可以滚动看到「登录」。
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const SizedBox(height: 28),
                      Center(child: Column(children: [
                        SvgPicture.asset('assets/brand/logo.svg', width: 44, height: 44),
                        const SizedBox(height: 8),
                        Text('吃了么',
                            style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w600)
                                .copyWith(letterSpacing: 4)),
                      ])),
                      const SizedBox(height: 40),
                      Text(tr('激活五大\n健康防御系统', 'Activate your 5\nHealth Defenses'), style: AppText.display(30)),
                      const SizedBox(height: 14),
                      Text(tr('用日常食物坚持 5×5×5，每天看得见覆盖度', 'Stick to 5×5×5 with everyday food — see your coverage daily'),
                          style: AppText.body(14, color: AppColors.pewter)),
                      const SizedBox(height: 30),
                      for (int i = 0; i < DefenseSystem.values.length; i++) ...[
                        if (i > 0) const HairLine(),
                        _sysRow(DefenseSystem.values[i]),
                      ],
                      const Spacer(),
                      const SizedBox(height: 24),
                      Row(children: [
                        Expanded(child: PrimaryButton(tr('开始评估', 'Start Assessment'), onTap: () => _start(context))),
                        const SizedBox(width: 12),
                        Expanded(child: SecondaryButton(tr('了解方法', 'How it works'), onTap: () => _method(context))),
                      ]),
                      GestureDetector(
                        onTap: () => _login(context, after: () => _routeAfterLogin(context)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: Text.rich(TextSpan(
                            style: AppText.body(13, color: AppColors.pewter),
                            children: [TextSpan(text: tr('已有账号？', 'Already have an account? ')),
                              TextSpan(text: tr('登录', 'Log in'), style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500))],
                          ))),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  // 开始评估：未登录先登录，登录成功后再进入风险评估
  void _start(BuildContext context) {
    if (ApiClient.instance.isLoggedIn) {
      _toAssessment(context);
    } else {
      _login(context, after: () => _toAssessment(context));
    }
  }

  // 直接拉起运营商一键登录；点“切换其他登录方式”或不可用时走验证码登录。
  void _login(BuildContext context, {required VoidCallback after}) {
    OneTap.start(
      onLoading: (show) {
        if (!context.mounted) return;
        show ? showAppLoading(context) : hideAppLoading(context);
      },
      onSuccess: () { if (context.mounted) after(); },
      onSwitch: () => _sms(context, after),
      onFail: (msg) {
        if (context.mounted) showAppToast(context, '改用验证码登录');
        _sms(context, after);
      },
    );
  }

  void _sms(BuildContext context, VoidCallback after) {
    if (!context.mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterPage(onDone: () {
      Navigator.of(context).popUntil((r) => r.isFirst);
      after();
    })));
  }

  void _toAssessment(BuildContext context) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => RiskAssessmentPage(onDone: onDone)));

  // 登录成功后：首次用户（尚未做过评估）→ 进入调查问卷；老用户 → 直接进主界面。
  Future<void> _routeAfterLogin(BuildContext context) async {
    bool assessed = false;
    try { assessed = (await ApiClient.instance.riskHistory()).isNotEmpty; } catch (_) {}
    if (!context.mounted) return;
    if (assessed) { onDone(); } else { _toAssessment(context); }
  }

  void _method(BuildContext context) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => MethodPage(
          onStart: () => _start(context))));

  Widget _sysRow(DefenseSystem s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(children: [
          SizedBox(width: 42, height: 42, child: Center(child: SystemArt(s, size: 34))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.nameCn, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
            const SizedBox(height: 3),
            Text(s.desc, style: AppText.body(12.5, color: AppColors.pewter)),
          ])),
        ]),
      );
}
