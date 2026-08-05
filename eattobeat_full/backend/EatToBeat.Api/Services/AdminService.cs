using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;

namespace EatToBeat.Api.Services;

/// <summary>
/// 后台管理：聚合真实数据库里的用户与打卡，算出概览/增长/明细所需指标。
/// 只用库里真实有的字段（账号、注册时间、打卡、覆盖率、风险评估），不编造付费/平台/渠道。
/// </summary>
public class AdminService
{
    private readonly AppDbContext _db;
    private readonly FoodStore _store;
    private readonly RecipeStore _recipes;
    public AdminService(AppDbContext db, FoodStore store, RecipeStore recipes)
    { _db = db; _store = store; _recipes = recipes; }

    private const string RecipePrefix = "recipe:";
    private List<DefenseSystem> SystemsOf(string foodId) =>
        foodId.StartsWith(RecipePrefix)
            ? _recipes.SystemsOf(foodId[RecipePrefix.Length..])
            : _store.SystemsOf(foodId);

    // 以北京时间(UTC+8)为“今天”
    private static DateOnly Today() => DateOnly.FromDateTime(DateTime.UtcNow.AddHours(8));

    public async Task<AdminUsersResult> UsersAsync()
    {
        var today = Today();
        var users = await _db.Users.AsNoTracking().OrderByDescending(u => u.CreatedAt).ToListAsync();
        var logs = await _db.Logs.AsNoTracking()
            .Select(l => new { l.UserId, l.Date, l.FoodId }).ToListAsync();
        var byUser = logs.GroupBy(l => l.UserId)
            .ToDictionary(g => g.Key, g => g.ToList());
        var riskCounts = (await _db.RiskResults.AsNoTracking()
                .Select(r => r.UserId).ToListAsync())
            .GroupBy(x => x).ToDictionary(g => g.Key, g => g.Count());

        var list = new List<AdminUser>(users.Count);
        foreach (var u in users)
        {
            byUser.TryGetValue(u.Id, out var ul);
            ul ??= new();
            var dates = ul.Select(x => x.Date).Distinct().ToHashSet();
            var activeToday = dates.Contains(today);
            var active7 = dates.Any(d => today.DayNumber - d.DayNumber is >= 0 and <= 6);
            var streak = Streak(dates, today);
            var covSys = ul.Where(x => x.Date == today).SelectMany(x => SystemsOf(x.FoodId)).Distinct().Count();
            var account = u.IsGuest ? "guest" : (!string.IsNullOrEmpty(u.AppleSub) ? "apple" : "phone");
            var join = DateOnly.FromDateTime(u.CreatedAt.AddHours(8));
            var name = !string.IsNullOrWhiteSpace(u.Name) ? u.Name!
                : (account == "guest" ? "游客用户" : MaskName(u.Phone));
            list.Add(new AdminUser(
                u.Id, name, Mask(u.Phone), join.ToString("yyyy-MM-dd"),
                Math.Max(0, today.DayNumber - join.DayNumber),
                account, active7, activeToday, streak, covSys * 20, ul.Count,
                riskCounts.GetValueOrDefault(u.Id, 0)));
        }
        return new AdminUsersResult(list, list.Count, DateTime.UtcNow.AddHours(8).ToString("yyyy-MM-dd HH:mm"));
    }

    // 连续打卡：从今天（或昨天起）往回数连续有记录的天数
    private static int Streak(HashSet<DateOnly> dates, DateOnly today)
    {
        if (dates.Count == 0) return 0;
        var cursor = dates.Contains(today) ? today : today.AddDays(-1);
        if (!dates.Contains(cursor)) return 0;
        var s = 0;
        while (dates.Contains(cursor)) { s++; cursor = cursor.AddDays(-1); }
        return s;
    }

    private static string Mask(string? phone) =>
        string.IsNullOrEmpty(phone) ? "—"
        : (phone.Length >= 11 ? phone[..3] + "****" + phone[^4..] : phone);

    private static string MaskName(string? phone) =>
        string.IsNullOrEmpty(phone) ? "未命名用户"
        : "用户" + (phone.Length >= 4 ? phone[^4..] : phone);
}
