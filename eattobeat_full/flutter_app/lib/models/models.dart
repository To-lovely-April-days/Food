import 'package:flutter/material.dart';
import '../i18n/l10n.dart';

/// 5 大健康防御系统。
enum DefenseSystem { angiogenesis, regeneration, microbiome, dna, immunity }

extension DefenseSystemX on DefenseSystem {
  static DefenseSystem parse(String s) =>
      DefenseSystem.values.firstWhere((e) => e.name == s, orElse: () => DefenseSystem.immunity);

  String get nameCn => switch (this) {
        DefenseSystem.angiogenesis => '血管生成',
        DefenseSystem.regeneration => '细胞再生',
        DefenseSystem.microbiome => '肠道菌群',
        DefenseSystem.dna => 'DNA 保护',
        DefenseSystem.immunity => '免疫系统',
      };
  String get short => switch (this) {
        DefenseSystem.angiogenesis => '血管',
        DefenseSystem.regeneration => '再生',
        DefenseSystem.microbiome => '菌群',
        DefenseSystem.dna => 'DNA',
        DefenseSystem.immunity => '免疫',
      };
  /// 系统名（跟随语言）。
  String get nameL => L10n.isEn
      ? switch (this) {
          DefenseSystem.angiogenesis => 'Angiogenesis',
          DefenseSystem.regeneration => 'Regeneration',
          DefenseSystem.microbiome => 'Microbiome',
          DefenseSystem.dna => 'DNA Protection',
          DefenseSystem.immunity => 'Immunity',
        }
      : nameCn;
  String get shortL => L10n.isEn
      ? switch (this) {
          DefenseSystem.angiogenesis => 'Vessels',
          DefenseSystem.regeneration => 'Repair',
          DefenseSystem.microbiome => 'Gut',
          DefenseSystem.dna => 'DNA',
          DefenseSystem.immunity => 'Immune',
        }
      : short;
  String get descL => L10n.isEn
      ? switch (this) {
          DefenseSystem.angiogenesis => 'Starve lesions, boost tissue healing',
          DefenseSystem.regeneration => 'Activate stem cells, repair tissue',
          DefenseSystem.microbiome => 'Feed good bacteria, balance the gut',
          DefenseSystem.dna => 'Protect and repair DNA damage',
          DefenseSystem.immunity => 'Strengthen immune surveillance',
        }
      : desc;
  String get desc => switch (this) {
        DefenseSystem.angiogenesis => '饿死病灶供血，促进组织愈合',
        DefenseSystem.regeneration => '激活干细胞，修复受损组织',
        DefenseSystem.microbiome => '滋养有益菌，平衡肠道生态',
        DefenseSystem.dna => '保护并修复 DNA 损伤',
        DefenseSystem.immunity => '增强免疫监视与防御',
      };
  IconData get icon => switch (this) {
        DefenseSystem.angiogenesis => Icons.water_drop_outlined,
        DefenseSystem.regeneration => Icons.autorenew,
        DefenseSystem.microbiome => Icons.bubble_chart_outlined,
        DefenseSystem.dna => Icons.biotech_outlined,
        DefenseSystem.immunity => Icons.shield_outlined,
      };
  /// 系统主色（用于今日页 tint 圆底）。
  Color get color => switch (this) {
        DefenseSystem.angiogenesis => const Color(0xFF0B3E97),
        DefenseSystem.regeneration => const Color(0xFF3E8FD0),
        DefenseSystem.microbiome => const Color(0xFF00B386),
        DefenseSystem.dna => const Color(0xFFED59A3),
        DefenseSystem.immunity => const Color(0xFF1989FA),
      };
}

// ---- 食谱（源自原书第16章） ----
class RecipeListItem {
  final String id, name, time, cook, mainIngredient, intro;
  final List<DefenseSystem> systems;
  RecipeListItem(this.id, this.name, this.time, this.cook, this.mainIngredient, this.intro, this.systems);
  factory RecipeListItem.fromJson(Map<String, dynamic> j) => RecipeListItem(
        j['id'], j['name'] ?? '', j['time'] ?? '', j['cook'] ?? '', j['mainIngredient'] ?? '',
        j['intro'] ?? '',
        ((j['systems'] ?? []) as List).map((e) => DefenseSystemX.parse(e)).toList(),
      );
}

class RecipeIngredient {
  final String name, amount;
  RecipeIngredient(this.name, this.amount);
  factory RecipeIngredient.fromJson(Map<String, dynamic> j) =>
      RecipeIngredient(j['name'] ?? '', j['amount'] ?? '');
}

