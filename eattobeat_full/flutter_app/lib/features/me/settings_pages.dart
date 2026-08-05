import 'package:flutter/material.dart';
import 'package:app_settings/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/reminders.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../legal/legal_pages.dart';

// 本地设置键
const _kReminderOn = 'pref_reminder_on';
const _kReminderTime = 'pref_reminder_time'; // "20:00"
const _kGoalSystems = 'pref_goal_systems';   // 1..5
const _kGoalFoods = 'pref_goal_foods';       // 1..10

/// 每日提醒：开关 + 时间。本地保存（正式推送需接系统通知，后续可加）。
class ReminderPage extends StatefulWidget {
  const ReminderPage({super.key});
  @override
  State<ReminderPage> createState() => _ReminderPageState();
}

class _ReminderPageState extends State<ReminderPage> {
  bool _on = true;
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  bool _loaded = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    final t = sp.getString(_kReminderTime) ?? '20:00';
    final parts = t.split(':');
    setState(() {
      _on = sp.getBool(_kReminderOn) ?? true;
      _time = TimeOfDay(hour: int.tryParse(parts[0]) ?? 20, minute: int.tryParse(parts.last) ?? 0);
      _loaded = true;
    });
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kReminderOn, _on);
    await sp.setString(_kReminderTime,
        '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}');
  }

  // 开关/时间变化后真正调度通知
  Future<void> _apply() async {
    await _save();
    if (_on) {
      await Reminders.requestPermission().then((ok) async {
        if (!ok) {
          if (mounted) showAppToast(context, '请在系统设置允许通知');
          return;
        }
        try {
          await Reminders.scheduleDaily(_time.hour, _time.minute);
          if (mounted) showAppToast(context, '已设置每天 ${_fmt(_time)} 提醒');
        } catch (e) {
          if (mounted) showAppToast(context, '定时失败：$e');
        }
      });
      return;
    } else {
      await Reminders.cancel();
    }
  }

  Future<void> _pick() async {
    final t = await showTimePicker(context: context, initialTime: _time,
        builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!));
    if (t != null) { setState(() => _time = t); _apply(); }
  }

  @override
  Widget build(BuildContext context) => _Scaffold(
        title: '每日提醒',
        subtitle: '到点提醒你记录今天的 5×5×5',
        children: [
          if (!_loaded)
            const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
          else ...[
            _tile('开启提醒', trailing: Switch(
              value: _on, activeColor: AppColors.accent,
              onChanged: (v) { setState(() => _on = v); _apply(); },
            )),
            const HairLine(),
            Opacity(opacity: _on ? 1 : 0.4, child: _tile('提醒时间',
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_fmt(_time), style: AppText.body(15, color: AppColors.carbon)),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right, size: 18, color: AppColors.silver),
              ]),
              onTap: _on ? _pick : null,
            )),
            const SizedBox(height: 22),
            // 后台提醒引导（国产 ROM 默认会拦后台通知）
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('收不到提醒？开启后台权限', style: AppText.body(14, color: AppColors.carbon, w: FontWeight.w500)),
                const SizedBox(height: 8),
                Text('小米/华为/OPPO 等手机默认会在后台拦截定时通知。请为本应用开启：\n'
                    '1) 通知权限\n2) 自启动\n3) 省电策略设为「无限制」',
                    style: AppText.body(12.5, color: AppColors.pewter).copyWith(height: 1.6)),
                const SizedBox(height: 14),
                _linkRow('通知设置', () => AppSettings.openAppSettings(type: AppSettingsType.notification)),
                const HairLine(),
                _linkRow('省电 / 电池设置', () => AppSettings.openAppSettings(type: AppSettingsType.batteryOptimization)),
                const HairLine(),
                _linkRow('应用详情（自启动在这里）', () => AppSettings.openAppSettings()),
              ]),
            ),
          ],
        ],
      );

  Widget _linkRow(String label, VoidCallback onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Row(children: [
          Expanded(child: Text(label, style: AppText.body(14, color: AppColors.accent, w: FontWeight.w500))),
          const Icon(Icons.open_in_new, size: 16, color: AppColors.accent),
        ])),
      );

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// 目标设置：每日目标覆盖系统数 / 食物种类数。本地保存。
class GoalPage extends StatefulWidget {
  const GoalPage({super.key});
  @override
  State<GoalPage> createState() => _GoalPageState();
}

