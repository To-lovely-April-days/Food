namespace EatToBeat.Api.Models;

public class RiskOption
{
    public string Label { get; set; } = "";
    public int Score { get; set; }
    public string? Value { get; set; }
}

public class RiskQuestion
{
    public int Id { get; set; }
    public string Title { get; set; } = "";
    public string? Sub { get; set; }
    public bool Scored { get; set; } = true;
    public List<RiskOption> Options { get; set; } = new();
}

public class RiskZone
{
    public string Key { get; set; } = "";
    public string Label { get; set; } = "";
    public string Color { get; set; } = "";
    public int Min { get; set; }
    public int Max { get; set; }
    public string Summary { get; set; } = "";
    public List<string> Actions { get; set; } = new();
}

/// <summary>风险评估题库（GET /api/risk/questions 返回）。</summary>
public class RiskAssessment
{
    public int MaxScore { get; set; } = 29;
    public List<RiskZone> Zones { get; set; } = new();
    public List<RiskQuestion> Questions { get; set; } = new();
}

// ---- 提交评分 ----
public record RiskAnswer(int QuestionId, int OptionIndex);

public class RiskResult
{
    public int TotalScore { get; set; }
    public int MaxScore { get; set; }
    public string ZoneKey { get; set; } = "";
    public string ZoneLabel { get; set; } = "";
    public string ZoneColor { get; set; } = "";
    public string Summary { get; set; } = "";
    public List<string> Actions { get; set; } = new();
    public double Position { get; set; }   // 0..1，结果条上标记位置
    public string? Sex { get; set; }       // 第2题（不计分，用于个性化）
}
