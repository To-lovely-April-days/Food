using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Services;

/// <summary>
/// 证据导向营养评分。发帖时调用一次：优先用 GLM 逐成分分析（点名食材+成分）；
/// AI 不可用/失败时退回内置成分库。结果（每项依据 + 加权公式）随帖存库，
/// 之后看详情只读库、不再调用 AI。健康指数恒用固定加权公式计算。
/// </summary>
public class NutritionService
{
    private readonly FoodStore _store;
    private readonly RecognitionService _rec;
    public NutritionService(FoodStore store, RecognitionService rec) { _store = store; _rec = rec; }

    public async Task<EvidenceResult> ScoreAsync(List<string> ingredientIds, string dishName,
        List<DefenseSystem> systemsHint, List<string>? extraNames = null)
    {
        var foods = ingredientIds.Select(id => _store.Get(id)).OfType<Food>().ToList();
        // 库外（手输）食材名：库里没有，仅参与命名与 AI 分析
        var extras = (extraNames ?? new()).Select(n => (n ?? "").Trim())
            .Where(n => n.Length > 0).Distinct().ToList();
        if (foods.Count == 0 && extras.Count == 0)
        {
            var f = _store.FindByName(dishName);
            if (f != null) foods.Add(f);
        }
        var systems = foods.SelectMany(f => f.Systems.Select(s => s.System)).Distinct().ToList();
        if (systems.Count == 0) systems = systemsHint.Distinct().ToList();
        // 参与分析/展示的食材名 = 库内名 + 库外名
        var foodNames = foods.Select(f => f.NameCn).Concat(extras).Distinct().ToList();

        // 优先 AI 逐成分分析（一次），失败退回内置成分库
        var ai = await _rec.AnalyzeDishAsync(dishName, foodNames);
        if (ai != null)
        {
            var ings = ai.Ingredients.Count > 0
                ? ai.Ingredients.Concat(extras).Distinct().ToList()
                : (foodNames.Count > 0 ? foodNames : new List<string> { dishName });
            return Build(ai.AntiInflam.Score, Fix(ai.AntiInflam.Why, "抗炎"),
                         ai.AntiOxidant.Score, Fix(ai.AntiOxidant.Why, "抗氧化"),
                         ai.FiberLevel, Fix(ai.FiberWhy, "膳食纤维"),
                         ai.GlyLevel, Fix(ai.GlyWhy, "升糖负荷"), systems, ings);
        }

        var lib = LibAnalyze(foods, dishName, extras);
        var ingredients = lib.ingredients.Count > 0 ? lib.ingredients.Concat(extras).Distinct().ToList() : foodNames;
        if (ingredients.Count == 0) ingredients = new List<string> { dishName };
        return Build(lib.inVal, lib.inWhy, lib.oxVal, lib.oxWhy, lib.fiber, lib.fiberWhy, lib.gly, lib.glyWhy, systems, ingredients);
    }

    private static string Fix(string why, string label) =>
        string.IsNullOrWhiteSpace(why) ? $"按所选食材整体特征评估{label}水平。" : why.Trim();