class Recipe {
  final String id, name, servings, time, cook, mainIngredient, intro, why;
  final List<DefenseSystem> systems;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;
  Recipe(this.id, this.name, this.servings, this.time, this.cook, this.mainIngredient,
      this.intro, this.why, this.systems, this.ingredients, this.steps);
  factory Recipe.fromJson(Map<String, dynamic> j) => Recipe(
        j['id'], j['name'] ?? '', j['servings'] ?? '', j['time'] ?? '', j['cook'] ?? '',
        j['mainIngredient'] ?? '', j['intro'] ?? '', j['why'] ?? '',
        ((j['systems'] ?? []) as List).map((e) => DefenseSystemX.parse(e)).toList(),
        ((j['ingredients'] ?? []) as List).map((e) => RecipeIngredient.fromJson(e)).toList(),
        ((j['steps'] ?? []) as List).cast<String>(),
      );
}

class SystemTag {
  final DefenseSystem system;
  final String? effect; // anti | pro | null
  final String? strength;
  SystemTag(this.system, this.effect, this.strength);
  factory SystemTag.fromJson(Map<String, dynamic> j) =>
      SystemTag(DefenseSystemX.parse(j['system']), j['effect'], j['strength']);
}

class FoodListItem {
  final String id, nameCn;
  final String? nameEn, category;
  final List<SystemTag> systems;
  FoodListItem(this.id, this.nameCn, this.nameEn, this.category, this.systems);
  factory FoodListItem.fromJson(Map<String, dynamic> j) => FoodListItem(
        j['id'], j['nameCn'], j['nameEn'], j['category'],
        ((j['systems'] ?? []) as List).map((e) => SystemTag.fromJson(e)).toList(),
      );
  List<DefenseSystem> get systemSet => systems.map((t) => t.system).toSet().toList();
  /// 名字（跟随语言，英文缺失时回退中文）。
  String get nameL => L10n.isEn && (nameEn?.trim().isNotEmpty ?? false) ? nameEn! : nameCn;
}

class FoodPage {
  final int total;
  final List<FoodListItem> items;
  FoodPage(this.total, this.items);
  factory FoodPage.fromJson(Map<String, dynamic> j) =>
      FoodPage(j['total'] ?? 0, ((j['items'] ?? []) as List).map((e) => FoodListItem.fromJson(e)).toList());
}

class Evidence {
  final String study;
  final String? institution, sample;
  final String finding;
  final int? refNote;
  Evidence(this.study, this.institution, this.sample, this.finding, this.refNote);
  factory Evidence.fromJson(Map<String, dynamic> j) =>
      Evidence(j['study'] ?? '研究', j['institution'], j['sample'], j['finding'] ?? '', j['refNote']);
}

class Dosage {
  final String dose;
  final String? disease;
  final bool estimated;
  Dosage(this.dose, this.disease, this.estimated);
  factory Dosage.fromJson(Map<String, dynamic> j) =>
      Dosage(j['dose'] ?? '', j['disease'], j['estimated'] ?? false);
}

class Food {
  final String id, nameCn, why;
  final String? nameEn, category, coverage;
  final List<String> aliases, bioactives, cautions;
  final List<SystemTag> systems;
  final List<Evidence> evidence;
  final List<Dosage> dosages;
  Food({
    required this.id, required this.nameCn, required this.why,
    this.nameEn, this.category, this.coverage,
    required this.aliases, required this.bioactives, required this.cautions,
    required this.systems, required this.evidence, required this.dosages,
  });
  factory Food.fromJson(Map<String, dynamic> j) => Food(
        id: j['id'], nameCn: j['nameCn'], why: j['why'] ?? '',
        nameEn: j['nameEn'], category: j['category'], coverage: j['coverage'],
        aliases: ((j['aliases'] ?? []) as List).cast<String>(),
        bioactives: ((j['bioactives'] ?? []) as List).cast<String>(),
        cautions: ((j['cautions'] ?? []) as List).cast<String>(),
        systems: ((j['systems'] ?? []) as List).map((e) => SystemTag.fromJson(e)).toList(),
        evidence: ((j['evidence'] ?? []) as List).map((e) => Evidence.fromJson(e)).toList(),
        dosages: ((j['dosages'] ?? []) as List).map((e) => Dosage.fromJson(e)).toList(),
      );
  /// 名字（跟随语言，英文缺失时回退中文）。
  String get nameL => L10n.isEn && (nameEn?.trim().isNotEmpty ?? false) ? nameEn! : nameCn;
}

