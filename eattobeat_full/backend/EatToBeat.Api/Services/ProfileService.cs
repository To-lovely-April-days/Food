using System.Text.Json;
using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;

namespace EatToBeat.Api.Services;

/// <summary>把问卷答案映射为五大系统权重 + 推荐食物（千人千面的核心）。画像入库。</summary>
public class ProfileService
{
    private readonly FoodStore _store;
    private readonly AppDbContext _db;
    public ProfileService(FoodStore store, AppDbContext db) { _store = store; _db = db; }

    // 用户能懂的"目标" → 系统权重贡献
    private static readonly Dictionary<string, (DefenseSystem sys, double w)[]> GoalMap = new()
    {
        ["cardio"]    = new[] { (DefenseSystem.angiogenesis, 1.0), (DefenseSystem.dna, 0.3) },
        ["glucose"]   = new[] { (DefenseSystem.microbiome, 0.8), (DefenseSystem.angiogenesis, 0.4) },
        ["gut"]       = new[] { (DefenseSystem.microbiome, 1.0) },
        ["immunity"]  = new[] { (DefenseSystem.immunity, 1.0) },
        ["antiaging"] = new[] { (DefenseSystem.regeneration, 0.9), (DefenseSystem.dna, 0.7) },
        ["energy"]    = new[] { (DefenseSystem.microbiome, 0.5), (DefenseSystem.immunity, 0.5) },
    };

    public ProfileResponse Build(string userId, ProfileRequest req)
    {
        var score = Enum.GetValues<DefenseSystem>().ToDictionary(s => s, _ => 0.2); // 基线

        foreach (var g in req.Goals)
            if (GoalMap.TryGetValue(g, out var arr))
                foreach (var (sys, w) in arr) score[sys] += w;

        if (req.FamilyHistory.Contains("cancer")) { score[DefenseSystem.dna] += 0.6; score[DefenseSystem.angiogenesis] += 0.4; }
        if (req.FamilyHistory.Contains("cardio")) score[DefenseSystem.angiogenesis] += 0.5;

        // 自评（0-3，越高越需关注）
        score[DefenseSystem.microbiome] += req.Gut * 0.2;
        score[DefenseSystem.immunity]   += req.Immunity * 0.2;
        score[DefenseSystem.regeneration] += req.Energy * 0.1;

        var max = Math.Max(score.Values.Max(), 0.0001);
        var weights = score
            .Select(kv => new SystemWeight(kv.Key, Math.Round(kv.Value / max, 2),
                kv.Value / max >= 0.7 ? "focus" : "balanced"))
            .OrderByDescending(w => w.Weight)
            .ToList();

        var recs = Recommend(weights, req.Exclusions);

        // upsert 画像（每用户一条，List 字段以 JSON 文本入库）
        var row = _db.Profiles.FirstOrDefault(p => p.UserId == userId);
        if (row is null) { row = new ProfileRow { UserId = userId }; _db.Profiles.Add(row); }
        row.SystemWeightsJson = JsonSerializer.Serialize(weights);
        row.ExclusionsJson = JsonSerializer.Serialize(req.Exclusions);
        row.RecommendedFoodIdsJson = JsonSerializer.Serialize(recs);
        row.UpdatedAt = DateTime.UtcNow;
        _db.SaveChanges();

        return new ProfileResponse(userId, weights, req.Exclusions, recs);
    }

    /// <summary>读取已保存的画像；没有则返回 null。</summary>
    public ProfileResponse? Get(string userId)
    {
        var row = _db.Profiles.AsNoTracking().FirstOrDefault(p => p.UserId == userId);
        if (row is null) return null;
        var weights = JsonSerializer.Deserialize<List<SystemWeight>>(row.SystemWeightsJson) ?? new();
        var excl = JsonSerializer.Deserialize<List<string>>(row.ExclusionsJson) ?? new();
        var recs = JsonSerializer.Deserialize<List<string>>(row.RecommendedFoodIdsJson) ?? new();
        return new ProfileResponse(userId, weights, excl, recs);
    }

    /// <summary>按权重最高的系统，挑选证据强、未被忌口排除的食物。</summary>
    public List<string> Recommend(List<SystemWeight> weights, List<string> exclusions, int take = 9)
    {
        var topSystems = weights.Take(3).Select(w => w.System).ToHashSet();
        bool Excluded(Food f) => exclusions.Any(x =>
            f.Id.Equals(x, StringComparison.OrdinalIgnoreCase) || f.NameCn.Contains(x));

        int Strength(SystemTag t) => t.Strength switch { "strong" => 3, "moderate" => 2, "mild" => 1, _ => 1 };

        return _store.Foods
            .Where(f => !Excluded(f) && f.Systems.Any(t => topSystems.Contains(t.System)))
            .OrderByDescending(f => f.Systems.Where(t => topSystems.Contains(t.System)).Sum(Strength))
            .ThenByDescending(f => f.Systems.Count)
            .Take(take)
            .Select(f => f.Id)
            .ToList();
    }
}
