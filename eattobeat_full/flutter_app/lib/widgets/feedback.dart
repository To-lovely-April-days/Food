import 'package:flutter/material.dart';
import '../theme/theme.dart';

/// 全局统一的提示与加载，风格与 App 一致（carbon 圆角浮层 / 电光蓝转圈）。

void showAppToast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.of(context);
  m.clearSnackBars();
  m.showSnackBar(SnackBar(
    content: Text(msg, textAlign: TextAlign.center,
        style: AppText.body(13.5, color: Colors.white)),
    backgroundColor: AppColors.carbon,
    behavior: SnackBarBehavior.floating,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.r)),
    margin: const EdgeInsets.fromLTRB(40, 0, 40, 40),
    duration: const Duration(milliseconds: 1600),
  ));
}

bool _loadingShown = false;

void showAppLoading(BuildContext context) {
  if (_loadingShown) return;
  _loadingShown = true;
  showDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withOpacity(0.25),
    useRootNavigator: true,
    builder: (_) => const _LoadingBox(),
  );
}

void hideAppLoading(BuildContext context) {
  if (!_loadingShown) return;
  _loadingShown = false;
  Navigator.of(context, rootNavigator: true).pop();
}

class _LoadingBox extends StatelessWidget {
  const _LoadingBox();
  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 86, height: 86,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Center(
            child: SizedBox(width: 30, height: 30,
                child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.accent)),
          ),
        ),
      );
}
