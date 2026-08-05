import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';

/// 上线前请把下面三项替换为真实信息（运营主体 / 联系邮箱 / 更新日期）。
const String kLegalEntity = '【请填写：运营主体名称】';
const String kLegalContact = '【请填写：联系邮箱】';
const String kLegalUpdated = '2026 年 6 月';

/// 隐私政策
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _LegalScaffold(title: '隐私政策', updated: kLegalUpdated, sections: _privacy);
}

/// 服务协议
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});
  @override
  Widget build(BuildContext context) =>
      _LegalScaffold(title: '服务协议', updated: kLegalUpdated, sections: _terms);
}

const List<List<String>> _privacy = [
  ['引言',
    '本《隐私政策》适用于「吃了么」App（以下简称"本应用"），运营方为 $kLegalEntity。'
    '我们非常重视你的个人信息保护，依据《个人信息保护法》《网络安全法》等法律法规制定本政策。'
    '请在使用前仔细阅读，尤其是与你权益相关的条款。'],
  ['我们收集的信息',
    '· 账户信息：当你通过本机号码一键登录或短信验证码登录时，我们会获取你的手机号，用于创建账户、登录与多设备同步。\n'
    '· 你主动提供的信息：头像、健康防御画像问卷与风险自评的答案、每日食物与食谱记录、目标与提醒设置。\n'
    '· 拍照识别（仅当你使用该功能时）：你拍摄或从相册选择的食物照片，用于识别食物名称。\n'
    '· 设备与日志信息：设备型号、操作系统与应用版本、IP 地址、访问与崩溃日志，用于安全保障与故障排查。\n'
    '我们不会收集与提供服务无关的个人信息。'],
  ['我们如何使用信息',
    '用于创建与登录账户、在你的多台设备之间同步记录、计算每日 5×5×5 覆盖与洞察、'
    '改进产品体验以及保障服务与账户安全。'],
  ['信息的存储与保护',
    '你的账户与记录数据保存在我们的服务器（数据库）中，并通过传输加密（HTTPS/TLS）、'
    '访问控制等措施加以保护。你的设备本地仅保存登录令牌与少量偏好设置（如提醒时间、是否已读引导），'
    '用于维持登录状态与使用体验。数据存储于中华人民共和国境内，保存期限为你使用服务期间；'
    '账户注销后，我们将在合理期限内删除或匿名化你的个人信息。'],
  ['委托处理与第三方共享',
    '为实现特定功能，我们会在最小必要范围内与下列第三方协作：\n'
    '· 阿里云号码认证服务：用于"本机号码一键登录"的取号与校验。\n'
    '·（如启用）食物图像识别服务：用于识别你上传的食物照片。\n'
    '除法律要求或为实现上述功能所必需外，我们不会向第三方提供你的个人信息，'
    '也不会出售你的个人信息。'],
  ['权限说明',
    '· 通知：用于每日记录提醒。\n· 相机 / 相册：用于拍照识别与更换头像。\n· 网络：用于登录与数据同步。\n'
    '以上权限仅在你使用对应功能时申请，你可随时在系统设置中关闭。'],
  ['你的权利',
    '你可以在应用内查看与更正资料、更换或删除头像、删除记录，并可注销账户、撤回授权。'
    '如需行使相关权利或有任何疑问，请通过 $kLegalContact 与我们联系。'],
  ['未成年人保护',
    '本应用主要面向成年人。若你是未成年人，请在监护人的指导下并经其同意后使用。'],
  ['免责说明',
    '本应用提供的食物、食谱与防御系统等信息仅用于健康饮食记录与科普参考，'
    '不构成医疗建议，不能替代专业医生的诊断与治疗。具体健康问题请咨询专业医生。'],
  ['政策更新与联系',
    '本政策如有更新，我们会在应用内显著位置提示。运营方：$kLegalEntity；联系邮箱：$kLegalContact。'],
];

const List<List<String>> _terms = [
  ['协议范围',
    '本协议是你与 $kLegalEntity 之间就使用「吃了么」App 所订立的协议。'
    '当你下载、安装、登录或使用本应用，即表示你已阅读并同意本协议。'],
  ['服务内容',
    '本应用是一款健康饮食记录与营养均衡工具，基于《吃出自愈力》(Eat to Beat Disease) 提出的'
    '"五大健康防御系统"与 5×5×5 方法，帮助你记录日常饮食并查看覆盖情况。'],
  ['账户',
    '你需通过手机号注册 / 登录。请妥善保管你的账户与设备，账户下的操作将被视为你本人的行为。'],
  ['用户行为规范',
    '你应合法合规地使用本应用，不得将其用于任何违法用途，不得干扰或破坏服务的正常运行。'],
  ['健康与医疗免责声明',
    '本应用提供的内容（包括食物、食谱、防御系统、风险自评等）仅用于健康饮食记录与科普参考，'
    '不构成医疗建议，不能替代专业医生的诊断、治疗或用药指导，也不宣称治疗、治愈或预防任何疾病。'
    '相关信息整理自《吃出自愈力》及公开研究，流行病学证据存在局限；任何天然食物过量摄入都可能有害，'
    '请遵循适度原则。如你有健康问题、正在患病或服药，作出饮食重大调整前请咨询专业医生。'
    '在法律允许的最大范围内，对你因依赖本应用内容而产生的后果，我们不承担责任。'],
  ['知识产权',
    '本应用的界面与代码归运营方所有；书籍相关内容的版权归原作者及出版方所有，本应用仅作学习与记录之用；'
    '食物彩色图标来自 OpenMoji（openmoji.org），遵循 CC BY-SA 4.0 协议。'],
  ['服务的变更与终止',
    '我们可能根据运营需要更新、暂停或终止部分或全部服务，并尽量提前告知。'],
  ['协议更新与联系',
    '本协议如有更新，我们会在应用内提示，继续使用即视为接受更新后的协议。'
    '运营方：$kLegalEntity；联系邮箱：$kLegalContact。'],
];