    /// <summary>
    /// 为「缺少逐项依据」的老帖补齐每项证据（点名食材+成分）与加权公式。
    /// 数值沿用帖子已存的分数，只用内置成分库补「依据」文字，不调用 AI（不额外花钱）。
    /// </summary>
    public (List<MetricEvidence> Metrics, string Formula, int Beat) RebuildEvidence(
        int antiInflam, int antiOxidant, string fiber, string glycemic, int health,
        List<string> ingredientNames, string dishName, List<DefenseSystem> systems)
    {
        var foods = ingredientNames.Select(n => _store.FindByName(n)).OfType<Food>().ToList();
        var lib = LibAnalyze(foods, dishName); // 仅取各项依据文案（含点名食材+成分）
        int fiberPct = fiber == "高" ? 80 : fiber == "中" ? 55 : 30;
        int glyPct = glycemic == "低" ? 24 : glycemic == "中" ? 55 : 85;
        var metrics = new List<MetricEvidence>
        {
            new("抗炎", antiInflam, "", antiInflam, lib.inWhy, false),
            new("抗氧化", antiOxidant, "", antiOxidant, lib.oxWhy, false),
            new("膳食纤维", 0, fiber, fiberPct, lib.fiberWhy, false),
            new("升糖负荷", 0, glycemic, glyPct, lib.glyWhy, glycemic == "低"),
        };
        var sysCn = systems.Select(SysCn).ToList();
        var formula = $"健康指数 {health} = 营养密度 60% ＋ 五大防御系统覆盖 25% ＋ 升糖负荷 15%，加权综合。" +
                      (sysCn.Count > 0 ? $"本餐覆盖 {string.Join(" · ", sysCn)} 共 {sysCn.Count} 个系统。" : "");
        var beat = Math.Clamp((int)((health - 40) * 1.45), 50, 99);
        return (metrics, formula, beat);
    }

    // 统一组装：算 pct / 健康指数 / 评级 / 公式
    private static EvidenceResult Build(
        int inVal, string inWhy, int oxVal, string oxWhy,
        string fiber, string fiberWhy, string gly, string glyWhy,
        List<DefenseSystem> systems, List<string> ingredients)
    {
        inVal = Math.Clamp(inVal, 0, 100);
        oxVal = Math.Clamp(oxVal, 0, 100);
        int fiberPct = fiber == "高" ? 80 : fiber == "中" ? 55 : 30;
        int glyPct = gly == "低" ? 24 : gly == "中" ? 55 : 85;
        int fiberScore = fiber == "高" ? 85 : fiber == "中" ? 65 : 45;
        int glyScore = gly == "低" ? 100 : gly == "中" ? 65 : 35;

        double nutrition = (inVal + oxVal + fiberScore) / 3.0;
        double sysScore = Math.Min(systems.Count, 5) / 5.0 * 100;
        int health = Math.Clamp((int)Math.Round(0.6 * nutrition + 0.25 * sysScore + 0.15 * glyScore), 0, 100);
        string grade = health >= 90 ? "优" : health >= 78 ? "良" : health >= 60 ? "中" : "差";
        int beat = Math.Clamp((int)((health - 40) * 1.45), 50, 99);

        var metrics = new List<MetricEvidence>
        {
            new("抗炎", inVal, "", inVal, inWhy, false),
            new("抗氧化", oxVal, "", oxVal, oxWhy, false),
            new("膳食纤维", 0, fiber, fiberPct, fiberWhy, false),
            new("升糖负荷", 0, gly, glyPct, glyWhy, gly == "低"),
        };
        var sysCn = systems.Select(SysCn).ToList();
        var formula = $"健康指数 {health} = 营养密度 60% ＋ 五大防御系统覆盖 25% ＋ 升糖负荷 15%，加权综合。" +
                      (sysCn.Count > 0 ? $"本餐覆盖 {string.Join(" · ", sysCn)} 共 {sysCn.Count} 个系统。" : "");
        return new EvidenceResult(health, inVal, oxVal, fiber, gly, grade, beat, inWhy, metrics, formula, systems, ingredients);
    }

