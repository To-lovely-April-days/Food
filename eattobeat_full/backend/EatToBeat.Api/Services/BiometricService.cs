using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;

namespace EatToBeat.Api.Services;

/// <summary>
/// 身体状态 · 恢复力(Recovery)计算（P1）。
///
/// 生物学依据（面向红米 Watch 5 SE 能可靠给出的信号：静息心率 / 睡眠 / 血氧 / 步数）：
///   · 恢复力核心 = 「相对个人基线的偏差」，不是人群绝对值（Oura/WHOOP 同理）。
///   · 静息心率(RHR)高于个人基线 → 交感负荷↑/睡不好/将病早期信号 → 恢复力↓（证据强）。
///   · 睡眠时长相对个人需求 + 深睡/REM 占比 → 体力与情绪修复。
///   · 血氧偏低 → 轻度扣分。
/// 冷启动(基线不足)用人群缺省值并降低置信度；基线随数据增长自我校准。
/// </summary>
public class BiometricService
{
    private readonly AppDbContext _db;
    public BiometricService(AppDbContext db) { _db = db; }

    /// <summary>上传/更新最近若干天的日聚合（部分字段可空，逐字段覆盖），随后重算恢复力。</summary>
    public async Task SyncAsync(string uid, List<BiometricDayInput> days)
    {
        if (days == null || days.Count == 0) return;
        foreach (var d in days)
        {
            if (!DateOnly.TryParse(d.Date, out var date)) continue;
            var row = await _db.Biometrics.FirstOrDefaultAsync(x => x.UserId == uid && x.Date == date);
            if (row is null) { row = new BiometricEntity { UserId = uid, Date = date }; _db.Biometrics.Add(row); }
            if (d.SleepMin.HasValue)  row.SleepMin  = d.SleepMin;
            if (d.DeepMin.HasValue)   row.DeepMin   = d.DeepMin;
            if (d.RemMin.HasValue)    row.RemMin    = d.RemMin;
            if (d.RestingHr.HasValue) row.RestingHr = d.RestingHr;
            if (d.Spo2.HasValue)      row.Spo2      = d.Spo2;
            if (d.Steps.HasValue)     row.Steps     = d.Steps;
            row.UpdatedAt = DateTime.UtcNow;
        }
        await _db.SaveChangesAsync();
        await RecomputeAsync(uid);
    }

    private async Task RecomputeAsync(string uid)
    {
        var rows = await _db.Biometrics.Where(x => x.UserId == uid).OrderBy(x => x.Date).ToListAsync();
        foreach (var r in rows)
        {
            var hist = rows.Where(x => x.Date < r.Date).ToList();   // 只用当天之前的历史做基线
            r.Recovery = ComputeRecovery(r, hist);
        }
        await _db.SaveChangesAsync();
    }

    public async Task<BodyStatusDto> StatusAsync(string uid, DateOnly date)
    {
        var rows = await _db.Biometrics.Where(x => x.UserId == uid).OrderBy(x => x.Date).ToListAsync();
        var today = rows.FirstOrDefault(x => x.Date == date);
        if (today is null || today.Recovery is null)
            return new BodyStatusDto(false, date.ToString("yyyy-MM-dd"), 0, "", 0, null, null, null, null, null, null, "low", 0);

        var yest = rows.FirstOrDefault(x => x.Date == date.AddDays(-1));
        int delta = yest?.Recovery is int py ? today.Recovery.Value - py : 0;
        int rec = today.Recovery.Value;
        string word = rec >= 80 ? "充沛" : rec >= 65 ? "状态不错" : rec >= 50 ? "一般" : "偏低";

        var rhrHist = rows.Where(x => x.Date < date && x.Date >= date.AddDays(-28) && x.RestingHr.HasValue)
                          .Select(x => (double)x.RestingHr!.Value).ToList();
        int? rhrDelta = today.RestingHr.HasValue && rhrHist.Count >= 3
            ? today.RestingHr.Value - (int)Math.Round(Median(rhrHist)) : null;
        int baselineDays = rhrHist.Count;
        string conf = baselineDays >= 21 ? "high" : baselineDays >= 10 ? "mid" : "low";

        return new BodyStatusDto(true, date.ToString("yyyy-MM-dd"), rec, word, delta,
            today.SleepMin, today.DeepMin, today.RestingHr, rhrDelta, today.Spo2, today.Steps, conf, baselineDays);
    }

    /// <summary>核心：由当天指标 + 个人历史基线算 0-100 恢复力。信号不足返回 null。</summary>
    private static int? ComputeRecovery(BiometricEntity today, List<BiometricEntity> hist)
    {
        if (today.RestingHr is null && today.SleepMin is null) return null;   // 无有效信号
        var last28 = hist.Where(x => x.Date >= today.Date.AddDays(-28)).ToList();

        // —— 静息心率分量：低于基线越多越好 —— //
        double rhrPts = 50;
        if (today.RestingHr.HasValue)
        {
            var h = last28.Where(x => x.RestingHr.HasValue).Select(x => (double)x.RestingHr!.Value).ToList();
            double baseRhr = h.Count >= 3 ? Median(h) : 62.0;             // 冷启动缺省 62 bpm
            rhrPts = Clamp(50 + 4.0 * (baseRhr - today.RestingHr.Value), 0, 100); // 每低 1bpm ≈ +4 分
        }

        // —— 睡眠分量：相对个人睡眠需求 + 深睡/REM 占比 —— //
        double sleepPts = 60;
        if (today.SleepMin.HasValue)
        {
            var h = last28.Where(x => x.SleepMin.HasValue).Select(x => (double)x.SleepMin!.Value).ToList();
            double norm = h.Count >= 3 ? Clamp(Median(h), 360, 540) : 450;  // 个人睡眠常态，夹在 6-9h
            double ratio = Clamp(today.SleepMin.Value / norm, 0, 1.1);
            sleepPts = Clamp(100 * ratio, 0, 100);
            if (today.DeepMin.HasValue && today.RemMin.HasValue && today.SleepMin.Value > 0)
            {
                double frac = (today.DeepMin.Value + today.RemMin.Value) / (double)today.SleepMin.Value;
                sleepPts = Clamp(sleepPts + Clamp((frac - 0.40) * 60, -12, 12), 0, 100); // 深+REM 常态≈40%
            }
        }

        // —— 血氧分量 —— //
        double spo2Pts = 70;
        if (today.Spo2.HasValue)
        {
            int s = today.Spo2.Value;
            spo2Pts = s >= 97 ? 100 : s >= 95 ? 82 : s >= 93 ? 58 : 32;
        }

        double rec = 0.45 * rhrPts + 0.40 * sleepPts + 0.15 * spo2Pts;
        return (int)Math.Round(Clamp(rec, 0, 100));
    }

    private static double Clamp(double v, double lo, double hi) => v < lo ? lo : v > hi ? hi : v;
    private static double Median(List<double> xs)
    {
        var s = xs.OrderBy(x => x).ToList();
        int n = s.Count;
        return n == 0 ? 0 : n % 2 == 1 ? s[n / 2] : (s[n / 2 - 1] + s[n / 2]) / 2.0;
    }
}
