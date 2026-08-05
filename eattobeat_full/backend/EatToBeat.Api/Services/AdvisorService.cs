using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Services;

/// <summary>
/// AI 营养顾问 · 洞察内核：对用户打卡记录做**确定性**周分析，产出一份 InsightCore，
/// 供洞察页 / 周报 / nudge / 对话四处共用（不各算各的）。
/// 所有数字与结论都由规则得出；大模型只在展示层润色，不在此编数字、不下判断。
/// 红线：只描述饮食行为、只给加法建议，不诊断、不制造焦虑。
/// </summary>
public class AdvisorService
{
    private readonly AppDbContext _db;
    private readonly FoodStore _store;
    private readonly SummaryService _summary;
    private readonly NutritionService _nutri;

    public AdvisorService(AppDbContext db, FoodStore store, SummaryService summary, NutritionService nutri)
    { _db = db; _store = store; _summary = summary; _nutri = nutri; }

    private const int ColdStartDays = 5; // 近一月记录不足此数 → 冷启动，不出洞察

    private static readonly Dictionary<DefenseSystem, string> SysCn = new()
    {
        [DefenseSystem.angiogenesis] = "血管",
        [DefenseSystem.regeneration] = "再生",
        [DefenseSystem.microbiome] = "菌群",
        [DefenseSystem.dna] = "DNA",
        [DefenseSystem.immunity] = "免疫",
    };

    private string NameOf(DailyLog l) =>
        !string.IsNullOrWhiteSpace(l.Name) ? l.Name! : (_store.Get(l.FoodId)?.NameCn ?? "");

