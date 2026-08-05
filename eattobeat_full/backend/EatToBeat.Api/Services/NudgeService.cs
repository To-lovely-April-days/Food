using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Services;

/// <summary>
/// AI 营养顾问 · 实时 nudge（确定性）。按 D 表：每天最多 1 条；只有「刚打完卡」才允许弹窗；
/// 全局仲裁 补全型 &gt; 连击鼓励 &gt; 趋势预警；被忽略降频；文案只出正向勾子、无羞辱、不下判断。
/// 频控状态存库（NudgeDelivery），每用户每天最多一条投递记录。
/// </summary>
public class NudgeService
{
    private readonly AppDbContext _db;
    private readonly SummaryService _summary;
    private readonly NutritionService _nutri;
    private readonly FoodStore _store;

    public NudgeService(AppDbContext db, SummaryService summary, NutritionService nutri, FoodStore store)
    { _db = db; _summary = summary; _nutri = nutri; _store = store; }

    private static readonly Dictionary<DefenseSystem, string> SysCn = new()
    {
        [DefenseSystem.angiogenesis] = "血管",
        [DefenseSystem.regeneration] = "再生",
        [DefenseSystem.microbiome] = "菌群",
        [DefenseSystem.dna] = "DNA",
        [DefenseSystem.immunity] = "免疫",
    };

    private static readonly int[] Milestones = { 3, 7, 14, 30, 60, 100, 200, 365 };

    private string NameOf(DailyLog l) =>
        !string.IsNullOrWhiteSpace(l.Name) ? l.Name! : (_store.Get(l.FoodId)?.NameCn ?? "");

    /// <summary>取今天该给这个用户的唯一 nudge（无则 null）。justLogged=刚打完卡这一时机。</summary>
    public NudgeDto? GetForToday(string userId, DateOnly today, int nowBjHour, bool justLogged)
    {
        var existing = _db.Nudges.FirstOrDefault(n => n.UserId == userId && n.Date == today);
        if (existing != null)
        {
            if (existing.Dismissed) return null;
            // 补全型若今天已凑齐 5 系统，则失效
            if (existing.Type == "complete" && _summary.Day(userId, today).CoverageCount >= 5)
            {
                existing.Dismissed = true;
                _db.SaveChanges();
                return null;
            }
            bool popupNow = justLogged && existing.Type == "complete" && !existing.PopupShown;
            if (popupNow) { existing.PopupShown = true; _db.SaveChanges(); }
            return ToDto(existing, popupNow);
        }

        // 今天还没投递过 → 计算候选并仲裁
        var candidate = BuildCandidate(userId, today, nowBjHour);
        if (candidate == null) return null;

        var row = new NudgeDelivery
        {
            UserId = userId, Date = today,
            Type = candidate.Type, NudgeKey = candidate.Key,
            Title = candidate.Title, Body = candidate.Body,
        };
        bool popup = justLogged && candidate.Type == "complete";
        row.PopupShown = popup;
        _db.Nudges.Add(row);
        _db.SaveChanges();
        return candidate with { Popup = popup };
    }

    /// <summary>用户点「知道了」→ 当天不再出。</summary>
    public void Dismiss(string userId, DateOnly today)
    {
        var row = _db.Nudges.FirstOrDefault(n => n.UserId == userId && n.Date == today);
        if (row != null && !row.Dismissed) { row.Dismissed = true; _db.SaveChanges(); }
    }

    private NudgeDto ToDto(NudgeDelivery n, bool popup) =>
        new(n.Type, n.NudgeKey, n.Title, n.Body,
            n.Type == "complete" ? "去记一笔" : null, popup,
            n.NudgeKey.EndsWith(":severe"));

    // ---- 候选计算（优先级：补全型 > 连击 > 趋势）----
    private NudgeDto? BuildCandidate(string userId, DateOnly today, int nowBjHour)
    {
        return Complete(userId, today, nowBjHour) ?? StreakCheer(userId, today) ?? Trend(userId, today);
    }

