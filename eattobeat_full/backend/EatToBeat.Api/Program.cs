using System.Security.Claims;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;
using EatToBeat.Api.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;

var builder = WebApplication.CreateBuilder(args);

builder.Services.ConfigureHttpJsonOptions(o =>
{
    o.SerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.CamelCase;
    o.SerializerOptions.Converters.Add(new JsonStringEnumConverter());
    o.SerializerOptions.DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull;
});

builder.Services.AddCors(o => o.AddDefaultPolicy(p => p.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod()));
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// ---- MySQL（EF Core / Pomelo）----
var conn = builder.Configuration.GetConnectionString("MySql")
           ?? "server=localhost;port=3306;database=eattobeat;user=root;password=123456;";
// 固定服务器版本，避免库尚未创建时 AutoDetect 连接失败；如用 MySQL 5.7 改成 new Version(5,7,0)
var serverVersion = new MySqlServerVersion(new Version(8, 0, 36));
builder.Services.AddDbContext<AppDbContext>(o => o.UseMySql(conn, serverVersion));

// ---- 鉴权（JWT）----
var jwtKey = builder.Configuration["Jwt:Key"]!;
builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            ValidateIssuerSigningKey = true,
            ValidIssuer = builder.Configuration["Jwt:Issuer"],
            ValidAudience = builder.Configuration["Jwt:Audience"],
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey)),
            ClockSkew = TimeSpan.FromMinutes(1),
        };
    });
builder.Services.AddAuthorization();

// ---- 服务 ----
builder.Services.AddHttpClient();                    // 百度/阿里云 HTTP 调用
builder.Services.AddSingleton<FoodStore>();          // 食物目录（只读，内存）
builder.Services.AddSingleton<RecipeStore>();        // 食谱目录（只读，内存）
builder.Services.AddSingleton<RiskService>();        // 风险题库 + 评分（纯逻辑）
builder.Services.AddSingleton<ISmsSender, DevSmsSender>(); // 开发模式短信
builder.Services.AddSingleton<RecognitionService>(); // 百度图像识别
builder.Services.AddSingleton<NutritionService>();   // 证据导向营养评分
builder.Services.AddSingleton<OnekeyService>();      // 阿里云一键登录取号
builder.Services.AddScoped<SummaryService>();        // 依赖 DbContext
builder.Services.AddScoped<AdvisorService>();        // AI 营养顾问 · 洞察内核
builder.Services.AddScoped<NudgeService>();           // AI 营养顾问 · 实时 nudge
builder.Services.AddScoped<ProfileService>();
builder.Services.AddScoped<AuthService>();
builder.Services.AddScoped<AdminService>();          // 后台管理聚合
builder.Services.AddScoped<CircleService>();         // 饭圈信息流
builder.Services.AddScoped<NotificationService>();   // 饭圈互动通知（评论/赞/关注）
builder.Services.AddScoped<BiometricService>();      // 身体状态 · 恢复力（可穿戴 P1）

var app = builder.Build();

// 加载食物 / 风险题库种子
var dataDir = Path.Combine(app.Environment.WebRootPath ?? "wwwroot", "data");
app.Services.GetRequiredService<FoodStore>().Load(dataDir);
app.Services.GetRequiredService<RecipeStore>().Load(dataDir);
app.Services.GetRequiredService<RiskService>().Load(dataDir);

