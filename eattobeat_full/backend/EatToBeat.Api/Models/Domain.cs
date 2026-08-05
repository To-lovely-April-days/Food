namespace EatToBeat.Api.Models;

public record SystemMeta(string Key, string NameCn, string Desc);

/// <summary>账号。手机号登录或游客/Apple。</summary>
public class UserEntity
{
    public string Id { get; set; } = Guid.NewGuid().ToString("N");
    public string? Phone { get; set; }
    public string? AppleSub { get; set; }
    public string? Name { get; set; }
    public bool IsGuest { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>用户头像。二进制存库，卸载重装或换设备后仍能恢复。每用户一条。</summary>
public class AvatarEntity
{
    public string UserId { get; set; } = "";
    public byte[] Data { get; set; } = Array.Empty<byte>();
    public string ContentType { get; set; } = "image/jpeg";
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>手机验证码（开发模式固定 123456）。</summary>
public class OtpEntity
{
    public long Id { get; set; }
    public string Phone { get; set; } = "";
    public string Code { get; set; } = "";
    public DateTime ExpiresAt { get; set; }
    public bool Consumed { get; set; }
}

/// <summary>一条每日食物记录。</summary>
public class DailyLog
{
    public string Id { get; set; } = Guid.NewGuid().ToString("N")[..8];
    public string UserId { get; set; } = "demo";
    public string FoodId { get; set; } = "";
    public string? Name { get; set; }            // 库外（自定义）食物的显示名
    public DateOnly Date { get; set; }
    public string Time { get; set; } = "";      // "10:05"
    public string? Meal { get; set; }            // 早餐/上午/午餐...
    public int Servings { get; set; } = 1;
    public string? SystemsJson { get; set; }     // 饭圈同步时携带的系统（List<DefenseSystem> JSON），优先于按 FoodId 推断
    public string? Source { get; set; }          // 来源：饭圈同步为 "circle"
    public int? Score { get; set; }              // 饭圈同步时的健康评分（用于「饭圈同步 · 92」标签）
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>AI 营养顾问 · 每日 nudge 投递记录（每用户每天最多一条）。用于频控与冷却。</summary>
public class NudgeDelivery
{
    public long Id { get; set; }
    public string UserId { get; set; } = "";
    public DateOnly Date { get; set; }
    public string Type { get; set; } = "";      // complete | streak | trend
    public string NudgeKey { get; set; } = "";  // m7 / fiber / sys:microbiome / complete
    public string Title { get; set; } = "";
    public string Body { get; set; } = "";
    public bool PopupShown { get; set; }         // 补全型弹窗是否已弹过（只弹一次）
    public bool Dismissed { get; set; }          // 用户点了「知道了」→ 当天不再出
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>问卷生成的防御画像（每用户一条，入库为 JSON 列）。</summary>
public class UserProfile
{
    public string Id { get; set; } = Guid.NewGuid().ToString("N")[..8];
    public string UserId { get; set; } = "demo";
    public List<SystemWeight> SystemWeights { get; set; } = new();
    public List<string> Exclusions { get; set; } = new();
    public List<string> RecommendedFoodIds { get; set; } = new();
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

public record SystemWeight(DefenseSystem System, double Weight, string Level); // level: focus | balanced

/// <summary>一次风险评估的存档（用于历史趋势）。</summary>
public class RiskResultEntity
{
    public long Id { get; set; }
    public string UserId { get; set; } = "";
    public int TotalScore { get; set; }
    public int MaxScore { get; set; }
    public string ZoneKey { get; set; } = "";
    public string ZoneLabel { get; set; } = "";
    public string ZoneColor { get; set; } = "";
    public string Summary { get; set; } = "";
    public string ActionsJson { get; set; } = "[]";
    public double Position { get; set; }
    public string? Sex { get; set; }
    public string AnswersJson { get; set; } = "[]";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>饭圈帖子：一道菜的分享 + AI 营养评分。图片存 PostImageEntity。</summary>
public class PostEntity
{
    public string Id { get; set; } = Guid.NewGuid().ToString("N")[..12];
    public string UserId { get; set; } = "";
    public string FoodName { get; set; } = "";
    public string Caption { get; set; } = "";
    public string SystemsJson { get; set; } = "[]"; // List<DefenseSystem>
    public string? Topic { get; set; }
    public string Visibility { get; set; } = "public";
    // AI 营养评分
    public int Health { get; set; }
    public int AntiInflam { get; set; }
    public int AntiOxidant { get; set; }
    public string Fiber { get; set; } = "中";     // 高/中/低
    public string Glycemic { get; set; } = "中";   // 低/中/高
    public string Grade { get; set; } = "良好";    // 优/良/中/差
    public string Why { get; set; } = "";
    public int Beat { get; set; }                  // 击败同类餐百分比
    public string? Formula { get; set; }           // 加权公式说明
    public string? MetricsJson { get; set; }       // List<MetricEvidence> 每项依据
    public string? IngredientsJson { get; set; }   // List<string> 命中的食材
    public int LikeCount { get; set; }
    public int CommentCount { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>帖子图片（二进制存库）。每帖一条。</summary>
public class PostImageEntity
{
    public string PostId { get; set; } = "";
    public byte[] Data { get; set; } = Array.Empty<byte>();
    public string ContentType { get; set; } = "image/jpeg";
}

/// <summary>饭圈评论（已过敏感词）。</summary>
public class CommentEntity
{
    public long Id { get; set; }
    public string PostId { get; set; } = "";
    public string UserId { get; set; } = "";
    public string Text { get; set; } = "";
    public int LikeCount { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>点赞关系（防重复点赞）。</summary>
public class PostLikeEntity
{
    public string PostId { get; set; } = "";
    public string UserId { get; set; } = "";
}

/// <summary>关注关系：FollowerId 关注 FolloweeId。</summary>
public class FollowEntity
{
    public string FollowerId { get; set; } = "";
    public string FolloweeId { get; set; } = "";
}

/// <summary>可穿戴生物指标 · 每用户每天一行（睡眠/静息心率/血氧/步数）。Recovery 为服务端算出的恢复力分。</summary>
public class BiometricEntity
{
    public string UserId { get; set; } = "";
    public DateOnly Date { get; set; }
    public int? SleepMin { get; set; }     // 总睡眠分钟
    public int? DeepMin { get; set; }      // 深睡分钟
    public int? RemMin { get; set; }       // REM 分钟
    public int? RestingHr { get; set; }    // 静息心率 bpm
    public int? Spo2 { get; set; }         // 血氧 %
    public int? Steps { get; set; }        // 步数
    public int? Recovery { get; set; }     // 恢复力 0-100（服务端计算）
    // —— 无手表时的答题式主观录入（每天一份，覆盖写）——
    // 取值越大越好，便于统一归一化；null 表示该日未答题。
    public int? SleepQuality { get; set; } // 0-3  很差 / 一般 / 还不错 / 很沉很香
    public int? Awakenings { get; set; }   // 0-2  3次以上 / 1-2次 / 0次
    public int? Morning { get; set; }      // 0-3  很疲惫 / 有点昏沉 / 还行 / 神清气爽
    public int? Soreness { get; set; }     // 0-2  明显 / 轻微 / 没有
    public int? Stress { get; set; }       // 0-2  紧绷 / 一般 / 放松
    public string? Disturb { get; set; }   // 干扰因素 CSV：alcohol,caffeine,latemeal,intense,sick
    public string? Source { get; set; }    // watch / manual（仅用于展示来源）
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>饭圈互动通知：有人评论/点赞/关注你时生成。UserId=接收者，ActorId=触发者。</summary>
public class NotificationEntity
{
    public long Id { get; set; }
    public string UserId { get; set; } = "";      // 接收者
    public string Kind { get; set; } = "comment";  // comment / like / follow
    public string ActorId { get; set; } = "";       // 触发者
    public string? PostId { get; set; }             // 相关帖子（评论/赞）
    public long? CommentId { get; set; }            // 相关评论（评论）
    public string? Text { get; set; }               // 评论内容预览
    public bool IsRead { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}