// ---- 画像 ----
class SystemWeight {
  final DefenseSystem system;
  final double weight;
  final String level;
  SystemWeight(this.system, this.weight, this.level);
  bool get isFocus => level == 'focus';
  factory SystemWeight.fromJson(Map<String, dynamic> j) =>
      SystemWeight(DefenseSystemX.parse(j['system']), (j['weight'] as num).toDouble(), j['level'] ?? 'balanced');
}

class ProfileResponse {
  final String id;
  final List<SystemWeight> systemWeights;
  final List<String> exclusions, recommendedFoodIds;
  ProfileResponse(this.id, this.systemWeights, this.exclusions, this.recommendedFoodIds);
  factory ProfileResponse.fromJson(Map<String, dynamic> j) => ProfileResponse(
        j['id'],
        ((j['systemWeights'] ?? []) as List).map((e) => SystemWeight.fromJson(e)).toList(),
        ((j['exclusions'] ?? []) as List).cast<String>(),
        ((j['recommendedFoodIds'] ?? []) as List).cast<String>(),
      );
}

// ---- 每日 ----
class RingState {
  final DefenseSystem system;
  final bool filled;
  RingState(this.system, this.filled);
  factory RingState.fromJson(Map<String, dynamic> j) =>
      RingState(DefenseSystemX.parse(j['system']), j['filled'] ?? false);
}

class LogItem {
  final String id, foodId, nameCn, time;
  final String? meal;
  final List<DefenseSystem> systems;
  final bool inLibrary;
  final String? source; // 'circle' 表示由饭圈同步而来
  final int? score;     // 饭圈同步时的健康评分
  LogItem(this.id, this.foodId, this.nameCn, this.time, this.meal, this.systems, this.inLibrary,
      {this.source, this.score});
  bool get fromCircle => source == 'circle';
  factory LogItem.fromJson(Map<String, dynamic> j) => LogItem(
        j['id'], j['foodId'], j['nameCn'], j['time'], j['meal'],
        ((j['systems'] ?? []) as List).map((e) => DefenseSystemX.parse(e)).toList(),
        j['inLibrary'] ?? true,
        source: j['source'], score: j['score'],
      );
}

/// 三餐 + 加餐分组顺序
const List<String> mealOrder = ['早餐', '午餐', '加餐', '晚餐'];

/// 把一条记录归入分组：优先用后端 meal（规范值），否则按记录时间推断。
String mealGroupOf(LogItem l) {
  const canonical = {'早餐', '午餐', '加餐', '晚餐'};
  final m = l.meal;
  if (m != null && canonical.contains(m)) return m;
  if (m == '上午' || m == '下午' || m == '夜宵') return '加餐';
  final parts = l.time.split(':');
  final h = int.tryParse(parts.first) ?? 12;
  final min = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
  final t = h * 60 + min;
  if (t < 10 * 60 + 30) return '早餐';
  if (t < 14 * 60) return '午餐';
  if (t < 17 * 60) return '加餐';
  if (t < 21 * 60) return '晚餐';
  return '加餐';
}

class Suggestion {
  final DefenseSystem? system;
  final List<String> foodIds;
  Suggestion(this.system, this.foodIds);
  factory Suggestion.fromJson(Map<String, dynamic> j) => Suggestion(
        j['system'] == null ? null : DefenseSystemX.parse(j['system']),
        ((j['foodIds'] ?? []) as List).cast<String>(),
      );
}

class DaySummary {
  final String date;
  final List<DefenseSystem> coveredSystems;
  final int coverageCount;
  final List<RingState> rings;
  final List<LogItem> logs;
  final Suggestion suggestions;
  DaySummary(this.date, this.coveredSystems, this.coverageCount, this.rings, this.logs, this.suggestions);
  factory DaySummary.fromJson(Map<String, dynamic> j) => DaySummary(
        j['date'],
        ((j['coveredSystems'] ?? []) as List).map((e) => DefenseSystemX.parse(e)).toList(),
        j['coverageCount'] ?? 0,
        ((j['rings'] ?? []) as List).map((e) => RingState.fromJson(e)).toList(),
        ((j['logs'] ?? []) as List).map((e) => LogItem.fromJson(e)).toList(),
        Suggestion.fromJson(j['suggestions'] ?? {}),
      );
}

// ---- 洞察 ----
class DayBar {
  final String label, date;
  final double coverage;
  DayBar(this.label, this.date, this.coverage);
  factory DayBar.fromJson(Map<String, dynamic> j) =>
      DayBar(j['label'], j['date'], (j['coverage'] as num).toDouble());
}

