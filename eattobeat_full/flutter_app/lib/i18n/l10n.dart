import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 轻量 i18n：行内双语。把硬编码中文换成 tr('中文','English') 即可。
/// 全局 lang 变化时，App 根部监听并整树重建。
enum AppLang { zh, en }

class L10n {
  L10n._();
  static final ValueNotifier<AppLang> lang = ValueNotifier(AppLang.zh);
  static const _k = 'app_lang';

  static bool get isEn => lang.value == AppLang.en;

  static Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    lang.value = (sp.getString(_k) == 'en') ? AppLang.en : AppLang.zh;
  }

  static Future<void> set(AppLang l) async {
    lang.value = l;
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_k, l == AppLang.en ? 'en' : 'zh');
  }

  static Future<void> toggle() => set(isEn ? AppLang.zh : AppLang.en);

  /// 传给后端的语言标记（对话顾问按此用英文/中文回答）。
  static String get apiLang => isEn ? 'en' : 'zh';
}

/// 行内双语取词。
String tr(String zh, String en) => L10n.isEn ? en : zh;

/// 人格名 · 中→英（证件卡 / 周报）。
const Map<String, String> kPersonaNameEn = {
  'berry': 'Berry Anti-Inflam Beast',
  'sugar': 'Sugar-Control Hardliner',
  'microbiome': 'Microbiome Rancher',
  'omega': 'Deep-Sea Omega Noble',
  'leafy': 'Leafy-Green Machine',
  'darkhorse': 'Comeback Dark Horse',
  'steady': 'Steady Old Hand',
  'chill': 'Chill but Happy',
};

/// 按当前语言取人格名（en 未命中则回退后端中文名）。
String personaName(String key, String zhName) =>
    L10n.isEn ? (kPersonaNameEn[key] ?? zhName) : zhName;
