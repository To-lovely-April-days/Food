using EatToBeat.Api.Models;

namespace EatToBeat.Api.Dtos;

// ---- 食物 ----
public record FoodListItem(string Id, string NameCn, string? NameEn, string? Category, List<SystemTag> Systems);
public record FoodPage(int Total, List<FoodListItem> Items);

// ---- 画像 ----
public record ProfileRequest(
    List<string> Goals,
    List<string> FamilyHistory,
    int Gut, int Energy, int Immunity,
    List<string> Exclusions,
    int? Age, string? Sex);

public record ProfileResponse(
    string Id,
    List<SystemWeight> SystemWeights,
    List<string> Exclusions,
    List<string> RecommendedFoodIds);

// ---- 每日 ----
public record LogRequest(string? FoodId, DateOnly Date, string Time, string? Meal, int Servings = 1, string? Name = null);
public record RecipeLogRequest(DateOnly Date, string Time, string? Meal = null);
public record SaveToTodayRequest(DateOnly Date, string Time, string? Meal = null);
public record LogItem(string Id, string FoodId, string NameCn, string Time, string? Meal, List<DefenseSystem> Systems, bool InLibrary, string? Source = null, int? Score = null);
public record RingState(DefenseSystem System, bool Filled);
public record Suggestion(DefenseSystem? System, List<string> FoodIds);
public record DaySummary(
    DateOnly Date,
    List<DefenseSystem> CoveredSystems,
    int CoverageCount,
    List<RingState> Rings,
    List<LogItem> Logs,
    Suggestion Suggestions);
public record LogCreated(LogItem Log, int CoverageCount);

// ---- 历史日历 ----
public record DayCoverage(string Date, int Coverage);
public record MonthHistory(int Year, int Month, List<DayCoverage> Days);

// ---- 洞察 ----
public record DayBar(string Label, DateOnly Date, double Coverage);
public record WeekInsights(
    List<DayBar> Days,
    double AvgCoverage,
    double AvgPerDay,
    double DeltaVsLastWeek,
    int MetDays,
    int Streak,
    DefenseSystem? TopSystem);

// ---- 鉴权 ----
public record PhoneStartRequest(string Phone);
public record PhoneVerifyRequest(string Phone, string Code);
public record AppleLoginRequest(string IdentityToken, string? FullName);
public record AuthResponse(string Token, string UserId, bool IsGuest, string? Phone);
public record UserInfo(string Id, string? Phone, bool IsGuest, string? Name);

// ---- 一键登录 ----
public record OnekeyRequest(string Token);

// ---- 拍照识别 ----
public record RecognitionCandidate(string Name, double Score, string? FoodId, string? NameCn);

// ---- 库外食物的 AI 简介（GLM-4V-Flash）----
public record AiFoodInfo(string Name, string Intro, List<DefenseSystem> Systems, bool Ai);

// ---- 库外食材图标：让 AI 从现有图标集里挑最接近的一个 ----
public record IconKeyRequest(string Name, List<string> Keys);

// ---- AI 营养顾问 · 洞察内核（确定性结论，四处共用）----
public record InsightTrend(string Key, string Label, string State, string Delta, bool Good, bool Warn, List<double> Spark);
public record InsightSystem(DefenseSystem System, string NameCn, int Pct, bool Weak);
public record InsightTip(int Idx, string Title, string Body);
public record InsightCore(
    bool Ready, int NeedDays, int RecordDays, int Streak, int MetDays,
    string Kicker, string Verdict, int WeekHealth, int DiversityDelta, int FoodKinds,
    List<InsightTrend> Trends, List<InsightSystem> Systems, List<InsightTip> Tips);

// ---- AI 营养顾问 · 实时 nudge ----
// Type: complete|streak|trend；Popup=true 仅在「刚打完卡」且为补全型时；Severe=持续过久的温和提醒。
public record NudgeDto(string Type, string Key, string Title, string Body, string? Cta, bool Popup, bool Severe);

// ---- AI 营养顾问 · 周报 + 人格卡 ----
public record PersonaStat(string Label, string Value);
public record PersonaFood(string Name, int Count);   // 证件卡「高频食物」：名 + 次数
public record WeeklyReport(
    bool Ready, int NeedDays, string PeriodLabel,
    string PersonaKey, string PersonaName, string Emoji, string Catchphrase, string Blurb,
    List<PersonaStat> Stats,
    int RecordDays, int MetDays, int Streak, int WeekHealth, int FoodKinds, int DiversityDelta,
    List<InsightTrend> Trends, List<InsightTip> Tips,
    List<PersonaFood> TopFoods, int Level, string IdNo,
    int WowHealth, int AvgSystems, string RangeShort);