// 建库建表（开发期用 EnsureCreated；后续如需迁移可改 Migrate）
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
    db.Database.EnsureCreated();
    // EnsureCreated 对“已存在的数据库”不会补新表；这里幂等补建后加的表（头像/饭圈），避免老库缺表。
    string[] ddl =
    {
        @"CREATE TABLE IF NOT EXISTS `Avatars` (`UserId` varchar(32) NOT NULL, `Data` longblob NOT NULL,
            `ContentType` varchar(64) NOT NULL, `UpdatedAt` datetime(6) NOT NULL, PRIMARY KEY (`UserId`))
            CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `Posts` (`Id` varchar(16) NOT NULL, `UserId` varchar(32) NOT NULL,
            `FoodName` varchar(64) NOT NULL, `Caption` text NOT NULL, `SystemsJson` text NOT NULL,
            `Topic` varchar(32) NULL, `Visibility` varchar(16) NOT NULL, `Health` int NOT NULL,
            `AntiInflam` int NOT NULL, `AntiOxidant` int NOT NULL, `Fiber` varchar(8) NOT NULL,
            `Glycemic` varchar(8) NOT NULL, `Grade` varchar(16) NOT NULL, `Why` text NOT NULL,
            `Beat` int NOT NULL DEFAULT 0, `Formula` text NULL, `MetricsJson` text NULL, `IngredientsJson` text NULL,
            `LikeCount` int NOT NULL, `CommentCount` int NOT NULL, `CreatedAt` datetime(6) NOT NULL,
            PRIMARY KEY (`Id`), KEY `IX_Posts_CreatedAt` (`CreatedAt`)) CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `PostImages` (`PostId` varchar(16) NOT NULL, `Data` longblob NOT NULL,
            `ContentType` varchar(64) NOT NULL, PRIMARY KEY (`PostId`)) CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `Comments` (`Id` bigint NOT NULL AUTO_INCREMENT, `PostId` varchar(16) NOT NULL,
            `UserId` varchar(32) NOT NULL, `Text` text NOT NULL, `LikeCount` int NOT NULL,
            `CreatedAt` datetime(6) NOT NULL, PRIMARY KEY (`Id`), KEY `IX_Comments_PostId` (`PostId`))
            CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `PostLikes` (`PostId` varchar(16) NOT NULL, `UserId` varchar(32) NOT NULL,
            PRIMARY KEY (`PostId`,`UserId`)) CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `Follows` (`FollowerId` varchar(32) NOT NULL, `FolloweeId` varchar(32) NOT NULL,
            PRIMARY KEY (`FollowerId`,`FolloweeId`)) CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `Nudges` (`Id` bigint NOT NULL AUTO_INCREMENT, `UserId` varchar(32) NOT NULL,
            `Date` date NOT NULL, `Type` varchar(16) NOT NULL, `NudgeKey` varchar(32) NOT NULL,
            `Title` varchar(64) NOT NULL, `Body` text NOT NULL, `PopupShown` tinyint(1) NOT NULL DEFAULT 0,
            `Dismissed` tinyint(1) NOT NULL DEFAULT 0, `CreatedAt` datetime(6) NOT NULL,
            PRIMARY KEY (`Id`), KEY `IX_Nudges_User_Date` (`UserId`,`Date`)) CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `Notifications` (`Id` bigint NOT NULL AUTO_INCREMENT, `UserId` varchar(32) NOT NULL,
            `Kind` varchar(16) NOT NULL, `ActorId` varchar(32) NOT NULL, `PostId` varchar(16) NULL,
            `CommentId` bigint NULL, `Text` text NULL, `IsRead` tinyint(1) NOT NULL DEFAULT 0,
            `CreatedAt` datetime(6) NOT NULL,
            PRIMARY KEY (`Id`), KEY `IX_Notifications_User` (`UserId`,`CreatedAt`)) CHARACTER SET=utf8mb4;",
        @"CREATE TABLE IF NOT EXISTS `Biometrics` (`UserId` varchar(32) NOT NULL, `Date` date NOT NULL,
            `SleepMin` int NULL, `DeepMin` int NULL, `RemMin` int NULL, `RestingHr` int NULL, `Spo2` int NULL,
            `Steps` int NULL, `Recovery` int NULL,
            `SleepQuality` int NULL, `Awakenings` int NULL, `Morning` int NULL, `Soreness` int NULL,
            `Stress` int NULL, `Disturb` varchar(128) NULL, `Source` varchar(16) NULL,
            `UpdatedAt` datetime(6) NOT NULL,
            PRIMARY KEY (`UserId`,`Date`)) CHARACTER SET=utf8mb4;",
    };
    foreach (var sql in ddl)
    {
        try { db.Database.ExecuteSqlRaw(sql); }
        catch (Exception ex) { app.Logger.LogWarning(ex, "补建表失败：{Sql}", sql[..Math.Min(60, sql.Length)]); }
    }
    // 老库的 Posts 缺列时才补（先查列，避免重复 ALTER 触发报错日志）
    try
    {
        var cols = db.Database.SqlQueryRaw<string>(
            "SELECT COLUMN_NAME AS Value FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'Posts'").ToList();
        if (cols.Count > 0)
        {
            var need = new (string col, string ddl)[]
            {
                ("Beat", "ALTER TABLE `Posts` ADD COLUMN `Beat` int NOT NULL DEFAULT 0;"),
                ("Formula", "ALTER TABLE `Posts` ADD COLUMN `Formula` text NULL;"),
                ("MetricsJson", "ALTER TABLE `Posts` ADD COLUMN `MetricsJson` text NULL;"),
                ("IngredientsJson", "ALTER TABLE `Posts` ADD COLUMN `IngredientsJson` text NULL;"),
            };
            foreach (var (col, alter) in need)
                if (!cols.Contains(col, StringComparer.OrdinalIgnoreCase))
                    db.Database.ExecuteSqlRaw(alter);
        }
    }
    catch (Exception ex) { app.Logger.LogWarning(ex, "Posts 列补建检查失败"); }
    // 老库的 Logs 缺列时补（饭圈同步用）
    try
    {
        var cols = db.Database.SqlQueryRaw<string>(
            "SELECT COLUMN_NAME AS Value FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'Logs'").ToList();
        if (cols.Count > 0)
        {
            var need = new (string col, string ddl)[]
            {
                ("SystemsJson", "ALTER TABLE `Logs` ADD COLUMN `SystemsJson` text NULL;"),
                ("Source", "ALTER TABLE `Logs` ADD COLUMN `Source` varchar(16) NULL;"),
                ("Score", "ALTER TABLE `Logs` ADD COLUMN `Score` int NULL;"),
            };
            foreach (var (col, alter) in need)
                if (!cols.Contains(col, StringComparer.OrdinalIgnoreCase))
                    db.Database.ExecuteSqlRaw(alter);
        }
    }
    catch (Exception ex) { app.Logger.LogWarning(ex, "Logs 列补建检查失败"); }
    // 老库的 Biometrics 缺列时补（答题式主观录入用）
    try
    {
        var cols = db.Database.SqlQueryRaw<string>(
            "SELECT COLUMN_NAME AS Value FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'Biometrics'").ToList();
        if (cols.Count > 0)
        {
            var need = new (string col, string ddl)[]
            {
                ("SleepQuality", "ALTER TABLE `Biometrics` ADD COLUMN `SleepQuality` int NULL;"),
                ("Awakenings",   "ALTER TABLE `Biometrics` ADD COLUMN `Awakenings` int NULL;"),
                ("Morning",      "ALTER TABLE `Biometrics` ADD COLUMN `Morning` int NULL;"),
                ("Soreness",     "ALTER TABLE `Biometrics` ADD COLUMN `Soreness` int NULL;"),
                ("Stress",       "ALTER TABLE `Biometrics` ADD COLUMN `Stress` int NULL;"),
                ("Disturb",      "ALTER TABLE `Biometrics` ADD COLUMN `Disturb` varchar(128) NULL;"),
                ("Source",       "ALTER TABLE `Biometrics` ADD COLUMN `Source` varchar(16) NULL;"),
            };
            foreach (var (col, alter) in need)
                if (!cols.Contains(col, StringComparer.OrdinalIgnoreCase))
                    db.Database.ExecuteSqlRaw(alter);
        }
    }
    catch (Exception ex) { app.Logger.LogWarning(ex, "Biometrics 列补建检查失败"); }

    // 启动时打印短信验证模式，方便确认测试开关状态
    var authSvc = scope.ServiceProvider.GetRequiredService<AuthService>();
    app.Logger.LogWarning("📱 短信验证：{Mode}",
        authSvc.TestMode
            ? "测试环境（固定验证码 " + (builder.Configuration["Sms:DevFixedCode"] ?? "123456") + "，不发真短信）"
            : "阿里云真实短信服务");
}

app.UseCors();
app.UseDefaultFiles();   // /admin/ → /admin/index.html
app.UseStaticFiles();    // 提供 wwwroot 下的后台管理静态页
app.UseAuthentication();
app.UseAuthorization();
app.UseSwagger();
app.UseSwaggerUI();

// 从 JWT 取 userId
static string Uid(ClaimsPrincipal u) =>
    u.FindFirstValue("uid") ?? u.FindFirstValue(ClaimTypes.NameIdentifier) ?? "";

