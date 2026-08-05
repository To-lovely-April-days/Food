using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using EatToBeat.Api.Data;
using EatToBeat.Api.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

namespace EatToBeat.Api.Services;

public record AuthResult(string Token, string UserId, bool IsGuest, string? Phone);

/// <summary>账号与鉴权：手机验证码、游客、Apple（占位），签发 JWT。</summary>
public class AuthService
{
    private readonly AppDbContext _db;
    private readonly ISmsSender _sms;
    private readonly OnekeyService _onekey;
    private readonly IConfiguration _cfg;

    public AuthService(AppDbContext db, ISmsSender sms, OnekeyService onekey, IConfiguration cfg)
    {
        _db = db; _sms = sms; _onekey = onekey; _cfg = cfg;
    }

    /// <summary>
    /// 测试开关：TestMode=true → 走测试环境（固定验证码，不发真短信）；
    /// TestMode=false → 走真实阿里云短信验证服务。
    /// 兼容旧配置：未显式设置 Sms:TestMode 时，沿用 Sms:Mode（aliyun=真实 / 其它=测试）。
    /// 启动时可用 appsettings、环境变量 Sms__TestMode，或 dotnet run --Sms:TestMode=true 覆盖。
    /// </summary>
    public bool TestMode =>
        bool.TryParse(_cfg["Sms:TestMode"], out var t)
            ? t
            : !string.Equals(_cfg["Sms:Mode"], "aliyun", StringComparison.OrdinalIgnoreCase);

    // 走真实阿里云短信：非测试模式 且 已配置签名/模板（未配置则安全回退到测试固定码，避免登录不可用）
    private bool UseAliyunSms => !TestMode && _onekey.SmsConfigured;

    // ---- 手机验证码 ----
    public async Task StartPhoneAsync(string phone)
    {
        if (UseAliyunSms)
        {
            await _onekey.SendSmsVerifyCodeAsync(phone); // 验证码由阿里云生成下发，本地不存
            return;
        }
        var code = await _sms.SendCodeAsync(phone);
        _db.Otps.Add(new OtpEntity
        {
            Phone = phone,
            Code = code,
            ExpiresAt = DateTime.UtcNow.AddMinutes(10),
            Consumed = false
        });
        await _db.SaveChangesAsync();
    }

    public async Task<AuthResult?> VerifyPhoneAsync(string phone, string code)
    {
        if (UseAliyunSms)
        {
            var ok = await _onekey.CheckSmsVerifyCodeAsync(phone, code);
            return ok ? await LoginByPhoneAsync(phone) : null;
        }
        var otp = await _db.Otps
            .Where(o => o.Phone == phone && !o.Consumed && o.ExpiresAt > DateTime.UtcNow)
            .OrderByDescending(o => o.Id)
            .FirstOrDefaultAsync();
        if (otp is null || otp.Code != code) return null;

        otp.Consumed = true;
        await _db.SaveChangesAsync();
        return await LoginByPhoneAsync(phone);
    }

    /// <summary>按手机号登录：存在即登录、不存在则创建（手机验证码 / 一键登录共用）。</summary>
    public async Task<AuthResult> LoginByPhoneAsync(string phone)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.Phone == phone);
        if (user is null)
        {
            user = new UserEntity { Phone = phone, IsGuest = false };
            _db.Users.Add(user);
        }
        else
        {
            user.IsGuest = false; // 游客绑定手机后转正
        }
        await _db.SaveChangesAsync();
        return new AuthResult(IssueToken(user), user.Id, user.IsGuest, user.Phone);
    }

    // ---- 游客 ----
    public async Task<AuthResult> GuestAsync()
    {
        var user = new UserEntity { IsGuest = true };
        _db.Users.Add(user);
        await _db.SaveChangesAsync();
        return new AuthResult(IssueToken(user), user.Id, true, null);
    }

    // ---- Apple（占位：真实环境应校验 identityToken 的签名与 aud）----
    public async Task<AuthResult> AppleAsync(string appleSub, string? name)
    {
        var user = await _db.Users.FirstOrDefaultAsync(u => u.AppleSub == appleSub);
        if (user is null)
        {
            user = new UserEntity { AppleSub = appleSub, Name = name, IsGuest = false };
            _db.Users.Add(user);
            await _db.SaveChangesAsync();
        }
        return new AuthResult(IssueToken(user), user.Id, false, user.Phone);
    }

    public async Task<UserEntity?> GetUserAsync(string userId) =>
        await _db.Users.FindAsync(userId);

    // ---- 后台管理员登录（账号密码来自 appsettings: Admin:Username / Admin:Password）----
    public string? AdminLogin(string username, string password)
    {
        var u = _cfg["Admin:Username"];
        var p = _cfg["Admin:Password"];
        if (string.IsNullOrEmpty(u) || string.IsNullOrEmpty(p)) return null;
        if (!string.Equals(username?.Trim(), u, StringComparison.Ordinal) || password != p) return null;

        var key = _cfg["Jwt:Key"] ?? throw new InvalidOperationException("缺少 Jwt:Key");
        var creds = new SigningCredentials(
            new SymmetricSecurityKey(Encoding.UTF8.GetBytes(key)), SecurityAlgorithms.HmacSha256);
        var claims = new List<Claim> { new("uid", "admin"), new("admin", "1") };
        var token = new JwtSecurityToken(
            issuer: _cfg["Jwt:Issuer"], audience: _cfg["Jwt:Audience"],
            claims: claims, expires: DateTime.UtcNow.AddDays(7), signingCredentials: creds);
        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    // ---- JWT ----
    private string IssueToken(UserEntity user)
    {
        var key = _cfg["Jwt:Key"] ?? throw new InvalidOperationException("缺少 Jwt:Key");
        var days = int.TryParse(_cfg["Jwt:ExpireDays"], out var d) ? d : 30;

        var creds = new SigningCredentials(
            new SymmetricSecurityKey(Encoding.UTF8.GetBytes(key)), SecurityAlgorithms.HmacSha256);

        var claims = new List<Claim>
        {
            new("uid", user.Id),
            new(JwtRegisteredClaimNames.Sub, user.Id),
            new("guest", user.IsGuest ? "1" : "0"),
        };
        if (!string.IsNullOrEmpty(user.Phone)) claims.Add(new Claim("phone", user.Phone));

        var token = new JwtSecurityToken(
            issuer: _cfg["Jwt:Issuer"],
            audience: _cfg["Jwt:Audience"],
            claims: claims,
            expires: DateTime.UtcNow.AddDays(days),
            signingCredentials: creds);

        return new JwtSecurityTokenHandler().WriteToken(token);
    }
}
