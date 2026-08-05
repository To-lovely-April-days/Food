namespace EatToBeat.Api.Services;

/// <summary>短信发送抽象。开发模式只打日志；上线时换成阿里云/腾讯云实现即可。</summary>
public interface ISmsSender
{
    /// <summary>开发模式返回固定验证码；真实实现应生成随机码并真正发送，返回所发送的码。</summary>
    Task<string> SendCodeAsync(string phone, string? presetCode = null);
}

/// <summary>开发模式：验证码固定（appsettings: Sms:DevFixedCode），打印到日志，不真正发短信。</summary>
public class DevSmsSender : ISmsSender
{
    private readonly ILogger<DevSmsSender> _log;
    private readonly string _fixed;

    public DevSmsSender(IConfiguration cfg, ILogger<DevSmsSender> log)
    {
        _log = log;
        _fixed = cfg["Sms:DevFixedCode"] ?? "123456";
    }

    public Task<string> SendCodeAsync(string phone, string? presetCode = null)
    {
        var code = presetCode ?? _fixed;
        _log.LogWarning("【开发模式短信】向 {Phone} 发送验证码：{Code}", phone, code);
        return Task.FromResult(code);
    }
}

/*
 * 上线接阿里云短信时，新增一个实现并在 Program.cs 改注册：
 *
 * public class AliyunSmsSender : ISmsSender
 * {
 *     // 注入 AccessKeyId / AccessKeySecret / SignName / TemplateCode
 *     public async Task<string> SendCodeAsync(string phone, string? presetCode = null)
 *     {
 *         var code = presetCode ?? Random.Shared.Next(100000, 999999).ToString();
 *         // 调用 Dysmsapi 的 SendSms，模板参数 {"code": code}
 *         return code;
 *     }
 * }
 */
