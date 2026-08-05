using System.Text.Json;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Services;

/// <summary>健康风险评估（附录B）：加载题库 + 总分制评分。</summary>
public class RiskService
{
    private RiskAssessment _data = new();
    public RiskAssessment Data => _data;

    public void Load(string dataDir)
    {
        var path = Path.Combine(dataDir, "risk_assessment.json");
        var opts = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
        _data = JsonSerializer.Deserialize<RiskAssessment>(File.ReadAllText(path), opts) ?? new();
    }

    public RiskResult Score(IEnumerable<RiskAnswer> answers)
    {
        int total = 0;
        string? sex = null;
        var byId = _data.Questions.ToDictionary(q => q.Id);

        foreach (var a in answers)
        {
            if (!byId.TryGetValue(a.QuestionId, out var q)) continue;
            if (a.OptionIndex < 0 || a.OptionIndex >= q.Options.Count) continue;
            var opt = q.Options[a.OptionIndex];
            if (q.Scored) total += opt.Score;
            if (q.Id == 2) sex = opt.Value; // 性别
        }

        // 分区按 0 起算（负分项可降低总分，但分区从绿区 0 开始）
        int clamped = Math.Clamp(total, 0, _data.MaxScore);
        var zone = _data.Zones.FirstOrDefault(z => clamped >= z.Min && clamped <= z.Max)
                   ?? _data.Zones.First();

        return new RiskResult
        {
            TotalScore = clamped,
            MaxScore = _data.MaxScore,
            ZoneKey = zone.Key,
            ZoneLabel = zone.Label,
            ZoneColor = zone.Color,
            Summary = zone.Summary,
            Actions = zone.Actions,
            Position = _data.MaxScore == 0 ? 0 : (double)clamped / _data.MaxScore,
            Sex = sex
        };
    }
}
