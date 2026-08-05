using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;

namespace EatToBeat.Api.Services;

/// <summary>
/// 饭圈互动通知：评论 / 点赞 / 关注。写入侧由 CircleService 的变更端点调用 Add()，
/// 读取侧提供未读数、列表、标记已读；开屏拉「最近未读评论」用于弹窗触达。
/// </summary>
public class NotificationService
{
    private readonly AppDbContext _db;
    public NotificationService(AppDbContext db) { _db = db; }

    /// <summary>入队一条通知（自己触发自己时跳过；调用方负责 SaveChanges）。</summary>
    public void Add(string recipientId, string actorId, string kind,
        string? postId = null, long? commentId = null, string? text = null)
    {
        if (string.IsNullOrEmpty(recipientId) || recipientId == actorId) return;
        var t = string.IsNullOrWhiteSpace(text) ? null : (text!.Length > 140 ? text[..140] : text);
        _db.Notifications.Add(new NotificationEntity
        {
            UserId = recipientId, ActorId = actorId, Kind = kind,
            PostId = postId, CommentId = commentId, Text = t,
        });
    }

    public Task<int> UnreadCountAsync(string uid) =>
        _db.Notifications.CountAsync(n => n.UserId == uid && !n.IsRead);

    public Task<int> MarkAllReadAsync(string uid) =>
        _db.Notifications.Where(n => n.UserId == uid && !n.IsRead)
            .ExecuteUpdateAsync(s => s.SetProperty(n => n.IsRead, true));

    public Task<int> MarkReadAsync(string uid, long id) =>
        _db.Notifications.Where(n => n.UserId == uid && n.Id == id)
            .ExecuteUpdateAsync(s => s.SetProperty(n => n.IsRead, true));

    public async Task<List<NotificationDto>> ListAsync(string uid, string filter, int page, int pageSize)
    {
        var q = _db.Notifications.AsNoTracking().Where(n => n.UserId == uid);
        q = filter switch
        {
            "comment" => q.Where(n => n.Kind == "comment"),
            "like"    => q.Where(n => n.Kind == "like"),
            "follow"  => q.Where(n => n.Kind == "follow"),
            _         => q,
        };
        var items = await q.OrderByDescending(n => n.CreatedAt)
            .Skip((page - 1) * pageSize).Take(pageSize).ToListAsync();
        return await ToDtosAsync(items);
    }

    /// <summary>最近一条未读「评论」——开屏弹窗触达用。</summary>
    public async Task<NotificationDto?> LatestUnreadCommentAsync(string uid)
    {
        var n = await _db.Notifications.AsNoTracking()
            .Where(x => x.UserId == uid && !x.IsRead && x.Kind == "comment")
            .OrderByDescending(x => x.CreatedAt).FirstOrDefaultAsync();
        if (n is null) return null;
        return (await ToDtosAsync(new List<NotificationEntity> { n })).FirstOrDefault();
    }

    private async Task<List<NotificationDto>> ToDtosAsync(List<NotificationEntity> items)
    {
        if (items.Count == 0) return new();
        var actorIds = items.Select(i => i.ActorId).Distinct().ToList();
        var users = await _db.Users.AsNoTracking().Where(u => actorIds.Contains(u.Id))
            .Select(u => new { u.Id, u.Name }).ToListAsync();
        var avatars = (await _db.Avatars.Where(a => actorIds.Contains(a.UserId))
            .Select(a => a.UserId).ToListAsync()).ToHashSet();
        var postIds = items.Where(i => i.PostId != null).Select(i => i.PostId!).Distinct().ToList();
        var posts = await _db.Posts.AsNoTracking().Where(p => postIds.Contains(p.Id))
            .Select(p => new { p.Id, p.FoodName }).ToListAsync();
        var hasImg = (await _db.PostImages.Where(im => postIds.Contains(im.PostId))
            .Select(im => im.PostId).ToListAsync()).ToHashSet();

        return items.Select(n =>
        {
            var u = users.FirstOrDefault(x => x.Id == n.ActorId);
            var name = !string.IsNullOrWhiteSpace(u?.Name) ? u!.Name! : "美食家";
            var post = n.PostId != null ? posts.FirstOrDefault(p => p.Id == n.PostId) : null;
            return new NotificationDto(
                n.Id, n.Kind, n.ActorId, name, avatars.Contains(n.ActorId),
                n.PostId, post?.FoodName, n.PostId != null && hasImg.Contains(n.PostId),
                n.Text, Rel(n.CreatedAt), n.IsRead);
        }).ToList();
    }

    // 相对时间（与 CircleService 一致）
    private static string Rel(DateTime utc)
    {
        var span = DateTime.UtcNow - utc;
        if (span.TotalMinutes < 1) return "刚刚";
        if (span.TotalMinutes < 60) return $"{(int)span.TotalMinutes} 分钟前";
        if (span.TotalHours < 24) return $"{(int)span.TotalHours} 小时前";
        if (span.TotalDays < 30) return $"{(int)span.TotalDays} 天前";
        return utc.AddHours(8).ToString("yyyy-MM-dd");
    }
}
