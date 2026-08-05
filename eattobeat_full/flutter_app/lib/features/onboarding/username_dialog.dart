import 'package:flutter/material.dart';
import '../../api/api_client.dart';
import '../../theme/theme.dart';
import '../../widgets/feedback.dart';

bool _usernamePrompting = false; // 防止多处同时弹出

/// 手机号登录后若没有用户名，强制弹出设置（不可关闭），带 AI 骰子随机起名。
/// 返回是否最终拥有用户名。
Future<bool> ensureUsername(BuildContext context) async {
  if (_usernamePrompting) return false;
  _usernamePrompting = true; // 立刻上锁，避免并发调用时弹出两个对话框
  try {
    String? name;
    try {
      name = await ApiClient.instance.fetchUsername();
    } catch (_) {
      return false; // 取不到就不打扰
    }
    if (name != null) return true;
    if (!context.mounted) return false;
    final set = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const UsernameDialog(force: true),
    );
    return set == true;
  } finally {
    _usernamePrompting = false;
  }
}

/// 在「我的」里编辑用户名（可取消，预填当前名字）。返回新名字或 null。
Future<String?> editUsername(BuildContext context, String? current) async {
  return showDialog<String>(
    context: context,
    builder: (_) => UsernameDialog(force: false, initial: current),
  );
}

class UsernameDialog extends StatefulWidget {
  final bool force;
  final String? initial;
  const UsernameDialog({super.key, this.force = true, this.initial});
  @override
  State<UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<UsernameDialog> {
  final _c = TextEditingController();
  bool _busy = false;
  bool _rolling = false;
  bool _userEdited = false; // 用户是否手动输入过

  @override
  void initState() {
    super.initState();
    if (widget.initial != null && widget.initial!.isNotEmpty) {
      _c.text = widget.initial!;
    } else {
      _roll(auto: true); // 没有初始名字时，进来先给个 AI 名字
    }
  }

  @override
  void dispose() { _c.dispose(); super.dispose(); }

  Future<void> _roll({bool auto = false}) async {
    setState(() => _rolling = true);
    try {
      final n = await ApiClient.instance.suggestUsername();
      // 自动起名返回慢时，用户可能已经手动输入，此时不要覆盖
      if (mounted && n.isNotEmpty && !(auto && _userEdited)) _c.text = n;
    } catch (_) {}
    if (mounted) setState(() => _rolling = false);
  }

  Future<void> _save() async {
    final name = _c.text.trim();
    if (name.isEmpty) { showAppToast(context, '请输入用户名'); return; }
    if (name.length > 12) { showAppToast(context, '用户名不超过 12 个字'); return; }
    setState(() => _busy = true);
    try {
      await ApiClient.instance.setUsername(name);
      if (mounted) Navigator.pop(context, widget.force ? true : name);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !widget.force,
        child: Dialog(
          backgroundColor: AppColors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('给自己起个名字', style: AppText.body(18, color: AppColors.carbon, w: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('饭圈里大家会看到这个名字。点骰子让 AI 随机来一个。',
                  style: AppText.body(13, color: AppColors.pewter).copyWith(height: 1.5)),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: Container(
                  height: 48, padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                  child: TextField(
                    controller: _c,
                    maxLength: 12,
                    onChanged: (_) => _userEdited = true,
                    style: AppText.body(15, color: AppColors.carbon),
                    decoration: const InputDecoration(
                        counterText: '', border: InputBorder.none, isCollapsed: true, hintText: '输入用户名'),
                  ),
                )),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: _rolling ? null : _roll,
                  child: Container(
                    width: 48, height: 48,
                    decoration: BoxDecoration(color: AppColors.ash, borderRadius: BorderRadius.circular(AppRadius.r)),
                    child: _rolling
                        ? const Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.casino_outlined, size: 22, color: AppColors.accent),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, height: 46, child: TextButton(
                onPressed: _busy ? null : _save,
                style: TextButton.styleFrom(backgroundColor: AppColors.accent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.r))),
                child: Text(_busy ? '保存中…' : '就用这个名字',
                    style: AppText.body(15, color: Colors.white, w: FontWeight.w500)),
              )),
            ]),
          ),
        ),
      );
}
