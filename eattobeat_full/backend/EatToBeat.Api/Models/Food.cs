using System.Text.Json.Serialization;

namespace EatToBeat.Api.Models;

/// <summary>5 大健康防御系统。</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum DefenseSystem
{
    angiogenesis,
    regeneration,
    microbiome,
    dna,
    immunity
}

/// <summary>血管生成的方向：抗 / 促。其余系统为 null。</summary>
[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AngioEffect { anti, pro }

public record SystemTag(
    DefenseSystem System,
    AngioEffect? Effect,
    string? Strength);

public record Evidence(
    string Study,
    string? Institution,
    string? Sample,
    string Finding,
    int? RefNote);

public record Dosage(
    string Dose,
    string? Disease,
    bool Estimated);

/// <summary>食物完整领域模型（对应 data/foods.full.json 的一条）。</summary>
public class Food
{
    public string Id { get; set; } = "";
    public string NameCn { get; set; } = "";
    public string? NameEn { get; set; }
    public List<string> Aliases { get; set; } = new();
    public string? Category { get; set; }
    public List<SystemTag> Systems { get; set; } = new();
    public List<string> Bioactives { get; set; } = new();
    public string Why { get; set; } = "";
    public List<Evidence> Evidence { get; set; } = new();
    public List<Dosage> Dosages { get; set; } = new();
    public List<string> Cautions { get; set; } = new();
    public string? Coverage { get; set; }
}
