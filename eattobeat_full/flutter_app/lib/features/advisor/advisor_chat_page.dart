import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../models/models.dart';
import '../../theme/theme.dart';
import '../../widgets/components.dart';
import '../../i18n/l10n.dart';

/// AI 营养顾问 · 对话页。
/// 顾问只谈饮食、只做加法建议；问到病情/症状/用药会礼貌回到「怎么吃」并建议就医。
class AdvisorChatPage extends StatefulWidget {
  const AdvisorChatPage({super.key});
  @override
  State<AdvisorChatPage> createState() => _AdvisorChatPageState();
}

class _Msg {
  final String role; // user | assistant
  final String text;
  final bool refused;
  final String? cite;
  _Msg(this.role, this.text, {this.refused = false, this.cite});
}

class _AdvisorChatPageState extends State<AdvisorChatPage> {
  final _ctl = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  late List<String> _chips;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _chips = L10n.isEn
        ? ['How did I eat this week?', 'What should I add to a meal?', 'How to add more anti-inflammatory foods?']
        : ['我这周吃得怎么样？', '哪一餐该加点什么？', '怎么多补点抗炎食物？'];
    _msgs.add(_Msg('assistant', tr(
        '嗨，我是你的营养顾问 🥗\n我只聊「怎么吃」——不看病、不做诊断。想知道自己这周吃得怎么样，或者哪一餐该加点什么，问我就好。',
        "Hi, I'm your nutrition advisor 🥗\nI only chat about how to eat — no diagnosis. Ask me how you ate this week, or what to add to a meal.")));
  }

  @override
  void dispose() { _ctl.dispose(); _scroll.dispose(); super.dispose(); }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(String text) async {
    text = text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _msgs.add(_Msg('user', text));
      _sending = true;
      _ctl.clear();
    });
    _scrollDown();
    // 上下文 = 当前这条之前的历史（后端会单独附上当前消息），取最近 6 条
    final prior = _msgs.sublist(0, _msgs.length - 1);
    final history = prior
        .sublist(prior.length > 6 ? prior.length - 6 : 0)
        .map((m) => {'role': m.role, 'text': m.text})
        .toList();
    try {
      final r = await ApiClient.instance.advisorChat(text, history, lang: L10n.apiLang);
      if (!mounted) return;
      setState(() {
        _msgs.add(_Msg('assistant', r.text, refused: r.refused, cite: r.cite));
        if (r.chips.isNotEmpty) _chips = r.chips;
        _sending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _msgs.add(_Msg('assistant', tr('网络有点慢，稍后再问我一次吧。', 'Network is slow — try asking again in a moment.')));
        _sending = false;
      });
    }
    _scrollDown();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(children: [
          // 顶栏
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Row(children: [
              BackChevron(onTap: () => Navigator.of(context).maybePop()),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('营养顾问', 'Nutrition Advisor'), style: AppText.body(16, color: AppColors.carbon, w: FontWeight.w600)),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 5, height: 5, margin: const EdgeInsets.only(right: 5),
                      decoration: const BoxDecoration(color: Color(0xFF00B386), shape: BoxShape.circle)),
                  Text(tr('基于你的记录 · 不做诊断', 'Based on your logs · no diagnosis'),
                      style: AppText.body(11, color: const Color(0xFF00B386))),
                ]),
              ]),
            ]),
          ),
          const HairLine(),
          // 消息流
          Expanded(child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            itemCount: _msgs.length + (_sending ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == _msgs.length) return const _TypingBubble();
              return _bubble(_msgs[i]);
            },
          )),
          // 快捷追问
          if (_chips.isNotEmpty && !_sending)
            SizedBox(height: 40, child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final c in _chips) Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ActionChip(
                    label: Text(c, style: AppText.body(12, color: AppColors.graphite)),
                    backgroundColor: AppColors.ash,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    onPressed: () => _send(c),
                  ),
                ),
              ],
            )),
          // 输入栏
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(children: [
              Expanded(child: Container(
                decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(22)),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _ctl,
                  minLines: 1, maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  style: AppText.body(14, color: AppColors.carbon),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: tr('问问怎么吃…', 'Ask about how to eat…'),
                    hintStyle: AppText.body(14, color: AppColors.silver),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              )),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: _sending ? null : () => _send(_ctl.text),
                child: Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: _sending ? AppColors.pale : AppColors.carbon,
                    shape: BoxShape.circle),
                  child: const Icon(Icons.arrow_upward, color: AppColors.white, size: 20),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bubble(_Msg m) {
    final isUser = m.role == 'user';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isUser ? AppColors.carbon : (m.refused ? const Color(0xFFFBF4EA) : AppColors.ash),
              border: m.refused ? Border.all(color: const Color(0xFFF0E1C8)) : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isUser ? 16 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 16),
              ),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 红线兜底护栏标题
              if (m.refused) Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline, size: 15, color: _amber),
                  const SizedBox(width: 6),
                  Text(tr('这个我不能替你判断', "I can't judge that for you"),
                      style: AppText.body(12, color: _amber, w: FontWeight.w600)),
                ]),
              ),
              // 正文（解析 **加粗**）
              Text.rich(TextSpan(children: _spans(m.text,
                  AppText.body(14, color: isUser ? AppColors.white : AppColors.carbon).copyWith(height: 1.55))),
              ),
              // 转介药丸（仅红线）
              if (m.refused) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: const Color(0xFFEDE3D0)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.local_hospital_outlined, size: 14, color: AppColors.carbon),
                    const SizedBox(width: 6),
                    Text(tr('建议尽快去医院查一下', 'Please see a doctor soon'),
                        style: AppText.body(12.5, color: AppColors.carbon, w: FontWeight.w500)),
                  ]),
                ),
              ),
              // 依据小卡（仅正常回答）
              if (!m.refused && (m.cite?.isNotEmpty ?? false)) Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white, borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.cloud),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.bar_chart, size: 12, color: AppColors.pewter),
                    const SizedBox(width: 4),
                    Text(m.cite!, style: AppText.body(11, color: AppColors.pewter)),
                  ]),
                ),
              ),
            ]),
          )),
        ],
      ),
    );
  }

  static const _amber = Color(0xFFC77D2E);

  // 解析 **加粗**（加粗部分用强调蓝，贴近设计里的高亮食物名）
  List<InlineSpan> _spans(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*', dotAll: true);
    int i = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start), style: base));
      spans.add(TextSpan(text: m.group(1),
          style: base.copyWith(fontWeight: FontWeight.w700, color: AppColors.accent)));
      i = m.end;
    }
    if (i < text.length) spans.add(TextSpan(text: text.substring(i), style: base));
    if (spans.isEmpty) spans.add(TextSpan(text: text, style: base));
    return spans;
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();
  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Align(alignment: Alignment.centerLeft, child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(16)),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (i) {
            final t = ((_c.value + i * 0.2) % 1.0);
            final o = 0.3 + 0.7 * (t < .5 ? t * 2 : (1 - t) * 2);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: Opacity(opacity: o, child: Container(
                width: 6, height: 6,
                decoration: const BoxDecoration(color: AppColors.silver, shape: BoxShape.circle),
              )),
            );
          })),
        ),
      )),
    );
  }
}