    // ---------- 内置成分库（AI 兜底） ----------
    private sealed record Ing(string Name, string[] Keys, string? Inflam, string? Oxid, string? Fiber, string Gi);
    private static readonly Ing[] Lib =
    {
        new("蓝莓", new[]{"蓝莓"}, "花青素", "花青素与维生素C", "果胶", "low"),
        new("草莓", new[]{"草莓"}, "花青素", "维生素C与花青素", "膳食纤维", "low"),
        new("莓果", new[]{"树莓","覆盆子","黑莓","蔓越莓","桑葚","莓"}, "花青素", "多酚与维生素C", "膳食纤维", "low"),
        new("燕麦", new[]{"燕麦","麦片"}, "燕麦生物碱(avenanthramides)", null, "β-葡聚糖", "low"),
        new("三文鱼", new[]{"三文鱼","鲑鱼"}, "ω-3(EPA/DHA)", "虾青素", null, "low"),
        new("深海鱼", new[]{"金枪鱼","鲭鱼","沙丁鱼","鳕鱼","鱼"}, "ω-3(EPA/DHA)", null, null, "low"),
        new("牛油果", new[]{"牛油果","鳄梨"}, "单不饱和脂肪酸", "维生素E", "膳食纤维", "low"),
        new("西兰花", new[]{"西兰花","西蓝花","花椰菜","菜花","羽衣甘蓝","甘蓝"}, "萝卜硫素", "萝卜硫素与维生素C", "膳食纤维", "low"),
        new("番茄", new[]{"番茄","西红柿","圣女果"}, "番茄红素", "番茄红素", null, "low"),
        new("菠菜", new[]{"菠菜","油麦菜","生菜","空心菜","绿叶菜"}, "多酚", "叶黄素与维生素C", "膳食纤维", "low"),
        new("胡萝卜", new[]{"胡萝卜"}, null, "β-胡萝卜素", "膳食纤维", "mid"),
        new("玉米", new[]{"玉米"}, null, "叶黄素与玉米黄质", "膳食纤维", "mid"),
        new("鸡蛋", new[]{"鸡蛋","蛋"}, null, "叶黄素", null, "low"),
        new("鸡胸", new[]{"鸡胸","鸡肉","鸡"}, null, null, null, "low"),
        new("瘦肉", new[]{"牛肉","猪里脊","瘦肉","虾","贝","豆腐"}, null, null, null, "low"),
        new("绿茶", new[]{"绿茶","抹茶","茶"}, "儿茶素(EGCG)", "茶多酚", null, "low"),
        new("大蒜", new[]{"大蒜","蒜"}, "大蒜素", null, null, "low"),
        new("洋葱", new[]{"洋葱"}, "槲皮素", "槲皮素", "膳食纤维", "low"),
        new("姜黄", new[]{"姜黄","咖喱"}, "姜黄素", "姜黄素", null, "low"),
        new("坚果", new[]{"核桃","杏仁","腰果","开心果","坚果"}, "ω-3与多酚", "维生素E", "膳食纤维", "low"),
        new("豆类", new[]{"黄豆","大豆","纳豆","毛豆","鹰嘴豆","黑豆","红豆","扁豆","豆"}, "异黄酮", null, "膳食纤维", "low"),
        new("菌菇", new[]{"香菇","蘑菇","金针菇","木耳","菌","菇"}, "β-葡聚糖", null, "膳食纤维", "low"),
        new("红薯", new[]{"红薯","地瓜","紫薯","山药","薯"}, null, "花青素与β-胡萝卜素", "膳食纤维", "mid"),
        new("糙米", new[]{"糙米","全麦","荞麦","藜麦","全谷"}, null, null, "膳食纤维", "mid"),
        new("苹果", new[]{"苹果"}, "槲皮素", "多酚", "果胶", "mid"),
        new("葡萄", new[]{"葡萄","提子"}, "白藜芦醇", "白藜芦醇", null, "mid"),
        new("柑橘", new[]{"橙","橘","柚","柠檬"}, "类黄酮", "维生素C", "膳食纤维", "low"),
        new("橄榄油", new[]{"橄榄油","初榨"}, "橄榄多酚(羟基酪醇)", null, null, "low"),
        new("精制主食", new[]{"白米","米饭","白面","面条","面包","馒头","年糕","糯米","粉条"}, null, null, null, "high"),
    };