class WeekInsights {
  final List<DayBar> days;
  final double avgCoverage, avgPerDay, deltaVsLastWeek;
  final int metDays, streak;
  final DefenseSystem? topSystem;
  WeekInsights(this.days, this.avgCoverage, this.avgPerDay, this.deltaVsLastWeek, this.metDays, this.streak, this.topSystem);
  factory WeekInsights.fromJson(Map<String, dynamic> j) => WeekInsights(
        ((j['days'] ?? []) as List).map((e) => DayBar.fromJson(e)).toList(),
        (j['avgCoverage'] as num).toDouble(),
        (j['avgPerDay'] as num).toDouble(),
        (j['deltaVsLastWeek'] as num).toDouble(),
        j['metDays'] ?? 0,
        j['streak'] ?? 0,
        j['topSystem'] == null ? null : DefenseSystemX.parse(j['topSystem']),
      );
}

/// 饭圈 · 作者。
class CircleAuthor {
  final String id, name;
  final bool hasAvatar, followed;
  final String? profile;
  CircleAuthor(this.id, this.name, this.hasAvatar, this.followed, this.profile);
  factory CircleAuthor.fromJson(Map<String, dynamic> j) => CircleAuthor(
        j['id'] ?? '', j['name'] ?? '美食家', j['hasAvatar'] ?? false, j['followed'] ?? false, j['profile']);
}

/// 饭圈 · 单项评分依据（每一分都讲得出依据）。
class MetricEvidence {
  final String key, display, why;
  final int value, pct;
  final bool good;
  MetricEvidence(this.key, this.value, this.display, this.pct, this.why, this.good);
  factory MetricEvidence.fromJson(Map<String, dynamic> j) => MetricEvidence(
        j['key'] ?? '', j['value'] ?? 0, j['display'] ?? '', j['pct'] ?? 0, j['why'] ?? '', j['good'] ?? false);
  /// 显示值：纤维/升糖用文字（高/中/低），其余用数字。
  String get show => display.isNotEmpty ? display : '$value';
}

/// 饭圈 · 帖子（含证据导向营养评分）。
class CirclePost {
  final String id;
  final CircleAuthor author;
  final String foodName, caption;
  final List<DefenseSystem> systems;
  final String? topic;
  final int health, antiInflam, antiOxidant, likeCount, commentCount, beat;
  final String fiber, glycemic, grade, why, createdAt, formula;
  final List<MetricEvidence> metrics;
  final List<String> ingredients;
  bool liked;
  int likes;
  final bool hasImage;
  CirclePost(this.id, this.author, this.foodName, this.caption, this.systems, this.topic,
      this.health, this.antiInflam, this.antiOxidant, this.fiber, this.glycemic, this.grade,
      this.why, this.likeCount, this.commentCount, this.liked, this.hasImage, this.createdAt,
      this.beat, this.metrics, this.formula, this.ingredients)
      : likes = likeCount;
  factory CirclePost.fromJson(Map<String, dynamic> j) => CirclePost(
        j['id'] ?? '', CircleAuthor.fromJson(j['author'] ?? {}),
        j['foodName'] ?? '', j['caption'] ?? '',
        ((j['systems'] ?? []) as List).map((e) => DefenseSystemX.parse(e)).toList(),
        j['topic'],
        j['health'] ?? 0, j['antiInflam'] ?? 0, j['antiOxidant'] ?? 0,
        j['fiber'] ?? '中', j['glycemic'] ?? '中', j['grade'] ?? '良', j['why'] ?? '',
        j['likeCount'] ?? 0, j['commentCount'] ?? 0, j['liked'] ?? false,
        j['hasImage'] ?? false, j['createdAt'] ?? '',
        j['beat'] ?? 0,
        ((j['metrics'] ?? []) as List).map((e) => MetricEvidence.fromJson(e)).toList(),
        j['formula'] ?? '',
        ((j['ingredients'] ?? []) as List).map((e) => e.toString()).toList());
}

/// 饭圈 · 评论。
class CircleComment {
  final int id;
  final CircleAuthor author;
  final String text, createdAt;
  final int likeCount;
  CircleComment(this.id, this.author, this.text, this.likeCount, this.createdAt);
  factory CircleComment.fromJson(Map<String, dynamic> j) => CircleComment(
        j['id'] ?? 0, CircleAuthor.fromJson(j['author'] ?? {}),
        j['text'] ?? '', j['likeCount'] ?? 0, j['createdAt'] ?? '');
}

