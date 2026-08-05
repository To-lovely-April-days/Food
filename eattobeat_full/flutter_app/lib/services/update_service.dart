import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api/api_client.dart';
import '../models/models.dart';
import '../theme/theme.dart';
import '../widgets/feedback.dart';

/// 应用更新：开屏检查一次，有更新弹一次；用户点「稍后」后不再强弹，
/// 改为在「我的 · 检查更新」处显示红点。强制更新（低于 minBuild）始终弹出。
class UpdateService {
  static const _kDismissedBuild = 'update_dismissed_build';

  /// 是否有可用更新（决定「检查更新」红点是否显示）。
  static final ValueNotifier<bool> hasUpdate = ValueNotifier(false);
  static AppVersionInfo? latest;
  static bool forceUpdate = false;

  /// 检查更新；有更新返回 info 并置 hasUpdate=true，否则返回 null。
  static Future<AppVersionInfo?> check() async {
    try {
      final info = await ApiClient.instance.appVersion();
      final pkg = await PackageInfo.fromPlatform();
      final cur = int.tryParse(pkg.buildNumber) ?? 0;
      if (info.build > cur) {
        latest = info;
        forceUpdate = cur < info.minBuild;
        hasUpdate.value = true;
        return info;
      }
    } catch (_) {}
    latest = null;
    forceUpdate = false;
    hasUpdate.value = false;
    return null;
  }

  static Future<bool> _dismissed(int build) async {
    final sp = await SharedPreferences.getInstance();
    return sp.getInt(_kDismissedBuild) == build;
  }

  static Future<void> _markDismissed(int build) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt(_kDismissedBuild, build);
  }

  /// 开屏自动检查：有更新且（强制 或 本版本未被「稍后」过）时弹一次。
  static Future<void> autoCheck(BuildContext context) async {
    final info = await check();
    if (info == null || !context.mounted) return;
    if (forceUpdate || !await _dismissed(info.build)) {
      if (context.mounted) showUpdateDialog(context, info, force: forceUpdate);
    }
  }
}

/// 更新弹窗（开屏自动 / 手动检查共用）。点「稍后」记为已忽略该版本（保留红点）。
void showUpdateDialog(BuildContext context, AppVersionInfo info, {required bool force}) {
  showDialog(
    context: context,
    barrierDismissible: !force,
    builder: (ctx) => PopScope(
      canPop: !force,
      child: AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('发现新版本 v${info.version}',
            style: AppText.body(17, color: AppColors.carbon, w: FontWeight.w600)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (info.notes.isNotEmpty)
            Text(info.notes, style: AppText.body(14, color: AppColors.pewter).copyWith(height: 1.6)),
          if (force) ...[
            const SizedBox(height: 12),
            Text('这是一次必要更新，请更新后继续使用。', style: AppText.body(12.5, color: AppColors.accent)),
          ],
        ]),
        actions: [
          if (!force)
            TextButton(
              onPressed: () {
                UpdateService._markDismissed(info.build); // 记住「稍后」，之后只在检查更新处显红点
                Navigator.pop(ctx);
              },
              child: Text('稍后', style: AppText.body(15, color: AppColors.pewter)),
            ),
          TextButton(
            onPressed: () async {
              if (info.downloadUrl.isEmpty) { showAppToast(context, '下载链接未配置'); return; }
              final url = Uri.parse(info.downloadUrl);
              if (await canLaunchUrl(url)) {
                await launchUrl(url, mode: LaunchMode.externalApplication);
              } else if (context.mounted) {
                showAppToast(context, '无法打开下载链接');
              }
            },
            child: Text('立即更新', style: AppText.body(15, color: AppColors.accent, w: FontWeight.w600)),
          ),
        ],
      ),
    ),
  );
}