    public InsightCore Build(string userId, DateOnly today)
    {
        var weekStart = today.AddDays(-6);
        var longStart = today.AddDays(-27);

        var all = _db.Logs.Where(l => l.UserId == userId && l.Date >= longStart && l.Date <= today).ToList();
        var week = all.Where(l => l.Date >= weekStart).ToList();

        var recordDays = week.Select(l => l.Date).Distinct().Count();
        var monthRecordDays = all.Select(l => l.Date).Distinct().Count();
        var wk = _summary.Week(userId, today);

        // ---- 冷启动：记录太少不硬造洞察 ----
        if (monthRecordDays < ColdStartDays)
        {
            return new InsightCore(false, ColdStartDays - monthRecordDays, recordDays,
                wk.Streak, wk.MetDays, "洞察 · 起步中", "", 0, 0, 0, new(), new(), new());
        }

        // ---- 每天成分代理（确定性，来自内置成分库）+ 上周对照 ----
        var fiberSpark = new List<double>();
        var inflamSpark = new List<double>();
        var glySpark = new List<double>();   // 高升糖天=1（越低越好）
        var omegaSpark = new List<double>();
        int fiberHiDays = 0, inflamSum = 0, highGiDays = 0, omegaSum = 0;
        for (int i = 6; i >= 0; i--)
        {
            var d = today.AddDays(-i);
            var names = week.Where(l => l.Date == d).Select(NameOf).Where(n => n.Length > 0).ToList();
            var c = _nutri.AnalyzeNames(names);
            fiberSpark.Add(c.Fiber >= 2 ? 2 : c.Fiber == 1 ? 1 : 0);
            inflamSpark.Add(c.Inflam);
            glySpark.Add(c.HighGi ? 1 : 0);
            omegaSpark.Add(c.Omega3);
            if (c.Fiber >= 2) fiberHiDays++;
            inflamSum += c.Inflam;
            if (c.HighGi) highGiDays++;
            omegaSum += c.Omega3;
        }
        int prevInflam = 0, prevHighGi = 0, prevFiberHi = 0;
        for (int i = 1; i <= 7; i++)
        {
            var d = weekStart.AddDays(-i);
            var names = all.Where(l => l.Date == d).Select(NameOf).Where(n => n.Length > 0).ToList();
            var c = _nutri.AnalyzeNames(names);
            prevInflam += c.Inflam; prevHighGi += c.HighGi ? 1 : 0; if (c.Fiber >= 2) prevFiberHi++;
        }

        string Sign(int n) => n > 0 ? $"+{n}" : n.ToString();
        var trends = new List<InsightTrend>
        {
            new("fiber", "膳食纤维",
                fiberHiDays >= 4 ? "良好" : fiberHiDays >= 2 ? "尚可" : "偏低",
                $"{Sign(fiberHiDays - prevFiberHi)} 天", fiberHiDays >= 4, fiberHiDays < 2, fiberSpark),
            new("inflam", "抗炎倾向",
                inflamSum >= 10 ? "良好" : inflamSum >= 5 ? "尚可" : "偏低",
                Sign(inflamSum - prevInflam), inflamSum >= 8, inflamSum < 4, inflamSpark),
            new("sugar", "添加糖",
                highGiDays <= 1 ? "已达标" : highGiDays <= 3 ? "一般" : "偏高",
                $"{Sign(prevHighGi - highGiDays)} 次", highGiDays <= 1, highGiDays >= 5, glySpark),
            new("omega", "Omega-3",
                omegaSum >= 3 ? "良好" : omegaSum >= 1 ? "尚可" : "偏低",
                $"{Sign(omegaSum)} 次", omegaSum >= 3, false, omegaSpark),
        };

        // ---- 五大防御系统 · 长期覆盖（近 28 天，每系统被覆盖天数占比）----
        var byDay = all.GroupBy(l => l.Date)
            .ToDictionary(g => g.Key, g => g.SelectMany(l => _summary.SystemsOf(l)).Distinct().ToList());
        var daysLong = Math.Max(1, byDay.Count);
        var systems = Enum.GetValues<DefenseSystem>().Select(s =>
        {
            var covered = byDay.Count(kv => kv.Value.Contains(s));
            var pct = (int)Math.Round(covered * 100.0 / daysLong);
            return new InsightSystem(s, SysCn[s], pct, false);
        }).ToList();
        var weakSys = systems.OrderBy(s => s.Pct).First();
        systems = systems.Select(s => s.System == weakSys.System && s.Pct < 55
            ? s with { Weak = true } : s).ToList();

        // ---- 最常漏记的餐 ----
        string[] mealsOrder = { "早餐", "午餐", "晚餐" };
        var mealDays = mealsOrder.ToDictionary(m => m,
            m => week.Where(l => (l.Meal ?? "") == m).Select(l => l.Date).Distinct().Count());
        var weakMeal = mealDays.OrderBy(kv => kv.Value).First();

        // ---- 多样性 / 食材种数 ----
        int foodKinds = week.Select(NameOf).Where(n => n.Length > 0).Distinct().Count();
        int prevKinds = all.Where(l => l.Date >= weekStart.AddDays(-7) && l.Date < weekStart)
            .Select(NameOf).Where(n => n.Length > 0).Distinct().Count();
        int diversityDelta = foodKinds - prevKinds;

        // ---- 周均健康分：优先用本周饭圈发帖的健康分，否则按覆盖率折算 ----
        var weekPosts = _db.Posts.Where(p => p.UserId == userId && p.CreatedAt >= today.AddDays(-6).ToDateTime(TimeOnly.MinValue)).ToList();
        int weekHealth = weekPosts.Count > 0
            ? (int)Math.Round(weekPosts.Average(p => p.Health))
            : Math.Clamp((int)Math.Round(60 + wk.AvgCoverage * 40), 0, 100);

        // ---- 3 条加法建议（确定性，全部加法句式）----
        var tips = new List<InsightTip>();
        if (fiberHiDays < 4)
            tips.Add(new(tips.Count + 1, "每天加一样高纤食物",
                $"燕麦 / 鹰嘴豆 / 莓果任选，加在{weakMeal.Key}最划算——你{weakMeal.Key}的纤维缺口最大。"));
        if (weakSys.Pct < 60)
            tips.Add(new(tips.Count + 1, $"这周补 2 次「{weakSys.NameCn}」系统食物",
                $"把长期偏弱的{weakSys.NameCn}拉一拉，覆盖更均衡。"));
        if (weakMeal.Value < Math.Max(1, recordDays - 1))
            tips.Add(new(tips.Count + 1, $"{weakMeal.Key}别漏记",
                $"你{weakMeal.Key}记录最不稳，记全了顾问才看得准。"));
        if (tips.Count == 0)
            tips.Add(new(1, "保持这个节奏", "本周各项都在线，继续每天记录、多点花样就好。"));
        tips = tips.Take(3).ToList();

        // ---- 结论先行（确定性模板）----
        var improving = new List<string>();
        if (inflamSum - prevInflam > 0) improving.Add("抗炎");
        if (prevHighGi - highGiDays > 0) improving.Add("控糖");
        if (diversityDelta > 0) improving.Add("多样性");
        var shortBoards = new List<string>();
        if (fiberHiDays < 2) shortBoards.Add("膳食纤维");
        if (weakSys.Pct < 55) shortBoards.Add($"{weakSys.NameCn} 保护");
        var stable = wk.MetDays >= 5 ? "整体挺稳" : wk.MetDays >= 3 ? "整体还行" : "刚起步";
        var verdict = stable +
            (improving.Count > 0 ? $"，{string.Join("和", improving.Take(2))}在变好。" : "。") +
            (shortBoards.Count > 0 ? $"短板是{string.Join("、", shortBoards.Take(2))}，可以多补补。" : "继续保持就好。");

        return new InsightCore(true, 0, recordDays, wk.Streak, wk.MetDays,
            "本周结论 · AI", verdict, weekHealth, diversityDelta, foodKinds,
            trends, systems, tips);
    }