    // 补全型：当天覆盖<5，且还在能补的时间窗内（早6–晚21），还有系统没点亮
    private NudgeDto? Complete(string userId, DateOnly today, int nowBjHour)
    {
        if (nowBjHour < 6 || nowBjHour >= 21) return null;
        var day = _summary.Day(userId, today);
        if (day.CoverageCount >= 5) return null;
        var missing = day.Suggestions.System;
        if (missing == null) return null;

        // 降频：最近 3 天的补全型若都被忽略（未 dismiss），则降为每 3 天最多 1 次
        var recent = _db.Nudges
            .Where(n => n.UserId == userId && n.Type == "complete" && n.Date >= today.AddDays(-3) && n.Date < today)
            .ToList();
        bool ignoredStreak = recent.Count >= 3 && recent.All(n => !n.Dismissed);
        if (ignoredStreak && recent.Any(n => n.Date >= today.AddDays(-2))) return null;

        var sysCn = SysCn[missing.Value];
        var foods = day.Suggestions.FoodIds
            .Select(id => _store.Get(id)?.NameCn).Where(n => !string.IsNullOrWhiteSpace(n)).Take(2).ToList();
        string pick = foods.Count > 0 ? string.Join(" / ", foods) : $"一样{sysCn}系统的食物";
        string meal = nowBjHour < 10 ? "早餐" : nowBjHour < 15 ? "午餐" : "晚餐";
        return new NudgeDto("complete", "complete",
            $"还差一点点就满环",
            $"今天覆盖 {day.CoverageCount}/5，「{sysCn}」还没点亮——{pick} 任选一样，{meal}加上就齐了。",
            "去记一笔", false, false);
    }

    // 连击鼓励：streak 命中里程碑且从未发过 → 提示条 + 红点（不弹窗）
    private NudgeDto? StreakCheer(string userId, DateOnly today)
    {
        int streak = _summary.Week(userId, today).Streak;
        if (!Milestones.Contains(streak)) return null;
        var key = $"m{streak}";
        if (_db.Nudges.Any(n => n.UserId == userId && n.Type == "streak" && n.NudgeKey == key)) return null;
        return new NudgeDto("streak", key,
            $"连续打卡 {streak} 天 🎉",
            $"稳住了！{streak} 天没断过，这份坚持本身就很顶。继续每天记一笔就好。",
            null, false, false);
    }

    // 趋势预警：某成分/系统连续 ≥5 天偏离（温和措辞）；≥14 天追加「可咨询专业人士」
    private NudgeDto? Trend(string userId, DateOnly today)
    {
        var start = today.AddDays(-20);
        var logs = _db.Logs.Where(l => l.UserId == userId && l.Date >= start && l.Date <= today).ToList();
        var days = logs.Select(l => l.Date).Distinct().OrderByDescending(d => d).ToList();
        if (days.Count < 5) return null;

        // 从最近的记录日往前，数连续「纤维偏低」的天数
        int fiberLow = 0;
        foreach (var d in days)
        {
            var names = logs.Where(l => l.Date == d).Select(NameOf).Where(n => n.Length > 0).ToList();
            if (_nutri.AnalyzeNames(names).Fiber == 0) fiberLow++; else break;
        }
        // 每个系统连续未覆盖的天数
        DefenseSystem? worstSys = null; int worstMiss = 0;
        foreach (var s in Enum.GetValues<DefenseSystem>())
        {
            int miss = 0;
            foreach (var d in days)
            {
                var covered = logs.Where(l => l.Date == d).SelectMany(l => _summary.SystemsOf(l)).Distinct();
                if (!covered.Contains(s)) miss++; else break;
            }
            if (miss > worstMiss) { worstMiss = miss; worstSys = s; }
        }

        // 选最突出的一项（系统缺口优先于纤维，若二者都达标；这里取更长的连续偏离）
        bool fiberHit = fiberLow >= 5;
        bool sysHit = worstMiss >= 5 && worstSys != null;
        if (!fiberHit && !sysHit) return null;

        bool pickSys = sysHit && (!fiberHit || worstMiss >= fiberLow);
        int span = pickSys ? worstMiss : fiberLow;
        bool severe = span >= 14;
        string key = pickSys ? $"sys:{worstSys}" : "fiber";
        if (severe) key += ":severe";

        // 同类 7 天内不重复
        var baseKey = pickSys ? $"sys:{worstSys}" : "fiber";
        if (_db.Nudges.Any(n => n.UserId == userId && n.Type == "trend"
                && n.Date >= today.AddDays(-6) && (n.NudgeKey == baseKey || n.NudgeKey == baseKey + ":severe")))
            return null;

        string title, body;
        if (pickSys)
        {
            var cn = SysCn[worstSys!.Value];
            title = $"「{cn}」系统好久没照顾了";
            body = $"最近连着几天没覆盖到{cn}，加一样对应食物就能拉回来，很好补。";
        }
        else
        {
            title = "给纤维加点料";
            body = "最近几天膳食纤维都偏低，明天加点燕麦 / 莓果 / 全谷就能补上。";
        }
        if (severe) body += "这个情况持续了两周多，如果需要，也可以咨询专业人士看看。";
        return new NudgeDto("trend", key, title, body, null, false, severe);
    }
}
