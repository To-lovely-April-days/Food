using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;

namespace EatToBeat.Api.Data;

/// <summary>
/// 用户数据持久化（MySQL）。食物目录仍由 FoodStore 内存只读提供，
/// 这里只存账号、每日记录、画像、验证码、风险评估历史。
/// </summary>
public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }

    public DbSet<UserEntity> Users => Set<UserEntity>();
    public DbSet<OtpEntity> Otps => Set<OtpEntity>();
    public DbSet<DailyLog> Logs => Set<DailyLog>();
    public DbSet<NudgeDelivery> Nudges => Set<NudgeDelivery>();
    public DbSet<ProfileRow> Profiles => Set<ProfileRow>();
    public DbSet<RiskResultEntity> RiskResults => Set<RiskResultEntity>();
    public DbSet<AvatarEntity> Avatars => Set<AvatarEntity>();
    public DbSet<PostEntity> Posts => Set<PostEntity>();
    public DbSet<PostImageEntity> PostImages => Set<PostImageEntity>();
    public DbSet<CommentEntity> Comments => Set<CommentEntity>();
    public DbSet<PostLikeEntity> PostLikes => Set<PostLikeEntity>();
    public DbSet<FollowEntity> Follows => Set<FollowEntity>();
    public DbSet<NotificationEntity> Notifications => Set<NotificationEntity>();
    public DbSet<BiometricEntity> Biometrics => Set<BiometricEntity>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<UserEntity>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasMaxLength(32);
            e.Property(x => x.Phone).HasMaxLength(20);
            e.Property(x => x.AppleSub).HasMaxLength(128);
            e.Property(x => x.Name).HasMaxLength(64);
            e.HasIndex(x => x.Phone);
            e.HasIndex(x => x.AppleSub);
        });

        b.Entity<OtpEntity>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.Phone).HasMaxLength(20);
            e.Property(x => x.Code).HasMaxLength(8);
            e.HasIndex(x => x.Phone);
        });

        b.Entity<DailyLog>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasMaxLength(32);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.FoodId).HasMaxLength(64);
            e.Property(x => x.Name).HasMaxLength(64);
            e.Property(x => x.Time).HasMaxLength(8);
            e.Property(x => x.Meal).HasMaxLength(16);
            e.HasIndex(x => new { x.UserId, x.Date });
        });

        b.Entity<NudgeDelivery>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.Type).HasMaxLength(16);
            e.Property(x => x.NudgeKey).HasMaxLength(32);
            e.Property(x => x.Title).HasMaxLength(64);
            e.Property(x => x.Body).HasColumnType("text");
            e.HasIndex(x => new { x.UserId, x.Date });
        });

        b.Entity<ProfileRow>(e =>
        {
            e.HasKey(x => x.UserId);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.SystemWeightsJson).HasColumnType("text");
            e.Property(x => x.ExclusionsJson).HasColumnType("text");
            e.Property(x => x.RecommendedFoodIdsJson).HasColumnType("text");
        });

        b.Entity<AvatarEntity>(e =>
        {
            e.HasKey(x => x.UserId);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.Data).HasColumnType("longblob");
            e.Property(x => x.ContentType).HasMaxLength(64);
        });

        b.Entity<RiskResultEntity>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.ZoneKey).HasMaxLength(16);
            e.Property(x => x.ZoneLabel).HasMaxLength(32);
            e.Property(x => x.ZoneColor).HasMaxLength(16);
            e.Property(x => x.Summary).HasColumnType("text");
            e.Property(x => x.ActionsJson).HasColumnType("text");
            e.Property(x => x.AnswersJson).HasColumnType("text");
            e.Property(x => x.Sex).HasMaxLength(16);
            e.HasIndex(x => new { x.UserId, x.CreatedAt });
        });

        b.Entity<PostEntity>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.Id).HasMaxLength(16);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.FoodName).HasMaxLength(64);
            e.Property(x => x.Caption).HasColumnType("text");
            e.Property(x => x.SystemsJson).HasColumnType("text");
            e.Property(x => x.Topic).HasMaxLength(32);
            e.Property(x => x.Visibility).HasMaxLength(16);
            e.Property(x => x.Fiber).HasMaxLength(8);
            e.Property(x => x.Glycemic).HasMaxLength(8);
            e.Property(x => x.Grade).HasMaxLength(16);
            e.Property(x => x.Why).HasColumnType("text");
            e.Property(x => x.Formula).HasColumnType("text");
            e.Property(x => x.MetricsJson).HasColumnType("text");
            e.Property(x => x.IngredientsJson).HasColumnType("text");
            e.HasIndex(x => x.CreatedAt);
            e.HasIndex(x => new { x.UserId, x.CreatedAt });
        });

        b.Entity<PostImageEntity>(e =>
        {
            e.HasKey(x => x.PostId);
            e.Property(x => x.PostId).HasMaxLength(16);
            e.Property(x => x.Data).HasColumnType("longblob");
            e.Property(x => x.ContentType).HasMaxLength(64);
        });

        b.Entity<CommentEntity>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.PostId).HasMaxLength(16);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.Text).HasColumnType("text");
            e.HasIndex(x => new { x.PostId, x.CreatedAt });
        });

        b.Entity<PostLikeEntity>(e =>
        {
            e.HasKey(x => new { x.PostId, x.UserId });
            e.Property(x => x.PostId).HasMaxLength(16);
            e.Property(x => x.UserId).HasMaxLength(32);
        });

        b.Entity<FollowEntity>(e =>
        {
            e.HasKey(x => new { x.FollowerId, x.FolloweeId });
            e.Property(x => x.FollowerId).HasMaxLength(32);
            e.Property(x => x.FolloweeId).HasMaxLength(32);
        });

        b.Entity<NotificationEntity>(e =>
        {
            e.HasKey(x => x.Id);
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.Kind).HasMaxLength(16);
            e.Property(x => x.ActorId).HasMaxLength(32);
            e.Property(x => x.PostId).HasMaxLength(16);
            e.Property(x => x.Text).HasColumnType("text");
            e.HasIndex(x => new { x.UserId, x.CreatedAt });
        });

        b.Entity<BiometricEntity>(e =>
        {
            e.HasKey(x => new { x.UserId, x.Date });
            e.Property(x => x.UserId).HasMaxLength(32);
            e.Property(x => x.Disturb).HasMaxLength(128);
            e.Property(x => x.Source).HasMaxLength(16);
        });
    }
}

/// <summary>画像的持久化行（List 字段以 JSON 文本存储）。</summary>
public class ProfileRow
{
    public string UserId { get; set; } = "";
    public string SystemWeightsJson { get; set; } = "[]";
    public string ExclusionsJson { get; set; } = "[]";
    public string RecommendedFoodIdsJson { get; set; } = "[]";
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