/// 身体状态 · 恢复力（来自可穿戴 + 服务端计算）。
class BodyStatus {
  final bool hasData;
  final String date, word, confidence;
  final int recovery, delta, baselineDays;
  final int? sleepMin, deepMin, restingHr, restingHrDelta, spo2, steps;
  final String source;               // watch / manual：恢复力由哪条路径算出
  final int? sleepQuality, morning;  // 答题录入的两项，用于卡片展示
  BodyStatus(this.hasData, this.date, this.recovery, this.word, this.delta,
      this.sleepMin, this.deepMin, this.restingHr, this.restingHrDelta,
      this.spo2, this.steps, this.confidence, this.baselineDays,
      {this.source = 'manual', this.sleepQuality, this.morning});
  factory BodyStatus.fromJson(Map<String, dynamic> j) => BodyStatus(
        j['hasData'] ?? false, j['date'] ?? '', j['recovery'] ?? 0, j['word'] ?? '', j['delta'] ?? 0,
        j['sleepMin'], j['deepMin'], j['restingHr'], j['restingHrDelta'],
        j['spo2'], j['steps'], j['confidence'] ?? 'low', j['baselineDays'] ?? 0,
        source: j['source'] ?? 'manual', sleepQuality: j['sleepQuality'], morning: j['morning']);

  /// 主观量表两项的短语（卡片展示用）。索引与后端取值一致：越大越好。
  static const List<String> _qualityZh = ['很差', '一般', '还不错', '很沉很香'];
  static const List<String> _qualityEn = ['Poor', 'So-so', 'Good', 'Deep'];
  static const List<String> _morningZh = ['很疲惫', '有点昏沉', '还行', '神清气爽'];
  static const List<String> _morningEn = ['Exhausted', 'Groggy', 'Okay', 'Refreshed'];
  static String _pick(int? i, List<String> zh, List<String> en) =>
      i != null && i >= 0 && i < zh.length ? tr(zh[i], en[i]) : '--';
  String get qualityText => _pick(sleepQuality, _qualityZh, _qualityEn);
  String get morningText => _pick(morning, _morningZh, _morningEn);

  String get sleepText {
    if (sleepMin == null) return '--';
    final h = sleepMin! ~/ 60, m = sleepMin! % 60;
    return '${h}h${m.toString().padLeft(2, '0')}m';
  }
  String get deltaText => delta > 0 ? '较昨日 +$delta' : delta < 0 ? '较昨日 $delta' : '与昨日持平';
}

/// 饭圈互动通知（评论 / 赞 / 关注）。
class AppNotification {
  final int id;
  final String kind; // comment / like / follow
  final String actorId, actorName;
  final bool actorHasAvatar;
  final String? postId, postFoodName, text;
  final bool postHasImage, read;
  final String createdAt;
  AppNotification(this.id, this.kind, this.actorId, this.actorName, this.actorHasAvatar,
      this.postId, this.postFoodName, this.postHasImage, this.text, this.createdAt, this.read);
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        j['id'] ?? 0, j['kind'] ?? 'comment',
        j['actorId'] ?? '', (j['actorName'] ?? '').toString().isNotEmpty ? j['actorName'] : '美食家',
        j['actorHasAvatar'] ?? false,
        j['postId'], j['postFoodName'], j['postHasImage'] ?? false,
        j['text'], j['createdAt'] ?? '', j['read'] ?? false);

  /// 动作短语（配合英文界面）。
  String get action {
    switch (kind) {
      case 'like': return tr('赞了你的动态', 'liked your post');
      case 'follow': return tr('关注了你', 'followed you');
      case 'comment':
      default: return tr('评论了你的动态', 'commented on your post');
    }
  }
}

/// AI 营养顾问 · 洞察内核。
class InsightTrend {
  final String key, label, state, delta;
  final bool good, warn;
  final List<double> spark;
  InsightTrend(this.key, this.label, this.state, this.delta, this.good, this.warn, this.spark);
  factory InsightTrend.fromJson(Map<String, dynamic> j) => InsightTrend(
        j['key'] ?? '', j['label'] ?? '', j['state'] ?? '', j['delta'] ?? '',
        j['good'] ?? false, j['warn'] ?? false,
        ((j['spark'] ?? []) as List).map((e) => (e as num).toDouble()).toList());
}

class InsightSystem {
  final DefenseSystem system;
  final String nameCn;
  final int pct;
  final bool weak;
  InsightSystem(this.system, this.nameCn, this.pct, this.weak);
  factory InsightSystem.fromJson(Map<String, dynamic> j) => InsightSystem(
        DefenseSystemX.parse(j['system']), j['nameCn'] ?? '', j['pct'] ?? 0, j['weak'] ?? false);
}