    // ---- 人格触发用的食材关键词（与内置成分库对齐）----
    private static readonly string[] Berry   = { "蓝莓", "草莓", "树莓", "覆盆子", "黑莓", "蔓越莓", "桑葚", "莓" };
    private static readonly string[] Omega   = { "三文鱼", "鲑鱼", "金枪鱼", "鲭鱼", "沙丁鱼", "鳕鱼", "深海鱼", "核桃" };
    private static readonly string[] Leafy   = { "菠菜", "西兰花", "西蓝花", "羽衣甘蓝", "甘蓝", "花椰菜", "菜花", "油麦菜", "生菜", "空心菜", "绿叶菜", "芥蓝", "小白菜", "上海青", "茼蒿" };
    private static readonly string[] Ferment = { "香菇", "蘑菇", "金针菇", "木耳", "菌", "菇", "纳豆", "泡菜", "酸奶", "豆", "糙米", "全麦", "荞麦", "藜麦", "全谷" };

    /// <summary>
    /// 每周结算：判定**唯一**人格（优先级从上到下，第一个命中即为本周人格；都不中→兜底「摆烂但快乐」）。
    /// 阈值来自已 review 的 C 表；触发只用已有指标；文案全部无羞辱。
    /// 自然周（周日为一周开始，北京时区），与高分榜「本周」一致。
    /// </summary>
    public WeeklyReport WeeklyReport(string userId, DateOnly today)
    {
        var wStart = today.AddDays(-(int)today.DayOfWeek);     // 最近的周日
        var wEnd = wStart.AddDays(7);
        var prevStart = wStart.AddDays(-7);

        string periodLabel = $"{wStart:M 月 d 日}–{wEnd:M 月 d 日} · 周日结算";

        var core = Build(userId, today);
        var recent = _db.Logs.Where(l => l.UserId == userId && l.Date >= prevStart && l.Date < wEnd).ToList();
        var thisWeek = recent.Where(l => l.Date >= wStart).ToList();

        var monthRecordDays = _db.Logs
            .Where(l => l.UserId == userId && l.Date > today.AddDays(-28) && l.Date <= today)
            .Select(l => l.Date).Distinct().Count();
        if (monthRecordDays < ColdStartDays)
            return new WeeklyReport(false, ColdStartDays - monthRecordDays, periodLabel,
                "chill", "摆烂但快乐", "😌", "今天也有好好吃饭，已经很棒啦",
                "记录还不多，先攒几天，人格图鉴慢慢解锁。",
                new(), thisWeek.Select(l => l.Date).Distinct().Count(), 0, core.Streak, 0, 0, 0,
                new(), new(), new(), 1, IdNoOf(userId, today), 0, 0,
                $"{wStart:MM.dd}–{wStart.AddDays(6):MM.dd}");

        // ---- 本周信号（确定性）----
        var weekNames = thisWeek.Select(NameOf).Where(n => n.Length > 0).ToList();
        int Hits(string[] keys) => weekNames.Count(n => keys.Any(k => n.Contains(k)));
        int berry = Hits(Berry), omega = Hits(Omega), leafy = Hits(Leafy), ferment = Hits(Ferment);

        int inflamSum = 0, lowGiDays = 0, highGiDays = 0, microDays = 0, metDays = 0, sysSum = 0;
        var logDays = new HashSet<DateOnly>();
        for (var d = wStart; d < wEnd && d <= today; d = d.AddDays(1))
        {
            var dayLogs = thisWeek.Where(l => l.Date == d).ToList();
            if (dayLogs.Count == 0) continue;
            logDays.Add(d);
            var names = dayLogs.Select(NameOf).Where(n => n.Length > 0).ToList();
            var c = _nutri.AnalyzeNames(names);
            inflamSum += c.Inflam;
            if (c.LowGi && !c.HighGi) lowGiDays++;
            if (c.HighGi) highGiDays++;
            var sys = dayLogs.SelectMany(l => _summary.SystemsOf(l)).Distinct().ToList();
            if (sys.Contains(DefenseSystem.microbiome)) microDays++;
            if (sys.Count >= 5) metDays++;
            sysSum += sys.Count;
        }
        int recordDays = logDays.Count;
        double inflamPerDay = recordDays > 0 ? inflamSum / (double)recordDays : 0;
        int foodKinds = weekNames.Distinct().Count();

        // 本周 vs 上周覆盖率（自然周）
        double CovAvg(DateOnly s, DateOnly e)
        {
            int days = 0; double sum = 0;
            for (var d = s; d < e; d = d.AddDays(1))
            {
                var cnt = recent.Where(l => l.Date == d).SelectMany(l => _summary.SystemsOf(l)).Distinct().Count();
                sum += cnt / 5.0; days++;
            }
            return days > 0 ? sum / days : 0;
        }
        double thisAvg = CovAvg(wStart, wEnd), prevAvg = CovAvg(prevStart, wStart);
        double delta = prevAvg <= 0 ? (thisAvg > 0 ? 1 : 0) : (thisAvg - prevAvg) / prevAvg;

        int weekHealth = core.WeekHealth, streak = core.Streak;

        // ---- 优先级判定（C 表）----
        string key, name, emoji, phrase, blurb;
        List<PersonaStat> stats;
        PersonaStat S(string l, string v) => new(l, v);
        string Pct(double x) => $"{(x >= 0 ? "+" : "")}{Math.Round(x * 100)}%";

        if (berry >= 3 && inflamPerDay >= 1.2)
        {
            key = "berry"; name = "莓果抗炎猛人"; emoji = "🫐";
            phrase = "别人跟炎症慢慢磨，我直接拿花青素糊脸";
            blurb = "这周你把花青素当武器使——莓果糊脸，炎症退散。";
            stats = new() { S("莓果打卡", $"{berry} 次"), S("抗炎日均", $"{inflamPerDay:0.0} 次") };
        }
        else if (lowGiDays >= 5 && highGiDays <= 1)
        {
            key = "sugar"; name = "控糖狠角色"; emoji = "🧋";
            phrase = "奶茶在我面前，是没有话语权的";
            blurb = "精制糖在你面前排不上号，血糖稳得像老手。";
            stats = new() { S("控糖天数", $"{lowGiDays}/7 天"), S("高糖天", $"{highGiDays} 天") };
        }
        else if (omega >= 3)
        {
            key = "omega"; name = "深海 Omega 贵族"; emoji = "🐟";
            phrase = "我的细胞膜，用的是深海料";
            blurb = "深海好油喂细胞，这周你对自己是真下本。";
            stats = new() { S("Omega 食材", $"{omega} 次"), S("周均健康分", $"{weekHealth}") };
        }
        else if (microDays >= 4 && ferment >= 3)
        {
            key = "microbiome"; name = "菌群饲养员"; emoji = "🦠";
            phrase = "我肚子里养的，是一整个生态";
            blurb = "你肚子里养着一整个生态，菌群吃得比谁都好。";
            stats = new() { S("菌群覆盖", $"{microDays}/7 天"), S("发酵/菌菇/豆", $"{ferment} 次") };
        }
        else if (leafy >= 4 && foodKinds >= 12)
        {
            key = "leafy"; name = "绿叶子机器"; emoji = "🥬";
            phrase = "我把菜市场的绿，都过了一遍";
            blurb = "菜市场的绿被你过了一遍，叶绿素管够。";
            stats = new() { S("绿叶蔬菜", $"{leafy} 次"), S("食材多样性", $"{foodKinds} 种") };
        }
        else if (delta >= 0.15 && metDays >= 3)
        {
            key = "darkhorse"; name = "进步黑马"; emoji = "🐎";
            phrase = "上周的我，还是个弟弟";
            blurb = "比上周明显更会吃了，这波进步肉眼可见。";
            stats = new() { S("较上周", Pct(delta)), S("本周达标", $"{metDays} 天") };
        }
        else if (streak >= 14 && metDays >= 5)
        {
            key = "steady"; name = "稳如老狗选手"; emoji = "🐕";
            phrase = "不整花活，就是每天都稳";
            blurb = "不整花活，就是每天稳稳地把饭吃好。";
            stats = new() { S("连续打卡", $"{streak} 天"), S("本周达标", $"{metDays} 天") };
        }
        else
        {
            key = "chill"; name = "摆烂但快乐"; emoji = "😌";
            phrase = "今天也有好好吃饭，已经很棒啦";
            blurb = "节奏松一点也没关系，能记录、能吃饭就是赢。";
            stats = new() { S("本周记录", $"{recordDays} 天"), S("周均健康分", $"{weekHealth}") };
        }

        // 高频食物（证件卡 TOP FOODS）：本周记录名按次数取前 3
        var topFoods = weekNames.GroupBy(n => n)
            .Select(g => new PersonaFood(g.Key, g.Count()))
            .OrderByDescending(f => f.Count).ThenBy(f => f.Name)
            .Take(3).ToList();
        // 等级（Lv）：由真实信号折算，非编造
        int level = Math.Clamp(1 + metDays + (recordDays >= 6 ? 1 : 0) + (streak >= 14 ? 2 : 0), 1, 9);

        // 体检报告 KPI：较上周健康分、平均系统覆盖(0-5)、日期短标
        int hThis = Math.Clamp((int)Math.Round(60 + thisAvg * 40), 0, 100);
        int hPrev = Math.Clamp((int)Math.Round(60 + prevAvg * 40), 0, 100);
        int wowHealth = hThis - hPrev;
        int avgSystems = recordDays > 0 ? Math.Clamp((int)Math.Round(sysSum / (double)recordDays), 0, 5) : 0;
        string rangeShort = $"{wStart:MM.dd}–{wStart.AddDays(6):MM.dd}";

        return new WeeklyReport(true, 0, periodLabel, key, name, emoji, phrase, blurb, stats,
            recordDays, metDays, streak, weekHealth, foodKinds, core.DiversityDelta,
            core.Trends, core.Tips, topFoods, level, IdNoOf(userId, today),
            wowHealth, avgSystems, rangeShort);
    }

