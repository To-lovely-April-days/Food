import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

/// 后端返回的可读错误（用 message 直接给用户看）。
class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// API 客户端，对应 API_CONTRACT.md。
/// baseUrl 按平台自动选择：网页/桌面=localhost；安卓模拟器=10.0.2.2。
/// 真机请改成你电脑的局域网 IP（如 http://192.168.1.20:5180）。
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  String userId = '';
  String? token;
  bool isGuest = true;
  String? phone;

  static const _kToken = 'auth_token';
  static const _kUserId = 'auth_user_id';
  static const _kGuest = 'auth_is_guest';
  static const _kPhone = 'auth_phone';

  /// 真机调试时把这里设为你电脑局域网 IP（非 null 则覆盖自动判断）。
  String? overrideBaseUrl;

  bool get isLoggedIn => token != null && !isGuest;

  /// 打包/运行时可用 --dart-define=API_BASE=http://192.168.x.x:5180 指定后端地址。
  /// 真机连电脑后端时必须用电脑的局域网 IP。
  static const _envBase = String.fromEnvironment('API_BASE');

  String get baseUrl {
    if (overrideBaseUrl != null) return overrideBaseUrl!;
    if (_envBase.isNotEmpty) return _envBase;
    if (kIsWeb) return 'http://localhost:5180';
    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:5180';
    return 'http://localhost:5180'; // Windows / iOS 模拟器
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: q);

  /// 统一超时，避免后端慢/瞬断时界面干等（表现为卡死）。
  static const _timeout = Duration(seconds: 15);

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    final r = await http.get(_uri(path, q), headers: _headers).timeout(_timeout);
    if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('GET $path -> ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<dynamic> _post(String path, Object body) async {
    final r = await http.post(_uri(path), headers: _headers, body: jsonEncode(body)).timeout(_timeout);
    if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('POST $path -> ${r.statusCode}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  // ---- 端点 ----
  Future<FoodPage> foods({DefenseSystem? system, String? q, int page = 1, int pageSize = 200}) async {
    final query = {'page': '$page', 'pageSize': '$pageSize'};
    if (system != null) query['system'] = system.name;
    if (q != null && q.isNotEmpty) query['q'] = q;
    return FoodPage.fromJson(await _get('/api/foods', query));
  }

  Future<Food> food(String id) async => Food.fromJson(await _get('/api/foods/$id'));

  // ---- 食谱 ----
  Future<List<RecipeListItem>> recipes({DefenseSystem? system}) async {
    final list = await _get('/api/recipes', system != null ? {'system': system.name} : null) as List;
    return list.map((e) => RecipeListItem.fromJson(e)).toList();
  }

  Future<Recipe> recipe(String id) async => Recipe.fromJson(await _get('/api/recipes/$id'));

  /// 记录一道菜，计入今日。返回今日覆盖数。
  Future<int> logRecipe(String id, {required String date, required String time, String? meal}) async {
    final res = await _post('/api/recipes/$id/log', {'date': date, 'time': time, 'meal': meal});
    return res['coverageCount'] ?? 0;
  }

  Future<ProfileResponse> buildProfile(Map<String, dynamic> req) async =>
      ProfileResponse.fromJson(await _post('/api/profile', req));

  Future<DaySummary> day(String date) async => DaySummary.fromJson(await _get('/api/days/$date'));

  /// 删除一条记录。
  Future<void> deleteLog(String id) async {
    final r = await http.delete(_uri('/api/logs/$id'), headers: {
      if (token != null) 'Authorization': 'Bearer $token',
    });
    if (r.statusCode != 204 && (r.statusCode < 200 || r.statusCode >= 300)) {
      throw Exception('deleteLog -> ${r.statusCode}');
    }
  }

  // ---- 用户名 ----
  /// 当前账号的用户名（无则 null）。
  Future<String?> fetchUsername() async {
    final r = await _get('/api/auth/me') as Map<String, dynamic>;
    final n = r['name'];
    return (n is String && n.trim().isNotEmpty) ? n : null;
  }
  Future<String> suggestUsername() async =>
      (await _get('/api/me/username/suggest'))['name'] ?? '';
  Future<void> setUsername(String name) async =>
      _post('/api/me/username', {'name': name});

  // ---- 饭圈 ----
  Future<List<CirclePost>> circleFeed({String tab = 'recommend', int page = 1}) async {
    final list = await _get('/api/circle/feed', {'tab': tab, 'page': '$page'}) as List;
    return list.map((e) => CirclePost.fromJson(e)).toList();
  }
  Future<CirclePost> circlePost(String id) async =>
      CirclePost.fromJson(await _get('/api/circle/posts/$id'));
  String circleImageUrl(String id) => '$baseUrl/api/circle/posts/$id/image';
  String userAvatarUrl(String userId) => '$baseUrl/api/users/$userId/avatar';

  Future<Map<String, dynamic>> toggleLike(String id) async =>
      await _post('/api/circle/posts/$id/like', {});
  Future<Map<String, dynamic>> toggleFollow(String userId) async =>
      await _post('/api/circle/users/$userId/follow', {});

  /// 关注页 · 为你推荐的人。
  Future<List<SuggestedUser>> suggestedUsers() async {
    final list = await _get('/api/circle/suggested-users') as List;
    return list.map((e) => SuggestedUser.fromJson(e)).toList();
  }

  /// 关注页 · 「今天在吃」头像条（我关注的人）。
  Future<List<FollowingUser>> followingUsers() async {
    final list = await _get('/api/circle/following-users') as List;
    return list.map((e) => FollowingUser.fromJson(e)).toList();
  }

  /// 高分榜（period = week | month | all）。
  Future<LeaderboardResult> leaderboard({String period = 'week'}) async =>
      LeaderboardResult.fromJson(await _get('/api/circle/leaderboard', {'period': period}));

  Future<List<CircleComment>> circleComments(String id) async {
    final list = await _get('/api/circle/posts/$id/comments') as List;
    return list.map((e) => CircleComment.fromJson(e)).toList();
  }
  Future<CircleComment?> addComment(String id, String text) async {
    final r = await _post('/api/circle/posts/$id/comments', {'text': text});
    return r is Map<String, dynamic> ? CircleComment.fromJson(r) : null;
  }

  /// 删除自己的评论。
  Future<void> deleteComment(int commentId) async {
    final r = await http.delete(_uri('/api/circle/comments/$commentId'), headers: {
      if (token != null) 'Authorization': 'Bearer $token',
    });
    if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('deleteComment -> ${r.statusCode}');
  }

  /// 删除自己的帖子。
  Future<void> deletePost(String id) async {
    final r = await http.delete(_uri('/api/circle/posts/$id'), headers: {
      if (token != null) 'Authorization': 'Bearer $token',
    });
    if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('deletePost -> ${r.statusCode}');
  }

  /// 把一条饭圈帖子同步为今日打卡（带上帖子的系统与评分）。返回今日覆盖数。
  Future<int> savePostToToday(String postId, {required String date, required String time, String? meal}) async {
    final res = await _post('/api/circle/posts/$postId/save-to-today', {'date': date, 'time': time, 'meal': meal});
    return res['coverageCount'] ?? 0;
  }

  // ---- 饭圈互动通知（评论 / 赞 / 关注）----
  Future<List<AppNotification>> notifications({String filter = 'all', int page = 1}) async {
    final list = await _get('/api/notifications', {'filter': filter, 'page': '$page'}) as List;
    return list.map((e) => AppNotification.fromJson(e)).toList();
  }

  Future<int> notificationUnreadCount() async {
    final r = await _get('/api/notifications/unread-count');
    return (r is Map && r['count'] is int) ? r['count'] as int : 0;
  }

  /// 开屏触达：最近一条未读评论（无则 null）。
  Future<AppNotification?> latestUnreadNotification() async {
    final r = await _get('/api/notifications/latest-unread');
    final n = (r is Map) ? r['notif'] : null;
    return n is Map<String, dynamic> ? AppNotification.fromJson(n) : null;
  }

  Future<void> markAllNotificationsRead() async => _post('/api/notifications/read-all', {});
  Future<void> markNotificationRead(int id) async => _post('/api/notifications/$id/read', {});

  // ---- 身体状态 · 可穿戴生物指标（P1）----
  Future<BodyStatus> syncBiometrics(List<Map<String, dynamic>> days) async =>
      BodyStatus.fromJson(await _post('/api/biometrics/sync', {'days': days}));
  /// 答题式主观录入。sleepMin 由「几点睡 / 几点醒」算出，其余为主观量表（取值越大越好）。
  Future<BodyStatus> submitManualBiometrics({
    required String date,
    int? sleepMin,
    required int sleepQuality,
    required int awakenings,
    required int morning,
    required int soreness,
    required int stress,
    required List<String> disturb,
  }) async =>
      BodyStatus.fromJson(await _post('/api/biometrics/manual', {
        'date': date,
        if (sleepMin != null) 'sleepMin': sleepMin,
        'sleepQuality': sleepQuality,
        'awakenings': awakenings,
        'morning': morning,
        'soreness': soreness,
        'stress': stress,
        'disturb': disturb,
      }));

  Future<BodyStatus> bodyStatus({String? date}) async =>
      BodyStatus.fromJson(await _get('/api/biometrics/status', date != null ? {'date': date} : null));

  /// 发布到饭圈：上传图片 + 文案 + 食物名 + 系统。后端会判图、AI 评分。
  Future<CirclePost> createPost({
    required List<int> imageBytes,
    required String foodName,
    required String caption,
    required List<DefenseSystem> systems,
    List<String> ingredients = const [],
    List<String> customIngredients = const [],
    String? topic,
    String visibility = 'public',
    String filename = 'dish.jpg',
    bool generated = false,
  }) async {
    final req = http.MultipartRequest('POST', _uri('/api/circle/posts'));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.fields['foodName'] = foodName;
    req.fields['caption'] = caption;
    req.fields['systems'] = systems.map((s) => s.name).join(',');
    req.fields['ingredients'] = ingredients.join(',');
    if (customIngredients.isNotEmpty) req.fields['customIngredients'] = customIngredients.join(',');
    if (topic != null && topic.isNotEmpty) req.fields['topic'] = topic;
    req.fields['visibility'] = visibility;
    if (generated) req.fields['generated'] = '1';
    req.files.add(http.MultipartFile.fromBytes('image', imageBytes, filename: filename));
    final streamed = await req.send();
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      String msg = '发布失败';
      try { msg = (jsonDecode(body)['error']?['message']) ?? msg; } catch (_) {}
      throw ApiException(msg);
    }
    return CirclePost.fromJson(jsonDecode(body));
  }

  /// App 最新版本信息（公开接口）。
  Future<AppVersionInfo> appVersion() async =>
      AppVersionInfo.fromJson(await _get('/api/app/version'));

  /// 库外食物的 AI 简介（GLM-4V-Flash）。
  Future<AiFoodInfo> aiFoodInfo(String name) async =>
      AiFoodInfo.fromJson(await _get('/api/ai/food-info', {'name': name}));

  /// 判断名字是不是食材（免费 glm-4v-flash）。true/false/null(无法判断→放行)。
  Future<bool?> isFoodName(String name) async {
    try {
      final r = await _get('/api/ai/is-food', {'name': name}).timeout(const Duration(seconds: 10));
      return (r is Map && r['food'] is bool) ? r['food'] as bool : null;
    } catch (_) { return null; }
  }

  /// 库外食材：让 AI 从现有图标集里挑一个最接近的键（返回空串表示无匹配/超时）。
  Future<String> suggestFoodIcon(String name, List<String> keys) async {
    try {
      final r = await _post('/api/ai/food-icon', {'name': name, 'keys': keys})
          .timeout(const Duration(seconds: 15));
      return (r is Map && r['key'] is String) ? r['key'] as String : '';
    } catch (_) { return ''; }
  }

  /// 某月历史：每天的系统覆盖数（只含有记录的日期）。
  Future<List<DayCoverage>> monthHistory(int year, int month) async {
    final res = await _get('/api/history/$year/$month') as Map<String, dynamic>;
    return ((res['days'] ?? []) as List).map((e) => DayCoverage.fromJson(e)).toList();
  }

  /// foodId 为库内食物 id；库外（识别到但不在食物库）传 name、foodId 留空。
  Future<int> addLog({String? foodId, required String date, required String time, String? meal, int servings = 1, String? name}) async {
    final res = await _post('/api/logs', {
      'foodId': foodId, 'date': date, 'time': time, 'meal': meal, 'servings': servings, 'name': name,
    });
    return res['coverageCount'] ?? 0;
  }

  Future<WeekInsights> weekInsights(String endDate) async =>
      WeekInsights.fromJson(await _get('/api/insights/week', {'endDate': endDate}));

  /// AI 营养顾问 · 洞察内核（确定性周分析）。date 默认今天。
  Future<InsightCore> advisorInsight({String? date}) async =>
      InsightCore.fromJson(await _get('/api/advisor/insight', date != null ? {'date': date} : null));

  /// AI 营养顾问 · 取今天的 nudge（无则 null）。justLogged=刚打完卡这一时机（才可能弹窗）。
  Future<AppNudge?> advisorNudge({String? date, bool justLogged = false}) async {
    final q = {'justLogged': justLogged ? 'true' : 'false'};
    if (date != null) q['date'] = date;
    final r = await _get('/api/advisor/nudge', q);
    final n = (r is Map) ? r['nudge'] : null;
    return n is Map<String, dynamic> ? AppNudge.fromJson(n) : null;
  }

  /// nudge 点「知道了」→ 当天不再出。
  Future<void> dismissNudge({String? date}) async =>
      _post(date != null ? '/api/advisor/nudge/dismiss?date=$date' : '/api/advisor/nudge/dismiss', {});

  /// AI 营养顾问 · 每周结算周报 + 人格卡。date 默认今天所在自然周。
  Future<WeeklyReport> advisorWeekly({String? date}) async =>
      WeeklyReport.fromJson(await _get('/api/advisor/weekly', date != null ? {'date': date} : null));

  /// AI 营养顾问 · 对话。history 为最近几轮（role: user|assistant）。lang: zh|en。
  Future<AdvisorReply> advisorChat(String message, List<Map<String, String>> history, {String? lang}) async =>
      AdvisorReply.fromJson(await _post('/api/advisor/chat',
          {'message': message, 'history': history, if (lang != null) 'lang': lang}));

  // ---- 健康风险评估 ----
  Future<RiskAssessment> riskQuestions() async =>
      RiskAssessment.fromJson(await _get('/api/risk/questions'));

  Future<RiskResult> scoreRisk(List<Map<String, int>> answers) async =>
      RiskResult.fromJson(await _post('/api/risk/score', answers));

  Future<List<RiskHistoryItem>> riskHistory() async {
    final list = await _get('/api/risk/history') as List;
    return list.map((e) => RiskHistoryItem.fromJson(e)).toList();
  }

  // ---- 拍照识别 ----
  Future<List<RecognitionCandidate>> recognize(List<int> bytes, {String filename = 'photo.jpg'}) async {
    final req = http.MultipartRequest('POST', _uri('/api/recognize'));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await req.send();
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('recognize -> ${streamed.statusCode}');
    }
    final list = jsonDecode(body) as List;
    return list.map((e) => RecognitionCandidate.fromJson(e)).toList();
  }

  // ---- 头像：存后台数据库（卸载重装/换设备仍可恢复）----
  /// 拉取当前账号头像字节；无头像返回 null。
  Future<Uint8List?> getAvatar() async {
    final r = await http.get(_uri('/api/me/avatar'), headers: {
      if (token != null) 'Authorization': 'Bearer $token',
    });
    if (r.statusCode == 204 || r.statusCode == 404) return null;
    if (r.statusCode < 200 || r.statusCode >= 300) throw Exception('avatar -> ${r.statusCode}');
    return r.bodyBytes.isEmpty ? null : r.bodyBytes;
  }

  /// 上传头像到后台数据库。
  Future<void> uploadAvatar(List<int> bytes, {String filename = 'avatar.jpg'}) async {
    final req = http.MultipartRequest('POST', _uri('/api/me/avatar'));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    req.files.add(http.MultipartFile.fromBytes('image', bytes, filename: filename));
    final streamed = await req.send();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('uploadAvatar -> ${streamed.statusCode}');
    }
  }

  // ---- 阿里云一键登录：把客户端 SDK 的 token 换成正式登录 ----
  Future<void> onekeyVerify(String onekeyToken) async =>
      _applyAuth(await _post('/api/auth/onekey/verify', {'token': onekeyToken}));

  // ---- 鉴权 / 会话 ----

  /// 启动时调用：恢复本地会话；没有就自动以游客身份拿一个 token，保证接口可用。
  Future<void> ensureSession() async {
    final sp = await SharedPreferences.getInstance();
    token = sp.getString(_kToken);
    userId = sp.getString(_kUserId) ?? '';
    isGuest = sp.getBool(_kGuest) ?? true;
    phone = sp.getString(_kPhone);
    if (token == null) await loginGuest();
  }

  Future<void> _applyAuth(Map<String, dynamic> res) async {
    token = res['token'];
    userId = res['userId'] ?? '';
    isGuest = res['isGuest'] ?? false;
    phone = res['phone'];
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kToken, token!);
    await sp.setString(_kUserId, userId);
    await sp.setBool(_kGuest, isGuest);
    if (phone != null) { await sp.setString(_kPhone, phone!); } else { await sp.remove(_kPhone); }
  }

  Future<void> loginGuest() async => _applyAuth(await _post('/api/auth/guest', {}));

  Future<void> sendSmsCode(String phone) async =>
      _post('/api/auth/phone/start', {'phone': phone});

  Future<void> verifySmsCode(String phone, String code) async =>
      _applyAuth(await _post('/api/auth/phone/verify', {'phone': phone, 'code': code}));

  Future<void> loginApple(String identityToken, {String? fullName}) async =>
      _applyAuth(await _post('/api/auth/apple', {'identityToken': identityToken, 'fullName': fullName}));

  Future<void> logout() async {
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_kToken);
    await sp.remove(_kUserId);
    await sp.remove(_kGuest);
    await sp.remove(_kPhone);
    token = null; userId = ''; isGuest = true; phone = null;
    // 退出后回到游客态；网络慢/失败也不阻塞退登（下次用到接口会自动补拿）
    try { await loginGuest(); } catch (_) {}
  }

  /// 注销账户：永久删除服务端全部数据后，清本地会话并回到游客态。
  Future<void> deleteAccount() async {
    final r = await http.delete(_uri('/api/me'), headers: {
      if (token != null) 'Authorization': 'Bearer $token',
    });
    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw Exception('deleteAccount -> ${r.statusCode}');
    }
    await logout();
  }
}

/// yyyy-MM-dd（今天）
String todayStr() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

String nowHM() {
  final n = DateTime.now();
  return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
}