class InsightTip {
  final int idx;
  final String title, body;
  InsightTip(this.idx, this.title, this.body);
  factory InsightTip.fromJson(Map<String, dynamic> j) =>
      InsightTip(j['idx'] ?? 0, j['title'] ?? '', j['body'] ?? '');
}

class InsightCore {
  final bool ready;
  final int needDays, recordDays, streak, metDays, weekHealth, diversityDelta, foodKinds;
  final String kicker, verdict;
  final List<InsightTrend> trends;
  final List<InsightSystem> systems;
  final List<InsightTip> tips;
  InsightCore(this.ready, this.needDays, this.recordDays, this.streak, this.metDays,
      this.kicker, this.verdict, this.weekHealth, this.diversityDelta, this.foodKinds,
      this.trends, this.systems, this.tips);
  factory InsightCore.fromJson(Map<String, dynamic> j) => InsightCore(
        j['ready'] ?? false, j['needDays'] ?? 0, j['recordDays'] ?? 0, j['streak'] ?? 0, j['metDays'] ?? 0,
        j['kicker'] ?? '', j['verdict'] ?? '', j['weekHealth'] ?? 0, j['diversityDelta'] ?? 0, j['foodKinds'] ?? 0,
        ((j['trends'] ?? []) as List).map((e) => InsightTrend.fromJson(e)).toList(),
        ((j['systems'] ?? []) as List).map((e) => InsightSystem.fromJson(e)).toList(),
        ((j['tips'] ?? []) as List).map((e) => InsightTip.fromJson(e)).toList());
}

/// AI 营养顾问 · 一条对话回复。
class AdvisorReply {
  final String text;
  final bool refused;
  final List<String> chips;
  final String? cite; // 依据小卡文案（正常回答才有）
  AdvisorReply(this.text, this.refused, this.chips, this.cite);
  factory AdvisorReply.fromJson(Map<String, dynamic> j) => AdvisorReply(
        j['text'] ?? '', j['refused'] ?? false,
        ((j['chips'] ?? []) as List).map((e) => e.toString()).toList(),
        j['cite']);
}

/// AI 营养顾问 · 实时 nudge（每天最多一条）。
class AppNudge {
  final String type, key, title, body;
  final String? cta;
  final bool popup, severe;
  AppNudge(this.type, this.key, this.title, this.body, this.cta, this.popup, this.severe);
  factory AppNudge.fromJson(Map<String, dynamic> j) => AppNudge(
        j['type'] ?? '', j['key'] ?? '', j['title'] ?? '', j['body'] ?? '',
        j['cta'], j['popup'] ?? false, j['severe'] ?? false);
}

/// AI 营养顾问 · 周报人格卡里的一项证件数据。
class PersonaStat {
  final String label, value;
  PersonaStat(this.label, this.value);
  factory PersonaStat.fromJson(Map<String, dynamic> j) =>
      PersonaStat(j['label'] ?? '', j['value'] ?? '');
}

/// 证件卡「高频食物」一项：名 + 次数。
class PersonaFood {
  final String name;
  final int count;
  PersonaFood(this.name, this.count);
  factory PersonaFood.fromJson(Map<String, dynamic> j) =>
      PersonaFood(j['name'] ?? '', j['count'] ?? 0);
}

/// AI 营养顾问 · 每周结算周报 + 唯一人格。
class WeeklyReport {
  final bool ready;
  final int needDays, recordDays, metDays, streak, weekHealth, foodKinds, diversityDelta, level;
  final int wowHealth, avgSystems;
  final String periodLabel, personaKey, personaName, emoji, catchphrase, blurb, idNo, rangeShort;
  final List<PersonaStat> stats;
  final List<InsightTrend> trends;
  final List<InsightTip> tips;
  final List<PersonaFood> topFoods;
  WeeklyReport(this.ready, this.needDays, this.periodLabel, this.personaKey, this.personaName,
      this.emoji, this.catchphrase, this.blurb, this.stats, this.recordDays, this.metDays,
      this.streak, this.weekHealth, this.foodKinds, this.diversityDelta, this.trends, this.tips,
      this.topFoods, this.level, this.idNo, this.wowHealth, this.avgSystems, this.rangeShort);
  factory WeeklyReport.fromJson(Map<String, dynamic> j) => WeeklyReport(
        j['ready'] ?? false, j['needDays'] ?? 0, j['periodLabel'] ?? '',
        j['personaKey'] ?? 'chill', j['personaName'] ?? '', j['emoji'] ?? '',
        j['catchphrase'] ?? '', j['blurb'] ?? '',
        ((j['stats'] ?? []) as List).map((e) => PersonaStat.fromJson(e)).toList(),
        j['recordDays'] ?? 0, j['metDays'] ?? 0, j['streak'] ?? 0, j['weekHealth'] ?? 0,
        j['foodKinds'] ?? 0, j['diversityDelta'] ?? 0,
        ((j['trends'] ?? []) as List).map((e) => InsightTrend.fromJson(e)).toList(),
        ((j['tips'] ?? []) as List).map((e) => InsightTip.fromJson(e)).toList(),
        ((j['topFoods'] ?? []) as List).map((e) => PersonaFood.fromJson(e)).toList(),
        j['level'] ?? 1, j['idNo'] ?? '', j['wowHealth'] ?? 0, j['avgSystems'] ?? 0,
        j['rangeShort'] ?? '');
}

