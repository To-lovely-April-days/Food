using System.Text.Json;
using System.Text.Json.Serialization;
using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;

namespace EatToBeat.Api.Services;

/// <summary>饭圈：信息流 / 帖子 / 评论的查询与 DTO 组装（含作者、点赞、关注状态）。</summary>
public class CircleService
{
    private readonly AppDbContext _db;
    public CircleService(AppDbContext db) { _db = db; }

    private static readonly JsonSerializerOptions JsonOpt = new()
    { Converters = { new JsonStringEnumConverter() } };

    public static List<DefenseSystem> ParseSystems(string json)
    {
        try { return JsonSerializer.Deserialize<List<DefenseSystem>>(json, JsonOpt) ?? new(); }
        catch { return new(); }
    }
    public static string SystemsJson(List<DefenseSystem> systems) => JsonSerializer.Serialize(systems, JsonOpt);

    private static List<MetricEvidence> ParseMetrics(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return new();
        try { return JsonSerializer.Deserialize<List<MetricEvidence>>(json, JsonOpt) ?? new(); }
        catch { return new(); }
    }
    private static List<string> ParseStrings(string? json)
    {
        if (string.IsNullOrWhiteSpace(json)) return new();
        try { return JsonSerializer.Deserialize<List<string>>(json, JsonOpt) ?? new(); }
        catch { return new(); }
    }

    public async Task<List<PostDto>> FeedAsync(string viewerId, string tab, int page, int pageSize)
    {
        IQueryable<PostEntity> q = _db.Posts.AsNoTracking();
        if (tab == "mine")
            q = q.Where(p => p.UserId == viewerId).OrderByDescending(p => p.CreatedAt);
        else if (tab == "following")
        {
            var ids = await _db.Follows.Where(f => f.FollowerId == viewerId).Select(f => f.FolloweeId).ToListAsync();
            q = q.Where(p => ids.Contains(p.UserId)).OrderByDescending(p => p.CreatedAt);
        }
        else if (tab == "top")
            q = q.OrderByDescending(p => p.Health).ThenByDescending(p => p.CreatedAt);
        else
            q = q.OrderByDescending(p => p.CreatedAt);

        var posts = await q.Skip((page - 1) * pageSize).Take(pageSize).ToListAsync();
        return await ToDtosAsync(posts, viewerId);
    }

    public async Task<PostDto?> PostAsync(string viewerId, string id)
    {
        var p = await _db.Posts.AsNoTracking().FirstOrDefaultAsync(x => x.Id == id);
        if (p is null) return null;
        return (await ToDtosAsync(new List<PostEntity> { p }, viewerId)).FirstOrDefault();
    }

    // ---------- 关注页：推荐关注 ----------
    /// <summary>为你推荐：有发帖、非本人、未关注的用户，按均分/发帖数排序。</summary>
    public async Task<List<SuggestedUser>> SuggestedUsersAsync(string viewerId, int take = 8)
    {
        var followed = await _db.Follows.Where(f => f.FollowerId == viewerId).Select(f => f.FolloweeId).ToListAsync();
        var exclude = new HashSet<string>(followed) { viewerId };

        var stats = (await _db.Posts.AsNoTracking()
            .GroupBy(p => p.UserId)
            .Select(g => new { UserId = g.Key, Count = g.Count(), Avg = g.Average(x => (double)x.Health) })
            .ToListAsync())
            .Where(s => !exclude.Contains(s.UserId))
            .OrderByDescending(s => s.Avg).ThenByDescending(s => s.Count)
            .Take(take).ToList();

        var ids = stats.Select(s => s.UserId).ToList();
        if (ids.Count == 0) return new();
        var users = await _db.Users.AsNoTracking().Where(u => ids.Contains(u.Id)).ToListAsync();
        var avatars = (await _db.Avatars.Where(a => ids.Contains(a.UserId)).Select(a => a.UserId).ToListAsync()).ToHashSet();
        var dom = await DominantSystemAsync(ids);

        return stats.Select(s =>
        {
            var u = users.FirstOrDefault(x => x.Id == s.UserId);
            var name = !string.IsNullOrWhiteSpace(u?.Name) ? u!.Name! : "美食家";
            var avg = (int)Math.Round(s.Avg);
            var tag = dom.TryGetValue(s.UserId, out var sy) ? SysTag(sy) : "均衡饮食";
            var reason = avg >= 90
                ? $"高分玩家 · 均分 {avg} · 已发 {s.Count} 帖"
                : $"均分 {avg} · 已发 {s.Count} 帖";
            return new SuggestedUser(s.UserId, name, avatars.Contains(s.UserId), tag, reason, false);
        }).ToList();
    }

