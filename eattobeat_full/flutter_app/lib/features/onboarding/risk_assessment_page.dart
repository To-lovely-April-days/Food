import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import 'risk_result_page.dart';

class RiskAssessmentPage extends StatefulWidget {
  final VoidCallback onDone;
  const RiskAssessmentPage({super.key, required this.onDone});
  @override
  State<RiskAssessmentPage> createState() => _RiskAssessmentPageState();
}

class _RiskAssessmentPageState extends State<RiskAssessmentPage> {
  RiskAssessment? data;
  int index = 0;
  final Map<int, int> answers = {}; // questionId -> optionIndex
  bool submitting = false;

  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    try { final d = await ApiClient.instance.riskQuestions(); if (mounted) setState(() => data = d); } catch (_) {}
  }

  List<RiskQuestion> get qs => data?.questions ?? [];

  void _next() {
    if (index < qs.length - 1) { setState(() => index++); }
    else { _submit(); }
  }
  void _back() {
    if (index > 0) { setState(() => index--); } else { Navigator.pop(context); }
  }

  Future<void> _submit() async {
    setState(() => submitting = true);
    try {
      final payload = answers.entries
          .map((e) => {'questionId': e.key, 'optionIndex': e.value}).toList();
      final result = await ApiClient.instance.scoreRisk(payload);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (_) => RiskResultPage(result: result, onDone: widget.onDone)));
    } catch (_) {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (data == null || qs.isEmpty) {
      return const Scaffold(backgroundColor: AppColors.white,
          body: Center(child: CircularProgressIndicator(color: AppColors.accent)));
    }
    final q = qs[index];
    final picked = answers[q.id];
    final canNext = picked != null;
    final last = index == qs.length - 1;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            StepBar(progress: (index + 1) / qs.length,
                counter: '${index + 1} / ${qs.length}', onBack: _back),
            const SizedBox(height: 30),
            Text('健康风险评估', style: AppText.body(13, color: AppColors.accent, w: FontWeight.w500)),
            const SizedBox(height: 8),
            Text(q.title, style: AppText.display(q.title.length > 12 ? 24 : 28)),
            if (q.sub != null) ...[
              const SizedBox(height: 8),
              Text(q.sub!, style: AppText.body(14, color: AppColors.pewter)),
            ],
            const SizedBox(height: 24),
            Expanded(child: ListView.separated(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              itemCount: q.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => OptRow(q.options[i].label, picked == i,
                  () => setState(() => answers[q.id] = i)),
            )),
            PrimaryButton(
              submitting ? '评估中…' : (last ? '查看结果' : '下一题'),
              onTap: (canNext && !submitting) ? _next : null,
            ),
            const SizedBox(height: 22),
          ]),
        ),
      ),
    );
  }
}
