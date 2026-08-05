using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Services;

/// <summary>计算每日 5×5×5 覆盖、补强建议，以及一周洞察。日志来自 MySQL。</summary>
public class SummaryService
{
    private readonly FoodStore _store;
    private readonly RecipeStore _recipes;
    private readonly AppDbContext _db;
    public SummaryService(FoodStore store, RecipeStore recipes, AppDbContext db) { _store = store; _recipes = recipes; _db = db; }

    private const string RecipePrefix = "recipe:";
    private const string PostPrefix = "post:";

    // 食谱记录(FoodId=recipe:<id>)按食谱声明的系统计；普通食物走食物库。
    private List<DefenseSystem> SystemsOf(string foodId) =>
        foodId.StartsWith(RecipePrefix)
            ? _recipes.SystemsOf(foodId[RecipePrefix.Length..])
            : _store.SystemsOf(foodId);

    // 单条记录的系统：饭圈同步记录自带 SystemsJson（库外菜也能点亮系统），否则按 FoodId 推断。
    public List<DefenseSystem> SystemsOf(DailyLog l)
    {
        if (!string.IsNullOrWhiteSpace(l.SystemsJson))
        {
            var s = CircleService.ParseSystems(l.SystemsJson!);
            if (s.Count > 0) return s;
        }
        return SystemsOf(l.FoodId);
    }

    private List<DailyLog> LogsOn(string userId, DateOnly date) =>
        _db.Logs.Where(l => l.UserId == userId && l.Date == date)
            .OrderBy(l => l.Time).ToList();

    /// <summary>某月每天的系统覆盖数（只返回有记录的日期）。</summary>
    public List<DayCoverage> Month(string userId, int year, int month)
    {
        var first = new DateOnly(year, month, 1);
        var next = first.AddMonths(1);
        var logs = _db.Logs.Where(l => l.UserId == userId && l.Date >= first && l.Date < next).ToList();
        return logs.GroupBy(l => l.Date)
            .Select(g => new DayCoverage(
                g.Key.ToString("yyyy-MM-dd"),
                g.SelectMany(l => SystemsOf(l)).Distinct().Count()))
            .OrderBy(d => d.Date)
            .ToList();
    }

    public DaySummary Day(string userId, DateOnly date)
    {
        var logs = LogsOn(userId, date);
        var covered = logs.SelectMany(l => SystemsOf(l)).Distinct().ToList();

        var rings = Enum.GetValues<DefenseSystem>()
            .Select(s => new RingState(s, covered.Contains(s))).ToList();

        var logItems = logs.Select(l =>
        {
            var isRecipe = l.FoodId.StartsWith(RecipePrefix);
            var isPost = l.FoodId.StartsWith(PostPrefix);
            var f = (isRecipe || isPost) ? null : _store.Get(l.FoodId);
            return new LogItem(l.Id, l.FoodId, f?.NameCn ?? l.Name ?? l.FoodId, l.Time, l.Meal,
                SystemsOf(l), f != null || isRecipe || isPost, l.Source, l.Score);
        }).ToList();

        // 补强建议：第一个未覆盖的系统 + 该系统下 3 个食物
        var missing = Enum.GetValues<DefenseSystem>().FirstOrDefault(s => !covered.Contains(s),
            (DefenseSystem)(-1));
        Suggestion sug;
        if ((int)missing >= 0)
        {
            var foods = _store.Query(missing.ToString(), null, null).Take(3).Select(f => f.Id).ToList();
            sug = new Suggestion(missing, foods);
        }
        else sug = new Suggestion(null, new());

        return new DaySummary(date, covered, covered.Count, rings, logItems, sug);
    }

    public WeekInsights Week(string userId, DateOnly endDate)
    {
        string[] labels = { "一", "二", "三", "四", "五", "六", "日" };
        var start = endDate.AddDays(-6);
        var lastStart = start.AddDays(-7);

        // 一次性取两周记录，避免逐日查库
        var all = _db.Logs
            .Where(l => l.UserId == userId && l.Date >= lastStart && l.Date <= endDate)
            .ToList();
        List<DefenseSystem> Sys(DateOnly d) =>
            all.Where(l => l.Date == d).SelectMany(l => SystemsOf(l)).Distinct().ToList();

        var bars = new List<DayBar>();
        double sumCov = 0; int metDays = 0;
        for (int i = 0; i < 7; i++)
        {
            var d = start.AddDays(i);
            var covered = Sys(d).Count;
            double cov = covered / 5.0;
            bars.Add(new DayBar(labels[i], d, Math.Round(cov, 2)));
            sumCov += cov;
            if (covered >= 5) metDays++;
        }

        double lastWeekSum = 0;
        for (int i = 0; i < 7; i++)
            lastWeekSum += Sys(lastStart.AddDays(i)).Count / 5.0;

        double avg = sumCov / 7.0;
        double lastAvg = lastWeekSum / 7.0;
        double delta = lastAvg <= 0 ? 0 : Math.Round((avg - lastAvg) / lastAvg, 2);

        var weekLogs = all.Where(l => l.Date >= start && l.Date <= endDate).ToList();
        var top = weekLogs.SelectMany(l => SystemsOf(l))
            .GroupBy(s => s).OrderByDescending(g => g.Count())
            .Select(g => (DefenseSystem?)g.Key).FirstOrDefault();

        double avgPerDay = Math.Round(weekLogs.SelectMany(l => SystemsOf(l)).Count() / 7.0, 1);

        return new WeekInsights(bars, Math.Round(avg, 2), avgPerDay, delta, metDays,
            Streak(endDate, all), top);
    }

    /// <summary>连续打卡天数（基于最近两周窗口）。</summary>
    private int Streak(DateOnly today, List<DailyLog> recent)
    {
        var days = recent.Select(l => l.Date).ToHashSet();
        int n = 0;
        for (var d = today; days.Contains(d); d = d.AddDays(-1)) n++;
        return n;
    }
}