/// 关注页 · 推荐关注的人。
class SuggestedUser {
  final String id, name, tag, reason;
  final bool hasAvatar;
  bool followed;
  SuggestedUser(this.id, this.name, this.hasAvatar, this.tag, this.reason, this.followed);
  factory SuggestedUser.fromJson(Map<String, dynamic> j) => SuggestedUser(
        j['id'] ?? '', j['name'] ?? '美食家', j['hasAvatar'] ?? false,
        j['tag'] ?? '', j['reason'] ?? '', j['followed'] ?? false);
}

/// 关注页 · 「今天在吃」头像条的关注对象。
class FollowingUser {
  final String id, name;
  final bool hasAvatar, hasNew;
  final int lastPostMs; // 最近一条动态的时间戳（毫秒），用于「已读则去掉蓝圈」
  FollowingUser(this.id, this.name, this.hasAvatar, this.hasNew, this.lastPostMs);
  factory FollowingUser.fromJson(Map<String, dynamic> j) => FollowingUser(
        j['id'] ?? '', j['name'] ?? '美食家', j['hasAvatar'] ?? false, j['hasNew'] ?? false,
        (j['lastPostMs'] as num?)?.toInt() ?? 0);
}

/// 高分榜 · 一条名次。
class LeaderboardEntry {
  final int rank;
  final CirclePost post;
  LeaderboardEntry(this.rank, this.post);
  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) =>
      LeaderboardEntry(j['rank'] ?? 0, CirclePost.fromJson(j['post'] ?? {}));
}

/// 高分榜 · 我的名次。
class MyRankInfo {
  final int rank, score, toTop10;
  final String dishName;
  final bool ranked;
  MyRankInfo(this.rank, this.score, this.dishName, this.toTop10, this.ranked);
  factory MyRankInfo.fromJson(Map<String, dynamic> j) => MyRankInfo(
        j['rank'] ?? 0, j['score'] ?? 0, j['dishName'] ?? '', j['toTop10'] ?? 0, j['ranked'] ?? false);
}

/// 高分榜 · 结果。
class LeaderboardResult {
  final List<LeaderboardEntry> entries;
  final MyRankInfo? me;
  final String periodLabel;
  LeaderboardResult(this.entries, this.me, this.periodLabel);
  factory LeaderboardResult.fromJson(Map<String, dynamic> j) => LeaderboardResult(
        ((j['entries'] ?? []) as List).map((e) => LeaderboardEntry.fromJson(e)).toList(),
        j['me'] == null ? null : MyRankInfo.fromJson(j['me']),
        j['periodLabel'] ?? '');
}

/// App 版本信息（在线更新检查）。
class AppVersionInfo {
  final String version, downloadUrl, notes;
  final int build, minBuild;
  AppVersionInfo(this.version, this.build, this.downloadUrl, this.notes, this.minBuild);
  factory AppVersionInfo.fromJson(Map<String, dynamic> j) => AppVersionInfo(
        j['version'] ?? '', j['build'] ?? 0, j['downloadUrl'] ?? '', j['notes'] ?? '', j['minBuild'] ?? 0);
}

/// 库外食物的 AI 简介（GLM-4V-Flash 生成）。
class AiFoodInfo {
  final String name, intro;
  final List<DefenseSystem> systems;
  final bool ai;
  AiFoodInfo(this.name, this.intro, this.systems, this.ai);
  factory AiFoodInfo.fromJson(Map<String, dynamic> j) => AiFoodInfo(
        j['name'] ?? '', j['intro'] ?? '',
        ((j['systems'] ?? []) as List).map((e) => DefenseSystemX.parse(e)).toList(),
        j['ai'] ?? false,
      );
}

