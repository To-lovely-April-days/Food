using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace EatToBeat.Api.Services;

/// <summary>
/// 阿里云号码认证「一键登录」服务端取号：用客户端 SDK 返回的 token 调
/// Dypnsapi GetMobile 换取真实手机号。密钥来自 appsettings: Aliyun:AccessKeyId / AccessKeySecret。
/// 用原生 RPC 签名调用，无需额外 SDK 包。
/// </summary>
public class OnekeyService
{
    private readonly IHttpClientFactory _http;
    private readonly IConfiguration _cfg;
    private readonly ILogger<OnekeyService> _log;
    private const string Endpoint = "https://dypnsapi.aliyuncs.com/";

    public OnekeyService(IHttpClientFactory http, IConfiguration cfg, ILogger<OnekeyService> log)
    { _http = http; _cfg = cfg; _log = log; }

    public bool Configured =>
        !string.IsNullOrWhiteSpace(_cfg["Aliyun:AccessKeyId"]) && !string.IsNullOrWhiteSpace(_cfg["Aliyun:AccessKeySecret"]);

    /// <summary>短信验证码服务是否已配置（签名/模板必填；方案名 SchemeName 可选）。</summary>
    public bool SmsConfigured => Configured
        && !string.IsNullOrWhiteSpace(_cfg["Aliyun:SignName"])
        && !string.IsNullOrWhiteSpace(_cfg["Aliyun:TemplateCode"]);

    /// <summary>发送短信验证码（阿里云负责生成、下发并记忆验证码）。失败抛出。</summary>
    public async Task SendSmsVerifyCodeAsync(string phone)
    {
        var p = new Dictionary<string, string>
        {
            ["SignName"] = _cfg["Aliyun:SignName"]!,
            ["TemplateCode"] = _cfg["Aliyun:TemplateCode"]!,
            ["TemplateParam"] = _cfg["Aliyun:TemplateParam"] ?? "{\"code\":\"##code##\"}",
            ["PhoneNumber"] = phone,
            ["CountryCode"] = "86",
            ["CodeLength"] = "6",
            ["ValidTime"] = "300",
        };
        var scheme = _cfg["Aliyun:SchemeName"];
        if (!string.IsNullOrWhiteSpace(scheme)) p["SchemeName"] = scheme;
        var json = await CallAsync("SendSmsVerifyCode", p);
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        var code = root.TryGetProperty("Code", out var c) ? c.GetString() : null;
        if (!string.Equals(code, "OK", StringComparison.OrdinalIgnoreCase))
        {
            var msg = root.TryGetProperty("Message", out var m) ? m.GetString() : json;
            _log.LogWarning("阿里云发送短信验证码失败：{Json}", json);
            throw new InvalidOperationException($"短信发送失败：{msg}");
        }
    }

    /// <summary>核验短信验证码，返回是否通过。</summary>
    public async Task<bool> CheckSmsVerifyCodeAsync(string phone, string verifyCode)
    {
        var p = new Dictionary<string, string>
        {
            ["PhoneNumber"] = phone,
            ["CountryCode"] = "86",
            ["VerifyCode"] = verifyCode,
        };
        var scheme = _cfg["Aliyun:SchemeName"];
        if (!string.IsNullOrWhiteSpace(scheme)) p["SchemeName"] = scheme;
        var json = await CallAsync("CheckSmsVerifyCode", p);
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        if (!(root.TryGetProperty("Code", out var c) && string.Equals(c.GetString(), "OK", StringComparison.OrdinalIgnoreCase)))
            return false;
        if (root.TryGetProperty("Model", out var model) && model.TryGetProperty("VerifyResult", out var vr))
            return string.Equals(vr.GetString(), "PASS", StringComparison.OrdinalIgnoreCase);
        return false;
    }

    /// <summary>用一键登录 token 取手机号；失败返回 null。</summary>
    public async Task<string?> GetMobileAsync(string accessToken)
    {
        try
        {
            var json = await CallAsync("GetMobile", new Dictionary<string, string> { ["AccessToken"] = accessToken });
            using var doc = JsonDocument.Parse(json);
            var root = doc.RootElement;
            if (root.TryGetProperty("GetMobileResultDTO", out var dto) &&
                dto.TryGetProperty("Mobile", out var m))
                return m.GetString();
            _log.LogWarning("阿里云取号未返回手机号：{Json}", json);
            return null;
        }
        catch (Exception e) { _log.LogWarning(e, "阿里云 GetMobile 调用失败"); return null; }
    }

    /// <summary>Dypnsapi 通用 RPC 调用（HMAC-SHA1 签名），返回响应 JSON 文本。</summary>
    private async Task<string> CallAsync(string action, IDictionary<string, string> extra)
    {
        if (!Configured) throw new InvalidOperationException("未配置阿里云密钥（Aliyun:AccessKeyId/AccessKeySecret）");
        var keySecret = _cfg["Aliyun:AccessKeySecret"]!;

        var p = new SortedDictionary<string, string>(StringComparer.Ordinal)
        {
            ["AccessKeyId"] = _cfg["Aliyun:AccessKeyId"]!,
            ["Action"] = action,
            ["Format"] = "JSON",
            ["SignatureMethod"] = "HMAC-SHA1",
            ["SignatureNonce"] = Guid.NewGuid().ToString("N"),
            ["SignatureVersion"] = "1.0",
            ["Timestamp"] = DateTime.UtcNow.ToString("yyyy-MM-ddTHH:mm:ssZ"),
            ["Version"] = "2017-05-25",
        };
        foreach (var kv in extra) p[kv.Key] = kv.Value;

        var canonical = string.Join("&", p.Select(kv => $"{Enc(kv.Key)}={Enc(kv.Value)}"));
        var stringToSign = $"POST&{Enc("/")}&{Enc(canonical)}";
        p["Signature"] = Sign(stringToSign, keySecret + "&");

        var client = _http.CreateClient();
        var resp = await client.PostAsync(Endpoint, new FormUrlEncodedContent(p));
        return await resp.Content.ReadAsStringAsync();
    }

    private static string Sign(string data, string key)
    {
        using var h = new HMACSHA1(Encoding.UTF8.GetBytes(key));
        return Convert.ToBase64String(h.ComputeHash(Encoding.UTF8.GetBytes(data)));
    }

    // 阿里云 RPC 要求的 RFC3986 百分号编码
    private static string Enc(string s) =>
        Uri.EscapeDataString(s).Replace("+", "%20").Replace("*", "%2A").Replace("%7E", "~");
}
