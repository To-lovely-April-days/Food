using System.Text.Json;
using System.Text.Json.Serialization;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Data;

/// <summary>食谱目录（只读，内存）：启动时从 wwwroot/data/recipes.json 加载，源自原书第16章。</summary>
public class RecipeStore
{
    private readonly Dictionary<string, Recipe> _recipes = new();
    private readonly FoodStore _foods;
    public RecipeStore(FoodStore foods) { _foods = foods; }

    public void Load(string dataDir)
    {
        var path = Path.Combine(dataDir, "recipes.json");
        if (!File.Exists(path)) return;
        var opts = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
        var root = JsonSerializer.Deserialize<RecipeRoot>(File.ReadAllText(path), opts);
        foreach (var r in root?.Recipes ?? new())
            _recipes[r.Id] = r;
    }

    public IReadOnlyCollection<Recipe> All => _recipes.Values;

    public Recipe? Get(string id) => _recipes.TryGetValue(id, out var r) ? r : null;

    /// <summary>该食谱强化的防御系统（直接取声明值）。</summary>
    public List<DefenseSystem> SystemsOf(string id)
    {
        var r = Get(id);
        if (r == null) return new();
        var list = new List<DefenseSystem>();
        foreach (var s in r.Systems)
            if (Enum.TryParse<DefenseSystem>(s, true, out var sys)) list.Add(sys);
        return list.Distinct().ToList();
    }

    /// <summary>把食谱食材匹配到食物库（用于记录时计入覆盖）。返回去重后的食物 id。</summary>
    public List<string> MatchFoodIds(string id)
    {
        var r = Get(id);
        if (r == null) return new();
        var ids = new List<string>();
        foreach (var ing in r.Ingredients)
        {
            var f = _foods.FindByName(ing.Name);
            if (f != null && !ids.Contains(f.Id)) ids.Add(f.Id);
        }
        return ids;
    }

    public IEnumerable<Recipe> Query(string? system)
    {
        IEnumerable<Recipe> r = _recipes.Values;
        if (!string.IsNullOrWhiteSpace(system) && Enum.TryParse<DefenseSystem>(system, true, out var sys))
            r = r.Where(x => x.Systems.Any(s => string.Equals(s, sys.ToString(), StringComparison.OrdinalIgnoreCase)));
        return r;
    }
}

public class RecipeRoot
{
    [JsonPropertyName("recipes")] public List<Recipe> Recipes { get; set; } = new();
}

public class Recipe
{
    public string Id { get; set; } = "";
    public string Name { get; set; } = "";
    public string Servings { get; set; } = "";
    public string Time { get; set; } = "";
    public string Cook { get; set; } = "";
    public string MainIngredient { get; set; } = "";
    public List<string> Systems { get; set; } = new();
    public string Intro { get; set; } = "";
    public List<RecipeIngredient> Ingredients { get; set; } = new();
    public List<string> Steps { get; set; } = new();
    public string Why { get; set; } = "";
}

public class RecipeIngredient
{
    public string Name { get; set; } = "";
    public string Amount { get; set; } = "";
}