    /// 证件编号：年·W周·6 位稳定序号（按 userId 确定性生成，不随进程变）。
    private static string IdNoOf(string userId, DateOnly today)
    {
        int seq = 0;
        foreach (var ch in userId) seq = (seq * 31 + ch) % 1000000;
        seq = Math.Abs(seq);
        int week = System.Globalization.ISOWeek.GetWeekOfYear(today.ToDateTime(TimeOnly.MinValue));
        return $"{today.Year}·W{week:D2}·{seq:D6}";
    }

    /// <summary>把洞察内核压成一段给对话顾问当依据的事实文本（模型只能据此措辞）。</summary>
    public string ChatFacts(string userId, DateOnly today)
    {
        var c = Build(userId, today);
        if (!c.Ready)
            return $"用户记录还不足（近一月 {c.RecordDays} 天，还需 {c.NeedDays} 天才够画像）。" +
                   "暂时没有完整洞察，请鼓励对方多记几天，不要编造分析。";
        var sb = new System.Text.StringBuilder();
        sb.AppendLine($"本周结论：{c.Verdict}");
        sb.AppendLine($"周均健康分 {c.WeekHealth}；本周记录 {c.RecordDays} 天，达标 {c.MetDays} 天，连续打卡 {c.Streak} 天；" +
                      $"食材种数 {c.FoodKinds}（较上周 {(c.DiversityDelta >= 0 ? "+" : "")}{c.DiversityDelta}）。");
        sb.AppendLine("成分趋势：" + string.Join("；", c.Trends.Select(t => $"{t.Label} {t.State}（{t.Delta}）")) + "。");
        sb.AppendLine("五系统近28天覆盖：" + string.Join("，", c.Systems.Select(s => $"{s.NameCn} {s.Pct}%{(s.Weak ? "(偏弱)" : "")}")) + "。");
        sb.AppendLine("已给的加法建议：" + string.Join("；", c.Tips.Select(t => t.Title)) + "。");
        return sb.ToString();
    }
}