// 校验后台管理员身份
static bool IsAdmin(ClaimsPrincipal u) => u.FindFirstValue("admin") == "1";

// 解析帖子 IngredientsJson（字符串数组）→ List<string>
static List<string> ParseIngredientNames(string? json)
{
    if (string.IsNullOrWhiteSpace(json)) return new();
    try { return System.Text.Json.JsonSerializer.Deserialize<List<string>>(json) ?? new(); }
    catch { return new(); }
}

// 解析 "angiogenesis,dna" → List<DefenseSystem>
static List<DefenseSystem> ParseSystemsCsv(string? csv)
{
    var list = new List<DefenseSystem>();
    if (string.IsNullOrWhiteSpace(csv)) return list;
    foreach (var part in csv.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
        if (Enum.TryParse<DefenseSystem>(part, true, out var s) && !list.Contains(s)) list.Add(s);
    return list;
}

// ================= 公共（无需登录）=================
app.MapGet("/api/systems", () => FoodStore.Systems);

// App 版本检查（公开）：客户端比对自身 build 决定是否提示/强制更新
app.MapGet("/api/app/version", (IConfiguration cfg) => Results.Ok(new AppVersionInfo(
    cfg["AppUpdate:LatestVersion"] ?? "1.0.0",
    int.TryParse(cfg["AppUpdate:LatestBuild"], out var b) ? b : 1,
    cfg["AppUpdate:DownloadUrl"] ?? "",
    cfg["AppUpdate:Notes"] ?? "",
    int.TryParse(cfg["AppUpdate:MinBuild"], out var m) ? m : 0)));

app.MapGet("/api/foods", (FoodStore s, string? system, string? q, string? category, int page = 1, int pageSize = 50) =>
{
    var all = s.Query(system, q, category).ToList();
    var items = all.Skip((page - 1) * pageSize).Take(pageSize)
        .Select(f => new FoodListItem(f.Id, f.NameCn, f.NameEn, f.Category, f.Systems)).ToList();
    return Results.Ok(new FoodPage(all.Count, items));
});

app.MapGet("/api/foods/{id}", (FoodStore s, string id) =>
    s.Get(id) is { } f ? Results.Ok(f) : Results.NotFound());

app.MapGet("/api/foods/general-cautions", (FoodStore s) => s.GeneralCautions);

// ================= 食谱（源自原书第16章）=================
app.MapGet("/api/recipes", (RecipeStore rs, string? system) =>
{
    var items = rs.Query(system).Select(r => new
    {
        id = r.Id, name = r.Name, time = r.Time, cook = r.Cook,
        mainIngredient = r.MainIngredient, intro = r.Intro, systems = r.Systems
    }).ToList();
    return Results.Ok(items);
});

app.MapGet("/api/recipes/{id}", (RecipeStore rs, string id) =>
    rs.Get(id) is { } r ? Results.Ok(r) : Results.NotFound());

// 记录一道菜：作为一条记录计入今日（FoodId=recipe:<id>），覆盖按食谱强化的系统计。
app.MapPost("/api/recipes/{id}/log", async (RecipeStore rs, SummaryService svc, AppDbContext db, ClaimsPrincipal u, string id, RecipeLogRequest req) =>
{
    var r = rs.Get(id);
    if (r is null) return Results.NotFound();
    var uid = Uid(u);
    var log = new DailyLog
    {
        UserId = uid, FoodId = $"recipe:{id}", Name = r.Name,
        Date = req.Date, Time = req.Time, Meal = req.Meal, Servings = 1
    };
    db.Logs.Add(log);
    await db.SaveChangesAsync();
    var day = svc.Day(uid, req.Date);
    return Results.Ok(new { coverageCount = day.CoverageCount });
}).RequireAuthorization().WithName("LogRecipe");

app.MapGet("/api/risk/questions", (RiskService svc) => Results.Ok(svc.Data));

// ================= 鉴权 =================
app.MapPost("/api/auth/phone/start", async (AuthService auth, PhoneStartRequest req) =>
{
    if (string.IsNullOrWhiteSpace(req.Phone))
        return Results.BadRequest(new { error = new { code = "bad_phone", message = "手机号必填" } });
    try { await auth.StartPhoneAsync(req.Phone.Trim()); }
    catch (Exception e)
    { return Results.BadRequest(new { error = new { code = "sms_failed", message = e.Message } }); }
    return Results.Ok(new { sent = true });
});

app.MapPost("/api/auth/phone/verify", async (AuthService auth, PhoneVerifyRequest req) =>
{
    var r = await auth.VerifyPhoneAsync(req.Phone.Trim(), req.Code.Trim());
    return r is null
        ? Results.BadRequest(new { error = new { code = "bad_code", message = "验证码错误或已过期" } })
        : Results.Ok(new AuthResponse(r.Token, r.UserId, r.IsGuest, r.Phone));
});

app.MapPost("/api/auth/guest", async (AuthService auth, FoodStore s, AppDbContext db) =>
{
    var r = await auth.GuestAsync();
    SeedSampleData(s, db, r.UserId);   // 新游客铺一点演示数据，首屏不空
    await db.SaveChangesAsync();
    return Results.Ok(new AuthResponse(r.Token, r.UserId, r.IsGuest, r.Phone));
});

app.MapPost("/api/auth/apple", async (AuthService auth, AppleLoginRequest req) =>
{
    // 占位：真实环境需校验 identityToken 签名；这里用其作为稳定标识
    var r = await auth.AppleAsync(req.IdentityToken, req.FullName);
    return Results.Ok(new AuthResponse(r.Token, r.UserId, r.IsGuest, r.Phone));
});

// 阿里云一键登录：客户端 SDK 拿到 token → 服务端取真实手机号 → 登录/注册
app.MapPost("/api/auth/onekey/verify", async (OnekeyService onekey, AuthService auth, OnekeyRequest req) =>
{
    if (!onekey.Configured)
        return Results.BadRequest(new { error = new { code = "onekey_unconfigured", message = "后端未配置阿里云密钥" } });
    var mobile = await onekey.GetMobileAsync(req.Token);
    if (string.IsNullOrEmpty(mobile))
        return Results.BadRequest(new { error = new { code = "onekey_failed", message = "取号失败，请改用短信验证码登录" } });
    var r = await auth.LoginByPhoneAsync(mobile);
    return Results.Ok(new AuthResponse(r.Token, r.UserId, r.IsGuest, r.Phone));
});

app.MapGet("/api/auth/me", async (AuthService auth, ClaimsPrincipal u) =>
{
    var user = await auth.GetUserAsync(Uid(u));
    return user is null
        ? Results.NotFound()
        : Results.Ok(new UserInfo(user.Id, user.Phone, user.IsGuest, user.Name));
}).RequireAuthorization();

// 头像：二进制存库，卸载重装/换设备登录后仍可恢复。
app.MapGet("/api/me/avatar", async (AppDbContext db, ClaimsPrincipal u) =>
{
    var uid = Uid(u);
    var a = await db.Avatars.AsNoTracking().FirstOrDefaultAsync(x => x.UserId == uid);
    return a is null || a.Data.Length == 0 ? Results.NoContent() : Results.File(a.Data, a.ContentType);
}).RequireAuthorization();

app.MapPost("/api/me/avatar", async (AppDbContext db, ClaimsPrincipal u, HttpRequest req) =>
{
    var uid = Uid(u);
    if (string.IsNullOrEmpty(uid)) return Results.Unauthorized();
    if (!req.HasFormContentType) return Results.BadRequest(new { error = "需以 multipart/form-data 上传 image" });
    var form = await req.ReadFormAsync();
    var file = form.Files["image"] ?? (form.Files.Count > 0 ? form.Files[0] : null);
    if (file is null || file.Length == 0) return Results.BadRequest(new { error = "缺少 image 文件" });
    using var ms = new MemoryStream();
    await file.CopyToAsync(ms);
    var a = await db.Avatars.FirstOrDefaultAsync(x => x.UserId == uid);
    if (a is null) { a = new AvatarEntity { UserId = uid }; db.Avatars.Add(a); }
    a.Data = ms.ToArray();
    a.ContentType = string.IsNullOrWhiteSpace(file.ContentType) ? "image/jpeg" : file.ContentType;
    a.UpdatedAt = DateTime.UtcNow;
    await db.SaveChangesAsync();
    return Results.Ok(new { ok = true, updatedAt = a.UpdatedAt });
}).RequireAuthorization().DisableAntiforgery();

// 注销账户：永久删除该用户的全部数据（账号、记录、画像、评估历史、头像、验证码）。不可恢复。
app.MapDelete("/api/me", async (AppDbContext db, ClaimsPrincipal u) =>
{
    var uid = Uid(u);
    if (string.IsNullOrEmpty(uid)) return Results.Unauthorized();
    var user = await db.Users.FirstOrDefaultAsync(x => x.Id == uid);
    if (user is null) return Results.NotFound();

    await db.Logs.Where(x => x.UserId == uid).ExecuteDeleteAsync();
    await db.Profiles.Where(x => x.UserId == uid).ExecuteDeleteAsync();
    await db.RiskResults.Where(x => x.UserId == uid).ExecuteDeleteAsync();
    await db.Avatars.Where(x => x.UserId == uid).ExecuteDeleteAsync();
    if (!string.IsNullOrEmpty(user.Phone))
        await db.Otps.Where(x => x.Phone == user.Phone).ExecuteDeleteAsync();
    db.Users.Remove(user);
    await db.SaveChangesAsync();
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

// ================= 风险评估（需登录，存历史）=================
app.MapPost("/api/risk/score", async (RiskService svc, AppDbContext db, ClaimsPrincipal u, List<RiskAnswer> answers) =>
{
    var result = svc.Score(answers);
    db.RiskResults.Add(new RiskResultEntity
    {
        UserId = Uid(u),
        TotalScore = result.TotalScore,
        MaxScore = result.MaxScore,
        ZoneKey = result.ZoneKey,
        ZoneLabel = result.ZoneLabel,
        ZoneColor = result.ZoneColor,
        Summary = result.Summary,
        ActionsJson = JsonSerializer.Serialize(result.Actions),
        Position = result.Position,
        Sex = result.Sex,
        AnswersJson = JsonSerializer.Serialize(answers),
    });
    await db.SaveChangesAsync();
    return Results.Ok(result);
}).RequireAuthorization();

app.MapGet("/api/risk/history", (AppDbContext db, ClaimsPrincipal u) =>
{
    var uid = Uid(u);
    var items = db.RiskResults.Where(r => r.UserId == uid)
        .OrderByDescending(r => r.CreatedAt)
        .Select(r => new RiskHistoryItem(r.Id, r.TotalScore, r.MaxScore,
            r.ZoneKey, r.ZoneLabel, r.ZoneColor, r.Position, r.CreatedAt))
        .ToList();
    return Results.Ok(items);
}).RequireAuthorization();

// ================= 画像（需登录）=================
app.MapPost("/api/profile", (ProfileService svc, ClaimsPrincipal u, ProfileRequest req) =>
    Results.Ok(svc.Build(Uid(u), req))).RequireAuthorization();

app.MapGet("/api/profile", (ProfileService svc, ClaimsPrincipal u) =>
    svc.Get(Uid(u)) is { } p ? Results.Ok(p) : Results.NoContent()).RequireAuthorization();

// ================= 每日记录（需登录）=================
app.MapGet("/api/days/{date}", (SummaryService svc, ClaimsPrincipal u, string date) =>
    DateOnly.TryParse(date, out var d)
        ? Results.Ok(svc.Day(Uid(u), d))
        : Results.BadRequest(new { error = new { code = "bad_date", message = "date 应为 yyyy-MM-dd" } }))
    .RequireAuthorization();

// 历史日历：某月每天的系统覆盖数（只含有记录的日期）
app.MapGet("/api/history/{year:int}/{month:int}", (SummaryService svc, ClaimsPrincipal u, int year, int month) =>
    (month is < 1 or > 12)
        ? Results.BadRequest(new { error = new { code = "bad_month", message = "month 应为 1-12" } })
        : Results.Ok(new MonthHistory(year, month, svc.Month(Uid(u), year, month))))
    .RequireAuthorization();

app.MapPost("/api/logs", async (FoodStore s, SummaryService svc, AppDbContext db, ClaimsPrincipal u, LogRequest req) =>
{
    var inCatalog = !string.IsNullOrWhiteSpace(req.FoodId) && s.Get(req.FoodId!) is not null;
    // 库外（识别到但不在 202 食物库）：允许记录，用 name 作为显示名
    if (!inCatalog && string.IsNullOrWhiteSpace(req.Name))
        return Results.BadRequest(new { error = new { code = "no_food", message = "缺少 foodId 或 name" } });

    var uid = Uid(u);
    var name = req.Name?.Trim();
    var foodId = inCatalog ? req.FoodId! : $"custom:{name}";
    var log = new DailyLog
    {
        UserId = uid, FoodId = foodId, Name = inCatalog ? null : name,
        Date = req.Date, Time = req.Time, Meal = req.Meal, Servings = req.Servings
    };
    db.Logs.Add(log);
    await db.SaveChangesAsync();

    var f = s.Get(foodId);
    var item = new LogItem(log.Id, foodId, f?.NameCn ?? name ?? foodId, log.Time, log.Meal,
        f?.Systems.Select(t => t.System).Distinct().ToList() ?? new(), f != null);
    var day = svc.Day(uid, req.Date);
    return Results.Ok(new LogCreated(item, day.CoverageCount));
}).RequireAuthorization();

app.MapDelete("/api/logs/{id}", async (AppDbContext db, ClaimsPrincipal u, string id) =>
{
    var uid = Uid(u);
    var log = await db.Logs.FirstOrDefaultAsync(l => l.Id == id && l.UserId == uid);
    if (log is null) return Results.NotFound();
    db.Logs.Remove(log);
    await db.SaveChangesAsync();
    return Results.NoContent();
}).RequireAuthorization();

// ================= 拍照识别（需登录）=================
// multipart/form-data，字段名 image。返回匹配到食物库的候选（FoodId 非空可直接记录）。
app.MapPost("/api/recognize", async (RecognitionService rec, HttpRequest req) =>
{
    if (!rec.Configured)
        return Results.BadRequest(new { error = new { code = "rec_unconfigured", message = "后端未配置百度识别密钥" } });
    if (!req.HasFormContentType)
        return Results.BadRequest(new { error = new { code = "no_image", message = "需以 multipart/form-data 上传 image" } });
    var form = await req.ReadFormAsync();
    var file = form.Files["image"];
    if (file is null || file.Length == 0)
        return Results.BadRequest(new { error = new { code = "no_image", message = "缺少 image 文件" } });
    using var ms = new MemoryStream();
    await file.CopyToAsync(ms);
    var candidates = await rec.RecognizeAsync(ms.ToArray());
    return Results.Ok(candidates);
}).RequireAuthorization().DisableAntiforgery();

// 库外食物的 AI 简介（GLM-4V-Flash）
app.MapGet("/api/ai/food-info", async (RecognitionService rec, string? name) =>
    string.IsNullOrWhiteSpace(name)
        ? Results.BadRequest(new { error = new { code = "no_name", message = "缺少 name" } })
        : Results.Ok(await rec.FoodInfoAsync(name)))
    .RequireAuthorization();

// 库外食材图标：AI 从现有图标集里挑最接近的一个键
app.MapPost("/api/ai/food-icon", async (RecognitionService rec, IconKeyRequest req) =>
    Results.Ok(new { key = await rec.SuggestIconKeyAsync(req.Name ?? "", req.Keys ?? new()) }))
    .RequireAuthorization();

// 库外食材：用免费的 glm-4v-flash 判断是不是食材（food: true/false/null）
app.MapGet("/api/ai/is-food", async (RecognitionService rec, string? name) =>
    Results.Ok(new { food = await rec.IsFoodNameAsync(name ?? "") }))
    .RequireAuthorization();

// ================= 洞察（需登录）=================
app.MapGet("/api/insights/week", (SummaryService svc, ClaimsPrincipal u, string? endDate) =>
{
    var end = DateOnly.TryParse(endDate, out var d) ? d : DateOnly.FromDateTime(DateTime.Today);
    return Results.Ok(svc.Week(Uid(u), end));
}).RequireAuthorization();

// AI 营养顾问 · 洞察内核（确定性周分析，洞察页/周报/nudge/对话共用）
app.MapGet("/api/advisor/insight", (AdvisorService advisor, ClaimsPrincipal u, string? date) =>
{
    var day = DateOnly.TryParse(date, out var d) ? d : DateOnly.FromDateTime(DateTime.Today);
    return Results.Ok(advisor.Build(Uid(u), day));
}).RequireAuthorization();

// AI 营养顾问 · 实时 nudge（每天最多 1 条；justLogged=刚打完卡才可能弹窗）
app.MapGet("/api/advisor/nudge", (NudgeService nudge, ClaimsPrincipal u, string? date, bool? justLogged) =>
{
    var nowBj = DateTime.UtcNow.AddHours(8);
    var day = DateOnly.TryParse(date, out var d) ? d : DateOnly.FromDateTime(nowBj);
    var n = nudge.GetForToday(Uid(u), day, nowBj.Hour, justLogged ?? false);
    return Results.Ok(new { nudge = n });
}).RequireAuthorization();

app.MapPost("/api/advisor/nudge/dismiss", (NudgeService nudge, ClaimsPrincipal u, string? date) =>
{
    var nowBj = DateTime.UtcNow.AddHours(8);
    var day = DateOnly.TryParse(date, out var d) ? d : DateOnly.FromDateTime(nowBj);
    nudge.Dismiss(Uid(u), day);
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

// AI 营养顾问 · 周报 + 人格卡（确定性周结算，唯一人格）
app.MapGet("/api/advisor/weekly", (AdvisorService advisor, ClaimsPrincipal u, string? date) =>
{
    var day = DateOnly.TryParse(date, out var d) ? d : DateOnly.FromDateTime(DateTime.Today);
    return Results.Ok(advisor.WeeklyReport(Uid(u), day));
}).RequireAuthorization();

// AI 营养顾问 · 对话（只谈饮食；命中医疗红线安全回退，不诊断/不治疗）
app.MapPost("/api/advisor/chat", async (AdvisorService advisor, RecognitionService rec, ClaimsPrincipal u, AdvisorChatRequest body) =>
{
    var today = DateOnly.FromDateTime(DateTime.Today);
    var facts = advisor.ChatFacts(Uid(u), today);
    var reply = await rec.AdvisorChatAsync(body.Message ?? "", facts, body.History, body.Lang);
    return Results.Ok(reply);
}).RequireAuthorization();

// ================= 用户名（手机登录后若无名则需设置）=================
app.MapGet("/api/me/username/suggest", async (RecognitionService rec) =>
    Results.Ok(new { name = await rec.SuggestUsernameAsync() })).RequireAuthorization();

app.MapPost("/api/me/username", async (AppDbContext db, ClaimsPrincipal u, UsernameRequest req) =>
{
    var uid = Uid(u);
    var name = (req.Name ?? "").Trim();
    if (name.Length is < 1 or > 12)
        return Results.Json(new { error = new { code = "bad_name", message = "用户名需为 1-12 个字" } }, statusCode: 400);
    if (Profanity.Contains(name))
        return Results.Json(new { error = new { code = "bad_name", message = "用户名含敏感词，换一个吧" } }, statusCode: 400);
    var user = await db.Users.FirstOrDefaultAsync(x => x.Id == uid);
    if (user is null) return Results.NotFound();
    user.Name = name;
    await db.SaveChangesAsync();
    return Results.Ok(new { name });
}).RequireAuthorization();

// ================= 饭圈（社区，需登录）=================
app.MapPost("/api/circle/posts", async (RecognitionService rec, NutritionService nutri, CircleService circle, AppDbContext db, AuthService auth, ClaimsPrincipal u, HttpRequest req) =>
{
    var uid = Uid(u);
    if (string.IsNullOrEmpty(uid)) return Results.Unauthorized();
    var user = await auth.GetUserAsync(uid);
    if (user is null) return Results.Unauthorized();
    if (string.IsNullOrWhiteSpace(user.Name))
        return Results.Json(new { error = new { code = "no_username", message = "请先设置用户名" } }, statusCode: 400);
    if (!req.HasFormContentType) return Results.BadRequest(new { error = "需以 multipart/form-data 上传" });
    var form = await req.ReadFormAsync();
    var file = form.Files["image"] ?? (form.Files.Count > 0 ? form.Files[0] : null);
    if (file is null || file.Length == 0)
        return Results.Json(new { error = new { code = "no_image", message = "缺少图片" } }, statusCode: 400);
    using var ms = new MemoryStream();
    await file.CopyToAsync(ms);
    var bytes = ms.ToArray();

    var foodName = form["foodName"].ToString().Trim();
    if (string.IsNullOrEmpty(foodName)) foodName = "一道美食";
    var caption = Profanity.Mask(form["caption"].ToString().Trim());
    var topic = form["topic"].ToString();
    var visibility = string.IsNullOrWhiteSpace(form["visibility"]) ? "public" : form["visibility"].ToString();
    var systemsHint = ParseSystemsCsv(form["systems"].ToString());
    var ingredientIds = form["ingredients"].ToString()
        .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).ToList();
    // 库外（手输）食材名：一起参与 AI 逐成分分析
    var customNames = form["customIngredients"].ToString()
        .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries).ToList();

    // 手动录入生成的配图（食材图标合成卡）跳过判图；照片则正常判图。
    var generated = form["generated"].ToString() is "1" or "true";
    // 判图与评分互不依赖，并发执行（ScoreAsync 不碰 DbContext）以缩短总耗时。
    // 判图：不是食物就拒绝；评分：发帖时调一次 AI 逐成分分析（失败退内置成分库），结果随帖存库。
    var verifyTask = generated ? Task.FromResult(true) : rec.VerifyFoodAsync(bytes);
    var scoreTask = nutri.ScoreAsync(ingredientIds, foodName, systemsHint, customNames);
    if (!await verifyTask)
        return Results.Json(new { error = new { code = "not_food", message = "图片好像不是食物，换一张美食照片再分享吧" } }, statusCode: 400);
    var ev = await scoreTask;
    var post = new PostEntity
    {
        UserId = uid, FoodName = foodName, Caption = caption,
        SystemsJson = CircleService.SystemsJson(ev.Systems),
        Topic = string.IsNullOrWhiteSpace(topic) ? null : topic, Visibility = visibility,
        Health = ev.Health, AntiInflam = ev.AntiInflam, AntiOxidant = ev.AntiOxidant,
        Fiber = ev.Fiber, Glycemic = ev.Glycemic, Grade = ev.Grade, Why = ev.Why,
        Beat = ev.Beat, Formula = ev.Formula,
        MetricsJson = System.Text.Json.JsonSerializer.Serialize(ev.Metrics),
        IngredientsJson = System.Text.Json.JsonSerializer.Serialize(ev.Ingredients),
    };
    db.Posts.Add(post);
    db.PostImages.Add(new PostImageEntity
    {
        PostId = post.Id, Data = bytes,
        ContentType = string.IsNullOrWhiteSpace(file.ContentType) ? "image/jpeg" : file.ContentType
    });
    await db.SaveChangesAsync();
    return Results.Ok(await circle.PostAsync(uid, post.Id));
}).RequireAuthorization().DisableAntiforgery();

app.MapGet("/api/circle/feed", async (CircleService circle, ClaimsPrincipal u, string? tab, int page = 1, int pageSize = 10) =>
    Results.Ok(await circle.FeedAsync(Uid(u), tab ?? "recommend", page < 1 ? 1 : page,
        pageSize < 1 ? 10 : Math.Min(pageSize, 30)))).RequireAuthorization();

app.MapGet("/api/circle/posts/{id}", async (CircleService circle, NutritionService nutri, AppDbContext db, ClaimsPrincipal u, string id) =>
{
    var post = await db.Posts.FirstOrDefaultAsync(p => p.Id == id);
    if (post is null) return Results.NotFound();
    // 老帖缺少「逐项依据」时，用内置成分库一次性补齐并存库（非 AI，不额外花钱）
    if (string.IsNullOrWhiteSpace(post.MetricsJson))
    {
        var systems = CircleService.ParseSystems(post.SystemsJson);
        var names = ParseIngredientNames(post.IngredientsJson);
        var (metrics, formula, beat) = nutri.RebuildEvidence(
            post.AntiInflam, post.AntiOxidant, post.Fiber, post.Glycemic, post.Health, names, post.FoodName, systems);
        post.MetricsJson = System.Text.Json.JsonSerializer.Serialize(metrics);
        post.Formula = formula;
        if (post.Beat <= 0) post.Beat = beat;
        await db.SaveChangesAsync();
    }
    return await circle.PostAsync(Uid(u), id) is { } d ? Results.Ok(d) : Results.NotFound();
}).RequireAuthorization();

// 关注页：推荐关注 / 今天在吃头像条
app.MapGet("/api/circle/suggested-users", async (CircleService circle, ClaimsPrincipal u) =>
    Results.Ok(await circle.SuggestedUsersAsync(Uid(u)))).RequireAuthorization();
app.MapGet("/api/circle/following-users", async (CircleService circle, ClaimsPrincipal u) =>
    Results.Ok(await circle.FollowingUsersAsync(Uid(u)))).RequireAuthorization();

// 高分榜：period = week | month | all
app.MapGet("/api/circle/leaderboard", async (CircleService circle, ClaimsPrincipal u, string? period) =>
    Results.Ok(await circle.LeaderboardAsync(Uid(u), period ?? "week"))).RequireAuthorization();

// 帖子图片公开访问（社区内容），便于 Image.network 直接加载
app.MapGet("/api/circle/posts/{id}/image", async (AppDbContext db, string id) =>
{
    var im = await db.PostImages.AsNoTracking().FirstOrDefaultAsync(x => x.PostId == id);
    return im is null || im.Data.Length == 0 ? Results.NotFound() : Results.File(im.Data, im.ContentType);
});

// 公开读取某用户头像（饭圈展示他人头像用）
app.MapGet("/api/users/{id}/avatar", async (AppDbContext db, string id) =>
{
    var a = await db.Avatars.AsNoTracking().FirstOrDefaultAsync(x => x.UserId == id);
    return a is null || a.Data.Length == 0 ? Results.NotFound() : Results.File(a.Data, a.ContentType);
});

app.MapPost("/api/circle/posts/{id}/like", async (AppDbContext db, NotificationService notif, ClaimsPrincipal u, string id) =>
{
    var uid = Uid(u);
    var post = await db.Posts.FirstOrDefaultAsync(p => p.Id == id);
    if (post is null) return Results.NotFound();
    var like = await db.PostLikes.FirstOrDefaultAsync(l => l.PostId == id && l.UserId == uid);
    bool liked;
    if (like is null) { db.PostLikes.Add(new PostLikeEntity { PostId = id, UserId = uid }); post.LikeCount++; liked = true; }
    else { db.PostLikes.Remove(like); post.LikeCount = Math.Max(0, post.LikeCount - 1); liked = false; }
    if (liked) notif.Add(post.UserId, uid, "like", id, null, post.FoodName);  // 通知作者
    await db.SaveChangesAsync();
    return Results.Ok(new { liked, likeCount = post.LikeCount });
}).RequireAuthorization();

app.MapGet("/api/circle/posts/{id}/comments", async (CircleService circle, ClaimsPrincipal u, string id) =>
    Results.Ok(await circle.CommentsAsync(Uid(u), id))).RequireAuthorization();

app.MapPost("/api/circle/posts/{id}/comments", async (AppDbContext db, CircleService circle, NotificationService notif, ClaimsPrincipal u, string id, CommentRequest req) =>
{
    var uid = Uid(u);
    var post = await db.Posts.FirstOrDefaultAsync(p => p.Id == id);
    if (post is null) return Results.NotFound();
    var text = (req.Text ?? "").Trim();
    if (text.Length == 0) return Results.BadRequest(new { error = "评论不能为空" });
    if (text.Length > 300) text = text[..300];
    var c = new CommentEntity { PostId = id, UserId = uid, Text = Profanity.Mask(text) };
    db.Comments.Add(c);
    post.CommentCount++;
    await db.SaveChangesAsync();
    notif.Add(post.UserId, uid, "comment", id, c.Id, c.Text);  // 评论通知作者（含内容预览）
    await db.SaveChangesAsync();
    var dtos = await circle.CommentsAsync(uid, id);
    return Results.Ok(dtos.FirstOrDefault(x => x.Id == c.Id));
}).RequireAuthorization();

// 删除自己的评论（管理员亦可）
app.MapDelete("/api/circle/comments/{id:long}", async (AppDbContext db, ClaimsPrincipal u, long id) =>
{
    var uid = Uid(u);
    var c = await db.Comments.FirstOrDefaultAsync(x => x.Id == id);
    if (c is null) return Results.NotFound();
    if (c.UserId != uid && !IsAdmin(u)) return Results.Forbid();
    db.Comments.Remove(c);
    var post = await db.Posts.FirstOrDefaultAsync(p => p.Id == c.PostId);
    if (post is not null) post.CommentCount = Math.Max(0, post.CommentCount - 1);
    await db.SaveChangesAsync();
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

app.MapPost("/api/circle/users/{id}/follow", async (AppDbContext db, NotificationService notif, ClaimsPrincipal u, string id) =>
{
    var uid = Uid(u);
    if (uid == id) return Results.BadRequest(new { error = "不能关注自己" });
    var f = await db.Follows.FirstOrDefaultAsync(x => x.FollowerId == uid && x.FolloweeId == id);
    bool followed;
    if (f is null) { db.Follows.Add(new FollowEntity { FollowerId = uid, FolloweeId = id }); followed = true; }
    else { db.Follows.Remove(f); followed = false; }
    if (followed) notif.Add(id, uid, "follow");  // 通知被关注者
    await db.SaveChangesAsync();
    return Results.Ok(new { followed });
}).RequireAuthorization();

app.MapDelete("/api/circle/posts/{id}", async (AppDbContext db, ClaimsPrincipal u, string id) =>
{
    var uid = Uid(u);
    var post = await db.Posts.FirstOrDefaultAsync(p => p.Id == id);
    if (post is null) return Results.NotFound();
    if (post.UserId != uid && !IsAdmin(u)) return Results.Forbid();
    await db.Comments.Where(c => c.PostId == id).ExecuteDeleteAsync();
    await db.PostLikes.Where(l => l.PostId == id).ExecuteDeleteAsync();
    await db.PostImages.Where(im => im.PostId == id).ExecuteDeleteAsync();
    await db.Notifications.Where(n => n.PostId == id).ExecuteDeleteAsync();
    db.Posts.Remove(post);
    await db.SaveChangesAsync();
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

// ---- 饭圈互动通知：列表 / 未读数 / 标记已读 / 开屏触达 ----
app.MapGet("/api/notifications", async (NotificationService ns, ClaimsPrincipal u, string? filter, int page = 1, int pageSize = 30) =>
    Results.Ok(await ns.ListAsync(Uid(u), filter ?? "all", page < 1 ? 1 : page, Math.Clamp(pageSize, 1, 50)))).RequireAuthorization();

app.MapGet("/api/notifications/unread-count", async (NotificationService ns, ClaimsPrincipal u) =>
    Results.Ok(new { count = await ns.UnreadCountAsync(Uid(u)) })).RequireAuthorization();

// 开屏拉「最近一条未读评论」，前端据此弹窗触达（避免无后台推送时漏看）
app.MapGet("/api/notifications/latest-unread", async (NotificationService ns, ClaimsPrincipal u) =>
    Results.Ok(new { notif = await ns.LatestUnreadCommentAsync(Uid(u)) })).RequireAuthorization();

app.MapPost("/api/notifications/read-all", async (NotificationService ns, ClaimsPrincipal u) =>
{
    await ns.MarkAllReadAsync(Uid(u));
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

app.MapPost("/api/notifications/{id:long}/read", async (NotificationService ns, ClaimsPrincipal u, long id) =>
{
    await ns.MarkReadAsync(Uid(u), id);
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

// ---- 身体状态 · 可穿戴生物指标（P1）----
static DateOnly BjToday() => DateOnly.FromDateTime(DateTime.UtcNow.AddHours(8));
app.MapPost("/api/biometrics/sync", async (BiometricService bio, ClaimsPrincipal u, BiometricSyncRequest req) =>
{
    await bio.SyncAsync(Uid(u), req.Days ?? new());
    return Results.Ok(await bio.StatusAsync(Uid(u), BjToday()));
}).RequireAuthorization();

// 答题式主观录入（无手表用户的唯一入口）：一次提交一天，随后立即返回重算后的状态
app.MapPost("/api/biometrics/manual", async (BiometricService bio, ClaimsPrincipal u, BiometricManualInput req) =>
{
    await bio.SubmitManualAsync(Uid(u), req);
    return Results.Ok(await bio.StatusAsync(Uid(u), BjToday()));
}).RequireAuthorization();

app.MapGet("/api/biometrics/status", async (BiometricService bio, ClaimsPrincipal u, string? date) =>
{
    var d = date != null && DateOnly.TryParse(date, out var dd) ? dd : BjToday();
    return Results.Ok(await bio.StatusAsync(Uid(u), d));
}).RequireAuthorization();

// 发布饭圈后「同步到今日打卡」：以帖子为一条今日记录，带上帖子的系统与评分
app.MapPost("/api/circle/posts/{id}/save-to-today", async (AppDbContext db, SummaryService svc, ClaimsPrincipal u, string id, SaveToTodayRequest req) =>
{
    var uid = Uid(u);
    if (string.IsNullOrEmpty(uid)) return Results.Unauthorized();
    var post = await db.Posts.AsNoTracking().FirstOrDefaultAsync(p => p.Id == id);
    if (post is null) return Results.NotFound();
    // 同一天同一帖只同步一次，避免重复点亮
    var exists = await db.Logs.AnyAsync(l => l.UserId == uid && l.Date == req.Date && l.FoodId == $"post:{id}");
    if (!exists)
    {
        db.Logs.Add(new DailyLog
        {
            UserId = uid, FoodId = $"post:{post.Id}",
            Name = string.IsNullOrWhiteSpace(post.FoodName) ? "饭圈美食" : post.FoodName,
            Date = req.Date, Time = req.Time, Meal = req.Meal,
            SystemsJson = post.SystemsJson, Source = "circle", Score = post.Health,
        });
        await db.SaveChangesAsync();
    }
    return Results.Ok(new { coverageCount = svc.Day(uid, req.Date).CoverageCount });
}).RequireAuthorization();

// ================= 后台管理（管理员）=================
app.MapPost("/api/admin/login", (AuthService auth, AdminLoginRequest req) =>
{
    var token = auth.AdminLogin(req.Username, req.Password);
    return token is null
        ? Results.Json(new { error = new { code = "bad_cred", message = "账号或密码错误" } }, statusCode: 401)
        : Results.Ok(new AdminLoginResult(token, req.Username));
});

app.MapGet("/api/admin/users", async (AdminService svc, ClaimsPrincipal u) =>
    IsAdmin(u) ? Results.Ok(await svc.UsersAsync()) : Results.Forbid())
    .RequireAuthorization();

// 管理员删除某用户及其全部数据
app.MapDelete("/api/admin/users/{id}", async (AppDbContext db, ClaimsPrincipal u, string id) =>
{
    if (!IsAdmin(u)) return Results.Forbid();
    var user = await db.Users.FirstOrDefaultAsync(x => x.Id == id);
    if (user is null) return Results.NotFound();
    await db.Logs.Where(x => x.UserId == id).ExecuteDeleteAsync();
    await db.Profiles.Where(x => x.UserId == id).ExecuteDeleteAsync();
    await db.RiskResults.Where(x => x.UserId == id).ExecuteDeleteAsync();
    await db.Avatars.Where(x => x.UserId == id).ExecuteDeleteAsync();
    if (!string.IsNullOrEmpty(user.Phone))
        await db.Otps.Where(x => x.Phone == user.Phone).ExecuteDeleteAsync();
    db.Users.Remove(user);
    await db.SaveChangesAsync();
    return Results.Ok(new { ok = true });
}).RequireAuthorization();

app.MapGet("/", () => Results.Redirect("/admin/"));

app.Run();

// ---------- 为新游客铺今天 + 本周几条记录，让首屏/洞察不空 ----------
static void SeedSampleData(FoodStore store, AppDbContext db, string userId)
{
    string? IdByName(string cn) => store.Foods.FirstOrDefault(f => f.NameCn == cn)?.Id;
    var today = DateOnly.FromDateTime(DateTime.Today);
    void Add(string cn, DateOnly date, string time, string meal)
    {
        if (IdByName(cn) is { } id)
            db.Logs.Add(new DailyLog { UserId = userId, FoodId = id, Date = date, Time = time, Meal = meal });
    }
    Add("绿茶", today, "08:20", "早餐");
    Add("大豆", today, "08:25", "早餐");
    Add("西蓝花", today, "12:40", "午餐");
    for (int i = 1; i <= 6; i++)
    {
        var d = today.AddDays(-i);
        Add("绿茶", d, "09:00", "早餐");
        if (i % 2 == 0) Add("蓝莓", d, "15:00", "加餐");
        if (i % 3 != 0) Add("西蓝花", d, "12:00", "午餐");
    }
}