// ---- AI 营养顾问 · 对话 ----
public record AdvisorTurn(string Role, string Text); // role: user | assistant
public record AdvisorChatRequest(string Message, List<AdvisorTurn>? History, string? Lang = null);
// Refused=true 表示触发医疗红线，只给了饮食角度的安全回应（不诊断/不治疗）。
// Cite=依据小卡文案（如「依据：近 30 天趋势」），仅正常回答有。
public record AdvisorReply(string Text, bool Refused, List<string> Chips, string? Cite = null);

// ---- 饭圈（社区）----
public record AiDishScore(int Health, int AntiInflam, int AntiOxidant, string Fiber, string Glycemic, string Grade, string Why);
public record CircleAuthor(string Id, string Name, bool HasAvatar, string? Profile, bool Followed);
public record MetricEvidence(string Key, int Value, string Display, int Pct, string Why, bool Good);
// AI 逐成分分析（发帖时调一次，存库复用）
public record AiMetric(int Score, string Why);
public record AiNutrition(AiMetric AntiInflam, AiMetric AntiOxidant,
    string FiberLevel, string FiberWhy, string GlyLevel, string GlyWhy, List<string> Ingredients);
public record EvidenceResult(
    int Health, int AntiInflam, int AntiOxidant, string Fiber, string Glycemic, string Grade, int Beat,
    string Why, List<MetricEvidence> Metrics, string Formula, List<DefenseSystem> Systems, List<string> Ingredients);
public record PostDto(
    string Id, CircleAuthor Author, string FoodName, string Caption,
    List<DefenseSystem> Systems, string? Topic,
    int Health, int AntiInflam, int AntiOxidant, string Fiber, string Glycemic, string Grade, string Why,
    int LikeCount, int CommentCount, bool Liked, bool HasImage, string CreatedAt,
    int Beat, List<MetricEvidence> Metrics, string Formula, List<string> Ingredients);
public record CommentDto(long Id, CircleAuthor Author, string Text, int LikeCount, string CreatedAt);
public record CommentRequest(string Text);
public record UsernameRequest(string Name);

// ---- 饭圈互动通知 ----
public record NotificationDto(
    long Id, string Kind, string ActorId, string ActorName, bool ActorHasAvatar,
    string? PostId, string? PostFoodName, bool PostHasImage, string? Text, string CreatedAt, bool Read);

// ---- 身体状态 · 可穿戴生物指标（P1）----
public record BiometricDayInput(string Date, int? SleepMin, int? DeepMin, int? RemMin,
    int? RestingHr, int? Spo2, int? Steps);
public record BiometricSyncRequest(List<BiometricDayInput> Days);

/// <summary>
/// 答题式主观录入（没有手表的用户）。SleepMin 由「几点睡 / 几点醒」算出，是唯一可如实获得的客观值；
/// 其余各项均为主观量表，取值越大越好。刻意不去「估算」深睡/静息心率——那是假精度。
/// </summary>
public record BiometricManualInput(
    string Date, int? SleepMin,
    int SleepQuality, int Awakenings, int Morning, int Soreness, int Stress,
    List<string>? Disturb);

public record BodyStatusDto(
    bool HasData, string Date, int Recovery, string Word, int Delta,
    int? SleepMin, int? DeepMin, int? RestingHr, int? RestingHrDelta, int? Spo2, int? Steps,
    string Confidence, int BaselineDays,
    string Source = "watch", int? SleepQuality = null, int? Morning = null);

// 关注页：推荐关注 / 今天在吃头像条
public record SuggestedUser(string Id, string Name, bool HasAvatar, string Tag, string Reason, bool Followed);
public record FollowingUser(string Id, string Name, bool HasAvatar, bool HasNew, long LastPostMs);

// 高分榜
public record LeaderboardEntry(int Rank, PostDto Post);
public record MyRankInfo(int Rank, int Score, string DishName, int ToTop10, bool Ranked);
public record LeaderboardResult(List<LeaderboardEntry> Entries, MyRankInfo? Me, string PeriodLabel);

// ---- App 版本更新 ----
public record AppVersionInfo(string Version, int Build, string DownloadUrl, string Notes, int MinBuild);

// ---- 后台管理 ----
public record AdminLoginRequest(string Username, string Password);
public record AdminLoginResult(string Token, string Name);
public record AdminUser(
    string Id, string Name, string Phone, string Join, int JoinDays,
    string Account, bool Active, bool ActiveToday, int Streak, int Cov, int TotalLogs, int Risks);
public record AdminUsersResult(List<AdminUser> Users, int Total, string GeneratedAt);

// ---- 风险评估历史 ----
public record RiskHistoryItem(
    long Id, int TotalScore, int MaxScore,
    string ZoneKey, string ZoneLabel, string ZoneColor,
    double Position, DateTime CreatedAt);