    /// <summary>今天在吃：我关注的人，最近 24h 发帖标记 hasNew，按活跃度排序。</summary>
    public async Task<List<FollowingUser>> FollowingUsersAsync(string viewerId)
    {
        var ids = await _db.Follows.Where(f => f.FollowerId == viewerId).Select(f => f.FolloweeId).ToListAsync();
        if (ids.Count == 0) return new();
        var users = await _db.Users.AsNoTracking().Where(u => ids.Contains(u.Id)).ToListAsync();
        var avatars = (await _db.Avatars.Where(a => ids.Contains(a.UserId)).Select(a => a.UserId).ToListAsync()).ToHashSet();
        var last = (await _db.Posts.AsNoTracking().Where(p => ids.Contains(p.UserId))
            .GroupBy(p => p.UserId).Select(g => new { UserId = g.Key, Last = g.Max(x => x.CreatedAt) }).ToListAsync())
            .ToDictionary(x => x.UserId, x => x.Last);
        var since = DateTime.UtcNow.AddHours(-24);
        return ids.Select(id =>
        {
            var u = users.FirstOrDefault(x => x.Id == id);
            var name = !string.IsNullOrWhiteSpace(u?.Name) ? u!.Name! : "美食家";
            var has = last.TryGetValue(id, out var lp);
            var ms = has ? new DateTimeOffset(DateTime.SpecifyKind(lp, DateTimeKind.Unspecified), TimeSpan.Zero).ToUnixTimeMilliseconds() : 0L;
            return new { id, name, hasAvatar = avatars.Contains(id), hasNew = has && lp >= since, last = has ? lp : DateTime.MinValue, ms };
        })
        .OrderByDescending(x => x.hasNew).ThenByDescending(x => x.last)
        .Select(x => new FollowingUser(x.id, x.name, x.hasAvatar, x.hasNew, x.ms)).ToList();
    }

    // ---------- 高分榜 ----------
    public async Task<LeaderboardResult> LeaderboardAsync(string viewerId, string period)
    {
        // 以自然周期计（北京时间）：本周=从周日 00:00 到下周日；本月=从当月 1 号
        var nowBj = DateTime.UtcNow.AddHours(8);
        DateTime? from;
        string label;
        if (period == "all")
        {
            from = null;
            label = "总榜 · 全部时间 · 实时";
        }
        else if (period == "month")
        {
            var mStart = new DateTime(nowBj.Year, nowBj.Month, 1);
            from = mStart.AddHours(-8); // 北京 → UTC
            label = $"按 AI 健康指数排名 · {mStart:M 月 d 日}起 · 月末结算";
        }
        else // 本周：周日为一周开始
        {
            var wStart = nowBj.Date.AddDays(-(int)nowBj.DayOfWeek); // 最近的周日 00:00（北京）
            var wEnd = wStart.AddDays(7);
            from = wStart.AddHours(-8); // 北京 → UTC
            label = $"按 AI 健康指数排名 · {wStart:M 月 d 日}–{wEnd:M 月 d 日} · 周日结算";
        }

        IQueryable<PostEntity> baseQ = _db.Posts.AsNoTracking();
        if (from != null) baseQ = baseQ.Where(p => p.CreatedAt >= from);

        // 每人只保留最高分的一道菜，避免同一人刷屏，榜单是「不同人的招牌菜」
        var all = await baseQ.ToListAsync();
        var best = all
            .GroupBy(p => p.UserId)
            .Select(g => g.OrderByDescending(p => p.Health).ThenByDescending(p => p.CreatedAt).First())
            .OrderByDescending(p => p.Health).ThenByDescending(p => p.CreatedAt)
            .ToList();

        var top = best.Take(50).ToList();
        var dtos = await ToDtosAsync(top, viewerId);
        var entries = dtos.Select((d, i) => new LeaderboardEntry(i + 1, d)).ToList();

        // 我的名次：在「每人最佳」榜里找自己
        MyRankInfo? me = null;
        var idx = best.FindIndex(p => p.UserId == viewerId);
        if (idx >= 0)
        {
            var mine = best[idx];
            var rank = idx + 1;
            var toTop10 = (rank > 10 && best.Count >= 10) ? Math.Max(1, best[9].Health - mine.Health + 1) : 0;
            me = new MyRankInfo(rank, mine.Health, mine.FoodName, toTop10, true);
        }
        return new LeaderboardResult(entries, me, label);
    }