    /// <summary>某餐/某天成分代理：把一组食材名喂给内置成分库，得到命中数（确定性，供洞察内核用）。</summary>
    public sealed record NameComp(int Inflam, int Oxid, int Fiber, int Omega3, bool HighGi, bool LowGi, int Matched);
    public NameComp AnalyzeNames(IEnumerable<string> names)
    {
        var list = names.Where(n => !string.IsNullOrWhiteSpace(n)).ToList();
        if (list.Count == 0) return new NameComp(0, 0, 0, 0, false, false, 0);
        var matched = Lib.Where(ing => ing.Keys.Any(k => list.Any(n => n.Contains(k)))).ToList();
        return new NameComp(
            matched.Count(m => m.Inflam != null),
            matched.Count(m => m.Oxid != null),
            matched.Count(m => m.Fiber != null),
            matched.Count(m => m.Inflam != null && m.Inflam.Contains("ω-3")),
            matched.Any(m => m.Gi == "high"),
            matched.Any(m => m.Gi == "low"),
            matched.Count);
    }

    private (int inVal, string inWhy, int oxVal, string oxWhy, string fiber, string fiberWhy, string gly, string glyWhy, List<string> ingredients)
        LibAnalyze(List<Food> foods, string dishName, List<string>? extraNames = null)
    {
        var names = foods.Select(f => f.NameCn).ToList();
        if (extraNames != null) names.AddRange(extraNames); // 库外食材名也参与成分库关键词匹配
        names.Add(dishName);
        var matched = new List<Ing>();
        foreach (var ing in Lib)
            if (ing.Keys.Any(k => names.Any(n => n.Contains(k))) && !matched.Contains(ing))
                matched.Add(ing);

        var (inVal, inWhy) = Metric(matched.Where(m => m.Inflam != null).Select(m => $"{m.Name}的{m.Inflam}").ToList(), "抗炎");
        var (oxVal, oxWhy) = Metric(matched.Where(m => m.Oxid != null).Select(m => $"{m.Name}的{m.Oxid}").ToList(), "抗氧化");

        var fiberHits = matched.Where(m => m.Fiber != null).Select(m => $"{m.Name}的{m.Fiber}").ToList();
        var fiber = fiberHits.Count >= 2 ? "高" : fiberHits.Count == 1 ? "中" : "低";
        var fiberWhy = fiberHits.Count == 0
            ? "所选食材膳食纤维含量一般，可搭配全谷或蔬菜提升。"
            : $"来自{string.Join("、", fiberHits.Take(3))}，利于饱腹与肠道菌群。";

        bool high = matched.Any(m => m.Gi == "high");
        bool low = matched.Any(m => m.Gi == "low");
        string gly = high && fiber != "高" ? (fiber == "低" ? "高" : "中") : (low && !high ? "低" : "中");
        var glyWhy = gly switch
        {
            "低" => "以低升糖食材与膳食纤维为主，延缓糖分吸收，餐后血糖更平稳。",
            "高" => "含较多精制碳水/糖，升糖较快，建议搭配蛋白与蔬菜或换全谷。",
            _ => "升糖中等，纤维与蛋白可进一步压低餐后血糖波动。",
        };
        return (inVal, inWhy, oxVal, oxWhy, fiber, fiberWhy, gly, glyWhy, matched.Select(m => m.Name).ToList());
    }

    private static (int, string) Metric(List<string> hits, string label)
    {
        if (hits.Count == 0)
            return (60, $"未识别到典型{label}活性成分，按所选食材整体特征给中等基线分。");
        return (Math.Clamp(60 + hits.Count * 11, 0, 96),
            $"主要来自{string.Join("、", hits.Take(3))}——均为被研究证实的{label}活性成分。");
    }

    private static string SysCn(DefenseSystem s) => s switch
    {
        DefenseSystem.angiogenesis => "血管生成",
        DefenseSystem.regeneration => "细胞再生",
        DefenseSystem.microbiome => "肠道菌群",
        DefenseSystem.dna => "DNA 保护",
        DefenseSystem.immunity => "免疫",
        _ => s.ToString(),
    };
}
