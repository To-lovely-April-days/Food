import 'package:flutter/material.dart';
import '../../services/body_status_controller.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../widgets/feedback.dart';
import '../../i18n/l10n.dart';

/// 恢复力答题录入（无手表路径）。
///
/// 设计取舍：
///  · 只问用户答得出的问题。深睡分钟数、静息心率这类指标不去「估算」——那是假精度。
///    唯一如实获得的客观值是睡眠时长，由「几点睡 / 几点醒」算出。
///  · 主观量表沿用运动科学的 Hooper Index 四维（睡眠质量 / 疲劳 / 压力 / 肌肉酸痛），
///    另加夜醒次数与前日干扰因素。
///  · 选项一律「最好的在最前」。固定顺序确实会带来一点首项倾向，但这是每天重复填的量表，
///    真正有意义的是同一个人的日间变化；顺序恒定时该偏差每天一致，日差仍然可信。
///  · 一屏一题、点选即进入下一题，全程约 20 秒。
class RecoveryQuizPage extends StatefulWidget {
  const RecoveryQuizPage({super.key});
  @override
  State<RecoveryQuizPage> createState() => _RecoveryQuizPageState();
}

class _Opt {
  final String zh, en;
  final int value;
  const _Opt(this.zh, this.en, this.value);
}

class _Q {
  final String zh, en, subZh, subEn;
  final List<_Opt> options;
  const _Q(this.zh, this.en, this.subZh, this.subEn, this.options);
}

/// 步骤 1..5 的单选题（步骤 0 是睡眠时段，步骤 6 是干扰因素多选）。
const List<_Q> _questions = [
  _Q('睡得怎么样？', 'How well did you sleep?', '凭感觉就好', 'Go with your gut', [
    _Opt('很沉很香', 'Deep and sound', 3),
    _Opt('还不错', 'Pretty good', 2),
    _Opt('一般', 'So-so', 1),
    _Opt('很差', 'Poorly', 0),
  ]),
  _Q('夜里醒过几次？', 'How often did you wake up?', '包括上厕所、翻身醒来', 'Including bathroom trips', [
    _Opt('没醒', 'Not at all', 2),
    _Opt('醒了 1–2 次', 'Once or twice', 1),
    _Opt('3 次以上', 'Three or more', 0),
  ]),
  _Q('今早醒来的感觉？', 'How did you feel on waking?', '起床后头半小时的状态', 'The first half hour after getting up', [
    _Opt('神清气爽', 'Refreshed', 3),
    _Opt('还行', 'Okay', 2),
    _Opt('有点昏沉', 'A bit groggy', 1),
    _Opt('很疲惫', 'Exhausted', 0),
  ]),
  _Q('身体有酸痛感吗？', 'Any muscle soreness?', '肌肉酸胀、关节沉重都算', 'Aching muscles or heavy joints count', [
    _Opt('没有', 'None', 2),
    _Opt('轻微', 'Mild', 1),
    _Opt('明显', 'Noticeable', 0),
  ]),
  _Q('最近压力大吗？', 'How is your stress level?', '工作、生活加起来的整体感受', 'Work and life combined', [
    _Opt('放松', 'Relaxed', 2),
    _Opt('一般', 'Moderate', 1),
    _Opt('紧绷', 'Tense', 0),
  ]),
];

/// 前日干扰因素（多选，各自扣分）。
const List<_Opt> _disturbs = [
  _Opt('喝了酒', 'Drank alcohol', 0),
  _Opt('睡前 6 小时内喝过咖啡/茶', 'Caffeine within 6h of bed', 1),
  _Opt('吃了宵夜或大餐', 'Late or heavy meal', 2),
  _Opt('做了剧烈运动', 'Intense workout', 3),
  _Opt('生病或身体不适', 'Sick or unwell', 4),
];
const List<String> _disturbKeys = ['alcohol', 'caffeine', 'latemeal', 'intense', 'sick'];

const int _kSteps = 7; // 0 睡眠时段 + 5 单选 + 1 多选

class _RecoveryQuizPageState extends State<RecoveryQuizPage> {
  int step = 0;
  TimeOfDay bed = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay wake = const TimeOfDay(hour: 7, minute: 0);
  final Map<int, int> answers = {}; // 题目下标(0..4) -> 选项 value
  final Set<int> disturb = {};
  bool submitting = false;

  /// 睡眠时长；跨午夜时自动补一天。
  int get sleepMin {
    final b = bed.hour * 60 + bed.minute;
    final w = wake.hour * 60 + wake.minute;
    final d = w - b;
    return d <= 0 ? d + 1440 : d;
  }

  String get sleepText {
    final m = sleepMin;
    return tr('${m ~/ 60} 小时 ${m % 60} 分', '${m ~/ 60}h ${m % 60}m');
  }

  bool get canNext {
    if (step == 0) return true;
    if (step == _kSteps - 1) return true; // 干扰因素可以一个都不选
    return answers.containsKey(step - 1);
  }

  void _next() {
    if (step < _kSteps - 1) {
      setState(() => step++);
    } else {
      _submit();
    }
  }

