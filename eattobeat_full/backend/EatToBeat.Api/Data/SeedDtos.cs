using System.Text.Json.Serialization;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Data;

// 这些 DTO 精确对应 data/foods.full.json 与 foods.sample.json 的 snake_case 结构。

public class SeedRoot
{
    [JsonPropertyName("general_cautions")] public List<string> GeneralCautions { get; set; } = new();
    [JsonPropertyName("foods")] public List<SeedFood> Foods { get; set; } = new();
}

public class SeedFood
{
    [JsonPropertyName("id")] public string? Id { get; set; }
    [JsonPropertyName("name_cn")] public string NameCn { get; set; } = "";
    [JsonPropertyName("name_en")] public string? NameEn { get; set; }
    [JsonPropertyName("aliases")] public List<string> Aliases { get; set; } = new();
    [JsonPropertyName("category")] public string? Category { get; set; }
    [JsonPropertyName("systems")] public List<SeedSystem> Systems { get; set; } = new();
    [JsonPropertyName("bioactives")] public List<string> Bioactives { get; set; } = new();
    [JsonPropertyName("why")] public string Why { get; set; } = "";
    [JsonPropertyName("evidence")] public List<SeedEvidence> Evidence { get; set; } = new();
    [JsonPropertyName("dosage")] public string? Dosage { get; set; }
    [JsonPropertyName("dosages")] public List<SeedDosage> Dosages { get; set; } = new();
    [JsonPropertyName("cautions")] public List<string> Cautions { get; set; } = new();
    [JsonPropertyName("_coverage")] public string? Coverage { get; set; }
}

public class SeedSystem
{
    [JsonPropertyName("system")] public string System { get; set; } = "";
    [JsonPropertyName("effect")] public string? Effect { get; set; }
    [JsonPropertyName("strength")] public string? Strength { get; set; }
}

public class SeedEvidence
{
    [JsonPropertyName("study")] public string? Study { get; set; }
    [JsonPropertyName("institution")] public string? Institution { get; set; }
    [JsonPropertyName("sample")] public string? Sample { get; set; }
    [JsonPropertyName("finding")] public string Finding { get; set; } = "";
    [JsonPropertyName("ref_note")] public int? RefNote { get; set; }
}

public class SeedDosage
{
    [JsonPropertyName("dose")] public string Dose { get; set; } = "";
    [JsonPropertyName("disease")] public string? Disease { get; set; }
    [JsonPropertyName("estimated")] public bool Estimated { get; set; }
}