    private async Task<Dictionary<string, DefenseSystem>> DominantSystemAsync(List<string> userIds)
    {
        var rows = await _db.Posts.AsNoTracking().Where(p => userIds.Contains(p.UserId))
            .Select(p => new { p.UserId, p.SystemsJson }).ToListAsync();
        var dict = new Dictionary<string, DefenseSystem>();
        foreach (var g in rows.GroupBy(r => r.UserId))
        {
            var counts = new Dictionary<DefenseSystem, int>();
            foreach (var r in g)
                foreach (var s in ParseSystems(r.SystemsJson))
                    counts[s] = counts.GetValueOrDefault(s) + 1;
            if (counts.Count > 0) dict[g.Key] = counts.OrderByDescending(kv => kv.Value).First().Key;
        }
        return dict;
    }

    private static string SysTag(DefenseSystem s) => s switch
    {
        DefenseSystem.angiogenesis => "血管养护",
        DefenseSystem.regeneration => "细胞再生",
        DefenseSystem.microbiome => "肠道菌群",
        DefenseSystem.dna => "DNA 守护",
        DefenseSystem.immunity => "免疫加强",
        _ => "均衡饮食",
    };

    public async Task<List<CommentDto>> CommentsAsync(string viewerId, string postId)
    {
        var cms = await _db.Comments.AsNoTracking()
            .Where(c => c.PostId == postId).OrderByDescending(c => c.CreatedAt).ToListAsync();
        var authors = await AuthorsAsync(cms.Select(c => c.UserId).Distinct().ToList(), viewerId);
        return cms.Select(c => new CommentDto(
            c.Id, authors[c.UserId], c.Text, c.LikeCount, Rel(c.CreatedAt))).ToList();
    }

    private async Task<List<PostDto>> ToDtosAsync(List<PostEntity> posts, string viewerId)
    {
        var authors = await AuthorsAsync(posts.Select(p => p.UserId).Distinct().ToList(), viewerId);
        var postIds = posts.Select(p => p.Id).ToList();
        var liked = (await _db.PostLikes.Where(l => l.UserId == viewerId && postIds.Contains(l.PostId))
            .Select(l => l.PostId).ToListAsync()).ToHashSet();
        var hasImg = (await _db.PostImages.Where(im => postIds.Contains(im.PostId))
            .Select(im => im.PostId).ToListAsync()).ToHashSet();
        return posts.Select(p => new PostDto(
            p.Id, authors[p.UserId], p.FoodName, p.Caption,
            ParseSystems(p.SystemsJson), p.Topic,
            p.Health, p.AntiInflam, p.AntiOxidant, p.Fiber, p.Glycemic, p.Grade, p.Why,
            p.LikeCount, p.CommentCount, liked.Contains(p.Id), hasImg.Contains(p.Id), Rel(p.CreatedAt),
            p.Beat, ParseMetrics(p.MetricsJson), p.Formula ?? "", ParseStrings(p.IngredientsJson))).ToList();
    }

    private async Task<Dictionary<string, CircleAuthor>> AuthorsAsync(List<string> userIds, string viewerId)
    {
        var users = await _db.Users.AsNoTracking().Where(u => userIds.Contains(u.Id)).ToListAsync();
        var avatars = (await _db.Avatars.Where(a => userIds.Contains(a.UserId)).Select(a => a.UserId).ToListAsync()).ToHashSet();
        var follows = (await _db.Follows.Where(f => f.FollowerId == viewerId && userIds.Contains(f.FolloweeId))
            .Select(f => f.FolloweeId).ToListAsync()).ToHashSet();
        var dict = new Dictionary<string, CircleAuthor>();
        foreach (var id in userIds)
        {
            var u = users.FirstOrDefault(x => x.Id == id);
            var name = !string.IsNullOrWhiteSpace(u?.Name) ? u!.Name! : "美食家";
            dict[id] = new CircleAuthor(id, name, avatars.Contains(id), null, id != viewerId && follows.Contains(id));
        }
        return dict;
    }

    // 相对时间（北京时间）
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