  void _back() {
    if (step > 0) {
      setState(() => step--);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _pickTime(bool isBed) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isBed ? bed : wake,
      helpText: isBed ? tr('昨晚几点睡的', 'When did you fall asleep') : tr('今早几点醒的', 'When did you wake up'),
    );
    if (picked != null && mounted) {
      setState(() => isBed ? bed = picked : wake = picked);
    }
  }

  Future<void> _submit() async {
    setState(() => submitting = true);
    final ok = await BodyStatusController.instance.submitQuiz(
      sleepMin: sleepMin,
      sleepQuality: answers[0] ?? 1,
      awakenings: answers[1] ?? 1,
      morning: answers[2] ?? 1,
      soreness: answers[3] ?? 1,
      stress: answers[4] ?? 1,
      disturb: disturb.map((i) => _disturbKeys[i]).toList(),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => submitting = false);
      showAppToast(context, tr('提交失败，请检查网络后重试', 'Submission failed, please retry'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = step == _kSteps - 1;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            StepBar(progress: (step + 1) / _kSteps, counter: '${step + 1} / $_kSteps', onBack: _back),
            const SizedBox(height: 30),
            Text(tr('今日恢复力', 'Today\'s recovery'),
                style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500)),
            const SizedBox(height: 8),
            Expanded(child: step == 0 ? _sleepStep() : (last ? _disturbStep() : _choiceStep())),
            PrimaryButton(
              submitting
                  ? tr('计算中…', 'Calculating…')
                  : (last ? tr('算出恢复力', 'Get my recovery') : tr('下一题', 'Next')),
              onTap: (canNext && !submitting) ? _next : null,
            ),
            const SizedBox(height: 22),
          ]),
        ),
      ),
    );
  }

  // ===== 步骤 0：昨晚几点睡 / 今早几点醒 =====
  Widget _sleepStep() => ListView(padding: EdgeInsets.zero, children: [
        Text(tr('昨晚睡了多久？', 'How long did you sleep?'), style: AppText.display(28)),
        const SizedBox(height: 8),
        Text(tr('这是唯一需要准确一点的一题', 'The one question worth getting right'),
            style: AppText.body(14, color: AppColors.pewter)),
        const SizedBox(height: 24),
        _timeRow(tr('几点睡的', 'Fell asleep'), bed, true),
        const SizedBox(height: 10),
        _timeRow(tr('几点醒的', 'Woke up'), wake, false),
        const SizedBox(height: 20),
        Center(
          child: Column(children: [
            Text(sleepText, style: AppText.numeral(34)),
            const SizedBox(height: 4),
            Text(tr('总睡眠时长', 'Total sleep'), style: AppText.body(12, color: AppColors.silver)),
          ]),
        ),
      ]);

  Widget _timeRow(String label, TimeOfDay t, bool isBed) => GestureDetector(
        onTap: () => _pickTime(isBed),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
          child: Row(children: [
            Expanded(child: Text(label, style: AppText.body(14.5, color: AppColors.carbon))),
            Text('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
                style: AppText.numeral(20)),
            const SizedBox(width: 8),
            const Icon(Icons.expand_more, size: 20, color: AppColors.pewter),
          ]),
        ),
      );

  // ===== 步骤 1-5：单选 =====
  Widget _choiceStep() {
    final q = _questions[step - 1];
    final picked = answers[step - 1];
    return ListView(padding: EdgeInsets.zero, children: [
      Text(tr(q.zh, q.en), style: AppText.display(28)),
      const SizedBox(height: 8),
      Text(tr(q.subZh, q.subEn), style: AppText.body(14, color: AppColors.pewter)),
      const SizedBox(height: 24),
      for (final o in q.options) ...[
        OptRow(tr(o.zh, o.en), picked == o.value, () {
          final at = step;
          setState(() => answers[at - 1] = o.value);
          // 单选点完即进入下一题，省掉一次点「下一题」。
          // 必须校验 step == at：延时内若用户已自行点了「下一题」，再跳一次会漏掉一题。
          Future.delayed(const Duration(milliseconds: 180), () {
            if (mounted && step == at && step < _kSteps - 1) setState(() => step++);
          });
        }),
        const SizedBox(height: 10),
      ],
    ]);
  }

  // ===== 步骤 6：干扰因素多选 =====
  Widget _disturbStep() => ListView(padding: EdgeInsets.zero, children: [
        Text(tr('昨天有这些吗？', 'Any of these yesterday?'), style: AppText.display(26)),
        const SizedBox(height: 8),
        Text(tr('可多选，没有就直接下一步', 'Select any that apply, or skip'),
            style: AppText.body(14, color: AppColors.pewter)),
        const SizedBox(height: 24),
        for (final o in _disturbs) ...[
          OptRow(tr(o.zh, o.en), disturb.contains(o.value), () {
            setState(() => disturb.contains(o.value) ? disturb.remove(o.value) : disturb.add(o.value));
          }),
          const SizedBox(height: 10),
        ],
      ]);
}