class _LegalScaffold extends StatelessWidget {
  final String title, updated;
  final List<List<String>> sections;
  const _LegalScaffold({required this.title, required this.updated, required this.sections});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 6),
            const BackChevron(),
            const SizedBox(height: 12),
            Text(title, style: AppText.display(26)),
            const SizedBox(height: 8),
            Text('更新日期：$updated', style: AppText.body(13, color: AppColors.silver)),
            const SizedBox(height: 18),
            Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              for (final s in sections) Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s[0], style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
                  const SizedBox(height: 8),
                  Text(s[1], style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.7)),
                ]),
              ),
            ])),
          ]),
        )),
      );
}

/// 可点击打开《隐私政策》《服务协议》的富文本（用于登录/注册的勾选项与关于页）。
Widget legalRichText(BuildContext context, {String prefix = '我已阅读并同意 ', double size = 11.5, Color? color}) {
  void open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  final base = TextStyle(fontSize: size, color: color ?? AppColors.pewter, height: 1.5);
  TextSpan link(String t, Widget page) => TextSpan(
        text: t,
        style: TextStyle(fontSize: size, color: AppColors.accent, height: 1.5),
        recognizer: (TapGestureRecognizerHolder()..onTap = () => open(page)).recognizer,
      );
  return Text.rich(TextSpan(style: base, children: [
    TextSpan(text: prefix),
    link('《服务协议》', const TermsPage()),
    const TextSpan(text: ' 与 '),
    link('《隐私政策》', const PrivacyPage()),
  ]));
}

/// 简易 TapGestureRecognizer 持有器（避免在无状态处忘记 dispose 的写法）。
class TapGestureRecognizerHolder {
  final recognizer = TapGestureRecognizer();
  set onTap(VoidCallback cb) => recognizer.onTap = cb;
}

// ============== 首次启动合规弹窗 + 守卫 ==============

/// 首次启动隐私合规弹窗。返回 true=同意，false=不同意。
Future<bool> showPrivacyConsent(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _ConsentDialog(),
  );
  return ok ?? false;
}

class _ConsentDialog extends StatelessWidget {
  void _open(BuildContext c, Widget p) => Navigator.push(c, MaterialPageRoute(builder: (_) => p));
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('个人信息保护指引', style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w600)),
            const SizedBox(height: 14),
            Flexible(child: SingleChildScrollView(child: Text.rich(TextSpan(
              style: AppText.body(13, color: AppColors.graphite).copyWith(height: 1.7),
              children: [
                const TextSpan(text: '欢迎使用「吃了么」。我们将依据 '),
                _span(context, '《隐私政策》', const PrivacyPage()),
                const TextSpan(text: ' 与 '),
                _span(context, '《服务协议》', const TermsPage()),
                const TextSpan(text: ' 为你提供服务：\n\n'
                    '· 为实现账户登录与多设备同步，我们会收集你的手机号、食物/食谱记录等信息，'
                    '并保存在我们的服务器中；\n'
                    '· 你可以选择上传头像、使用拍照识别（用到相机/相册）；\n'
                    '· 我们采取加密等措施保护你的信息，未经同意不会向第三方提供，也不会出售。\n\n'
                    '点击"同意并继续"即表示你已阅读并同意上述政策。'),
              ],
            )))),
            const SizedBox(height: 18),
            PrimaryButton('同意并继续', onTap: () => Navigator.pop(context, true)),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, height: 44, child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('不同意', style: AppText.body(14, color: AppColors.pewter)),
            )),
          ]),
        ),
      );

  TextSpan _span(BuildContext c, String t, Widget p) => TextSpan(
        text: t,
        style: AppText.body(13, color: AppColors.accent),
        recognizer: (TapGestureRecognizerHolder()..onTap = () => _open(c, p)).recognizer,
      );
}

/// 未同意隐私政策前的守卫页：展示品牌页并强制弹出合规弹窗，同意后回调。
class ConsentGate extends StatefulWidget {
  final Future<void> Function() onAgreed;
  const ConsentGate({super.key, required this.onAgreed});
  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    final ok = await showPrivacyConsent(context);
    if (ok) { await widget.onAgreed(); return; }
    if (!mounted) return;
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Text('温馨提示', style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w600)),
        content: Text('需同意《隐私政策》与《服务协议》后才能使用本应用。',
            style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.6)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text('退出应用', style: AppText.body(14, color: AppColors.pewter))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('再看看', style: AppText.body(14, color: AppColors.accent, w: FontWeight.w500))),
        ],
      ),
    );
    if (retry == true) { _ask(); }
    else { await SystemNavigator.pop(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: Center(child: Text('吃了么',
            style: AppText.body(18, color: AppColors.carbon, w: FontWeight.w600).copyWith(letterSpacing: 4))),
      );
}