/// 历史日历：某天的系统覆盖数（date 为 yyyy-MM-dd）。
class DayCoverage {
  final String date;
  final int coverage;
  DayCoverage(this.date, this.coverage);
  factory DayCoverage.fromJson(Map<String, dynamic> j) =>
      DayCoverage(j['date'] as String, j['coverage'] ?? 0);
}

// ---- 健康风险评估（附录B） ----
class RiskOption {
  final String label;
  final int score;
  final String? value;
  RiskOption(this.label, this.score, this.value);
  factory RiskOption.fromJson(Map<String, dynamic> j) =>
      RiskOption(j['label'] ?? '', (j['score'] ?? 0) as int, j['value']);
}

class RiskQuestion {
  final int id;
  final String title;
  final String? sub;
  final bool scored;
  final List<RiskOption> options;
  RiskQuestion(this.id, this.title, this.sub, this.scored, this.options);
  factory RiskQuestion.fromJson(Map<String, dynamic> j) => RiskQuestion(
        j['id'], j['title'] ?? '', j['sub'], j['scored'] ?? true,
        ((j['options'] ?? []) as List).map((e) => RiskOption.fromJson(e)).toList(),
      );
}

class RiskZone {
  final String key, label, color, summary;
  final int min, max;
  final List<String> actions;
  RiskZone(this.key, this.label, this.color, this.summary, this.min, this.max, this.actions);
  factory RiskZone.fromJson(Map<String, dynamic> j) => RiskZone(
        j['key'], j['label'] ?? '', j['color'] ?? '#3BA776', j['summary'] ?? '',
        j['min'] ?? 0, j['max'] ?? 0, ((j['actions'] ?? []) as List).cast<String>());
}

class RiskAssessment {
  final int maxScore;
  final List<RiskZone> zones;
  final List<RiskQuestion> questions;
  RiskAssessment(this.maxScore, this.zones, this.questions);
  factory RiskAssessment.fromJson(Map<String, dynamic> j) => RiskAssessment(
        j['maxScore'] ?? 29,
        ((j['zones'] ?? []) as List).map((e) => RiskZone.fromJson(e)).toList(),
        ((j['questions'] ?? []) as List).map((e) => RiskQuestion.fromJson(e)).toList(),
      );
}

class RiskResult {
  final int totalScore, maxScore;
  final String zoneKey, zoneLabel, zoneColor, summary;
  final List<String> actions;
  final double position;
  final String? sex;
  RiskResult(this.totalScore, this.maxScore, this.zoneKey, this.zoneLabel, this.zoneColor,
      this.summary, this.actions, this.position, this.sex);
  factory RiskResult.fromJson(Map<String, dynamic> j) => RiskResult(
        j['totalScore'] ?? 0, j['maxScore'] ?? 29,
        j['zoneKey'] ?? '', j['zoneLabel'] ?? '', j['zoneColor'] ?? '#E0A82E',
        j['summary'] ?? '', ((j['actions'] ?? []) as List).cast<String>(),
        (j['position'] ?? 0).toDouble(), j['sex']);
}

class RiskHistoryItem {
  final int id, totalScore, maxScore;
  final String zoneKey, zoneLabel, zoneColor;
  final double position;
  final DateTime createdAt;
  RiskHistoryItem(this.id, this.totalScore, this.maxScore, this.zoneKey,
      this.zoneLabel, this.zoneColor, this.position, this.createdAt);
  factory RiskHistoryItem.fromJson(Map<String, dynamic> j) => RiskHistoryItem(
        j['id'] ?? 0, j['totalScore'] ?? 0, j['maxScore'] ?? 29,
        j['zoneKey'] ?? '', j['zoneLabel'] ?? '', j['zoneColor'] ?? '#E0A82E',
        (j['position'] ?? 0).toDouble(),
        DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
      );
}

/// 拍照识别候选（FoodId 非空表示已匹配到食物库，可直接记录）
class RecognitionCandidate {
  final String name;
  final double score;
  final String? foodId, nameCn;
  RecognitionCandidate(this.name, this.score, this.foodId, this.nameCn);
  factory RecognitionCandidate.fromJson(Map<String, dynamic> j) => RecognitionCandidate(
        j['name'] ?? '', (j['score'] ?? 0).toDouble(), j['foodId'], j['nameCn']);
}

/// 把 "#RRGGBB" 解析为 Color
Color hexColor(String hex) {
  final h = hex.replaceAll('#', '');
  return Color(int.parse('FF$h', radix: 16));
}
