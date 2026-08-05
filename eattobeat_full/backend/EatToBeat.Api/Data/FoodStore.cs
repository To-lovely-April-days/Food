using System.Text;
using System.Text.Json;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Data;

/// <summary>
/// 食物目录（只读，内存）：启动时从 wwwroot/data 加载 202 种食物种子。
/// 用户数据（账号/记录/画像/风险历史）已迁至 MySQL（AppDbContext）。
/// </summary>
public class FoodStore
{
    private readonly Dictionary<string, Food> _foods = new();   // id -> food
    private List<string> _generalCautions = new();

    public IReadOnlyCollection<Food> Foods => _foods.Values;
    public IReadOnlyList<string> GeneralCautions => _generalCautions;

    public static readonly SystemMeta[] Systems =
    {
        new("angiogenesis", "血管生成", "饿死病灶供血，促进组织愈合"),
        new("regeneration", "细胞再生", "激活干细胞，修复受损组织"),
        new("microbiome",   "肠道菌群", "滋养有益菌，平衡肠道生态"),
        new("dna",          "DNA 保护", "保护并修复 DNA 损伤"),
        new("immunity",     "免疫系统", "增强免疫监视与防御"),
    };

    public void Load(string dataDir)
    {
        var opts = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };

        var fullPath = Path.Combine(dataDir, "foods.full.json");
        var root = JsonSerializer.Deserialize<SeedRoot>(File.ReadAllText(fullPath), opts)!;
        _generalCautions = root.GeneralCautions;

        int idx = 0;
        foreach (var s in root.Foods)
        {
            idx++;
            var food = Map(s, idx);
            _foods[food.Id] = food;
        }

        // 用 sample（含结构化证据/英文名/分类）富集已匹配的食物
        var samplePath = Path.Combine(dataDir, "foods.sample.json");
        if (File.Exists(samplePath))
        {
            var sample = JsonSerializer.Deserialize<SeedRoot>(File.ReadAllText(samplePath), opts);
            foreach (var s in sample?.Foods ?? new())
            {
                var match = _foods.Values.FirstOrDefault(f => f.NameCn == s.NameCn);
                if (match is null) continue;
                if (!string.IsNullOrEmpty(s.NameEn)) match.NameEn = s.NameEn;
                if (!string.IsNullOrEmpty(s.Category)) match.Category = s.Category;
                if (s.Bioactives.Count > 0) match.Bioactives = s.Bioactives;
                if (s.Evidence.Any(e => !string.IsNullOrEmpty(e.Study)))
                    match.Evidence = s.Evidence.Select(MapEvidence).ToList();
            }
        }
    }

    private static Food Map(SeedFood s, int idx) => new()
    {
        Id = Slug(s.NameEn) ?? $"food-{idx:D3}",
        NameCn = s.NameCn,
        NameEn = s.NameEn,
        Aliases = s.Aliases,
        Category = s.Category,
        Systems = s.Systems.Select(MapSystem).Where(t => t is not null).Select(t => t!).ToList(),
        Bioactives = s.Bioactives,
        Why = s.Why,
        Evidence = s.Evidence.Select(MapEvidence).ToList(),
        Dosages = s.Dosages.Select(d => new Dosage(d.Dose, d.Disease, d.Estimated)).ToList(),
        Cautions = s.Cautions,
        Coverage = s.Coverage
    };

    private static SystemTag? MapSystem(SeedSystem s)
    {
        if (!Enum.TryParse<DefenseSystem>(s.System, out var sys)) return null;
        AngioEffect? eff = s.Effect switch { "anti" => AngioEffect.anti, "pro" => AngioEffect.pro, _ => null };
        return new SystemTag(sys, eff, s.Strength);
    }

    private static Evidence MapEvidence(SeedEvidence e) =>
        new(e.Study ?? "研究", e.Institution, e.Sample, e.Finding, e.RefNote);

    private static string? Slug(string? en)
    {
        if (string.IsNullOrWhiteSpace(en)) return null;
        var sb = new StringBuilder();
        foreach (var ch in en.Trim().ToLowerInvariant())
            sb.Append(char.IsLetterOrDigit(ch) ? ch : '_');
        return sb.ToString().Trim('_');
    }

    public Food? Get(string id) => _foods.GetValueOrDefault(id);

    public List<DefenseSystem> SystemsOf(string foodId) =>
        Get(foodId)?.Systems.Select(t => t.System).Distinct().ToList() ?? new();

    /// <summary>把识别返回的名称匹配到食物库（精确 → 包含 → 别名）。</summary>
    public Food? FindByName(string name)
    {
        if (string.IsNullOrWhiteSpace(name)) return null;
        var k = name.Trim();
        return _foods.Values.FirstOrDefault(f => f.NameCn == k)
            ?? _foods.Values.FirstOrDefault(f => f.NameCn.Contains(k) || k.Contains(f.NameCn))
            ?? _foods.Values.FirstOrDefault(f => f.Aliases.Any(a => a == k || k.Contains(a)));
    }

    public IEnumerable<Food> Query(string? system, string? q, string? category)
    {
        IEnumerable<Food> r = _foods.Values;
        if (!string.IsNullOrWhiteSpace(system) && Enum.TryParse<DefenseSystem>(system, out var sys))
            r = r.Where(f => f.Systems.Any(t => t.System == sys));
        if (!string.IsNullOrWhiteSpace(category))
            r = r.Where(f => f.Category == category);
        if (!string.IsNullOrWhiteSpace(q))
        {
            var k = q.Trim();
            r = r.Where(f => f.NameCn.Contains(k)
                || (f.NameEn?.Contains(k, StringComparison.OrdinalIgnoreCase) ?? false)
                || f.Aliases.Any(a => a.Contains(k)));
        }
        return r.OrderBy(f => f.NameCn, StringComparer.Ordinal);
    }
}