class _GoalPageState extends State<GoalPage> {
  int _systems = 5;
  int _foods = 5;
  bool _loaded = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    setState(() {
      _systems = sp.getInt(_kGoalSystems) ?? 5;
      _foods = sp.getInt(_kGoalFoods) ?? 5;
      _loaded = true;
    });
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(_kGoalSystems, _systems);
    await sp.setInt(_kGoalFoods, _foods);
  }

  @override
  Widget build(BuildContext context) => _Scaffold(
        title: '目标设置',
        subtitle: '设定每天想达成的覆盖目标',
        children: [
          if (!_loaded)
            const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
          else ...[
            _stepper('每日覆盖系统数', _systems, 1, 5,
                (v) { setState(() => _systems = v); _save(); }, unit: '个'),
            const HairLine(),
            _stepper('每日食物种类数', _foods, 1, 10,
                (v) { setState(() => _foods = v); _save(); }, unit: '种'),
            const SizedBox(height: 16),
            Text('默认目标为 5 个系统 / 5 种食物（即 5×5×5）。修改后今日页与洞察将按此目标判断达标。',
                style: AppText.body(12, color: AppColors.silver).copyWith(height: 1.5)),
          ],
        ],
      );

  Widget _stepper(String label, int value, int min, int max, ValueChanged<int> onChange, {required String unit}) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Row(children: [
        Expanded(child: Text(label, style: AppText.body(15, color: AppColors.carbon))),
        _circle(Icons.remove, value > min ? () => onChange(value - 1) : null),
        SizedBox(width: 56, child: Text('$value $unit',
            textAlign: TextAlign.center, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500))),
        _circle(Icons.add, value < max ? () => onChange(value + 1) : null),
      ]));

  Widget _circle(IconData icon, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(width: 32, height: 32,
            decoration: BoxDecoration(
                color: onTap == null ? AppColors.cloud : AppColors.ash, shape: BoxShape.circle),
            child: Icon(icon, size: 18,
                color: onTap == null ? AppColors.silver : AppColors.carbon)),
      );
}

/// 关于与免责声明。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => _Scaffold(
        title: '关于与免责声明',
        subtitle: '吃了么 · v1.0.1',
        children: [
          _para('关于',
              '本应用以《吃出自愈力》(Eat to Beat Disease) 提出的"五大健康防御系统"为框架，'
              '帮助你用日常食物坚持 5×5×5，建立可见、可坚持的健康饮食习惯。'),
          _para('数据来源',
              '食物与证据数据整理自书中循证内容与公开研究。食物库共收录 202 种食物及其对应的防御系统。'),
          _para('免责声明',
              '本工具用于健康饮食记录与营养均衡，采用"支持 / 强化身体防御系统"的表述，'
              '不宣称治疗、治愈或预防任何疾病。流行病学证据存在局限，'
              '具体健康问题、用药与诊断请咨询专业医生。'),
          _para('隐私',
              '你的账号与记录数据保存在我们的服务器中，通过加密传输与访问控制保护；'
              '本机仅保存登录令牌与少量偏好设置以维持登录与体验。详见《隐私政策》。'),
          _para('图标',
              '食物彩色图标来自 OpenMoji 项目（openmoji.org），授权协议 CC BY-SA 4.0。'),
          const HairLine(),
          _legalRow(context, '隐私政策', const PrivacyPage()),
          const HairLine(),
          _legalRow(context, '服务协议', const TermsPage()),
        ],
      );

  Widget _legalRow(BuildContext context, String label, Widget page) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 15), child: Row(children: [
          Expanded(child: Text(label, style: AppText.body(15, color: AppColors.carbon))),
          const Icon(Icons.chevron_right, size: 18, color: AppColors.silver),
        ])),
      );

  Widget _para(String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.body(15, color: AppColors.carbon, w: FontWeight.w500)),
          const SizedBox(height: 8),
          Text(body, style: AppText.body(13.5, color: AppColors.graphite).copyWith(height: 1.65)),
        ]),
      );
}

// ---- 共用脚手架 + 行 ----
class _Scaffold extends StatelessWidget {
  final String title, subtitle;
  final List<Widget> children;
  const _Scaffold({required this.title, required this.subtitle, required this.children});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 6),
            const BackChevron(),
            const SizedBox(height: 12),
            Text(title, style: AppText.display(28)),
            const SizedBox(height: 8),
            Text(subtitle, style: AppText.body(14, color: AppColors.pewter)),
            const SizedBox(height: 18),
            Expanded(child: ListView(children: children)),
          ]),
        )),
      );
}

Widget _tile(String label, {Widget? trailing, VoidCallback? onTap}) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Row(children: [
        Expanded(child: Text(label, style: AppText.body(15, color: AppColors.carbon))),
        if (trailing != null) trailing,
      ])),
    );
