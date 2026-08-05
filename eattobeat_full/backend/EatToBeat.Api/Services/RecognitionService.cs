using System.Text;
using System.Text.Json;
using EatToBeat.Api.Data;
using EatToBeat.Api.Dtos;
using EatToBeat.Api.Models;

namespace EatToBeat.Api.Services;

/// <summary>
/// 食物图像识别。两条流水线：
///  1) 百度（看图出名字）+ 文本大模型（把名字语义映射到 202 清单，如 DeepSeek）——推荐，最稳。
///  2) 多模态大模型直接看图选清单（Vision 配了 key 时优先，如 qwen-vl）。
/// 都没配 Llm 时退回关键词匹配。密钥都在 appsettings，provider 可换。
/// </summary>
public class RecognitionService
{
    private readonly IHttpClientFactory _http;
    private readonly IConfiguration _cfg;
    private readonly FoodStore _store;
    private readonly ILogger<RecognitionService> _log;

    private string? _baiduToken;
    private DateTime _baiduTokenExp = DateTime.MinValue;

    public RecognitionService(IHttpClientFactory http, IConfiguration cfg, FoodStore store, ILogger<RecognitionService> log)
    { _http = http; _cfg = cfg; _store = store; _log = log; }

    private bool VisionConfigured => !string.IsNullOrWhiteSpace(_cfg["Vision:ApiKey"]);
    private bool LlmConfigured => !string.IsNullOrWhiteSpace(_cfg["Llm:ApiKey"]);
    private bool BaiduConfigured =>
        !string.IsNullOrWhiteSpace(_cfg["Baidu:ApiKey"]) && !string.IsNullOrWhiteSpace(_cfg["Baidu:SecretKey"]);

    public bool Configured => VisionConfigured || BaiduConfigured;

    private bool GlmConfigured => !string.IsNullOrWhiteSpace(_cfg["Glm:ApiKey"]);

    // 文本任务（营养分析/起名/简介）：优先 DeepSeek(Llm)，否则退回 Glm 文本模型。
    private bool TextConfigured => LlmConfigured || GlmConfigured;
    private (string? baseUrl, string? key, string model) TextEndpoint() =>
        LlmConfigured
            ? (_cfg["Llm:BaseUrl"], _cfg["Llm:ApiKey"], _cfg["Llm:Model"] ?? "deepseek-chat")
            : (_cfg["Glm:BaseUrl"], _cfg["Glm:ApiKey"], _cfg["Glm:Model"] ?? "glm-4.6v");
    private Task<string> ChatTextAsync(object[] messages, int timeoutSeconds = 40)
    { var (b, k, m) = TextEndpoint(); return ChatAsync(b, k, m, messages, timeoutSeconds); }

    /// <summary>库外食物：用 GLM 文本模型生成简介 + 对应防御系统。未配置或失败时返回兜底文案。</summary>
    public async Task<AiFoodInfo> FoodInfoAsync(string name)
    {
        name = (name ?? "").Trim();
        if (string.IsNullOrEmpty(name)) return new AiFoodInfo("", "未提供食物名。", new(), false);
        if (!TextConfigured)
            return new AiFoodInfo(name, "这是食物库以外的食物，暂无收录资料。配置文本大模型后这里会显示 AI 介绍。", new(), false);
        var prompt =
            "你是营养健康助手。用中文简要介绍食物「" + name + "」，" +
            "重点说明它对人体五大健康防御系统——血管生成(angiogenesis)、细胞再生(regeneration)、" +
            "肠道菌群(microbiome)、DNA保护(dna)、免疫(immunity)——中的哪些有帮助以及简要原因。" +
            "控制在 120 字以内。严格只输出 JSON：" +
            "{\"intro\":\"介绍文字\",\"systems\":[\"angiogenesis\"]}，" +
            "systems 只能取 angiogenesis/regeneration/microbiome/dna/immunity，不相关就留空数组，不要任何多余文字。";
        try
        {
            var content = await ChatTextAsync(
                new object[] { new { role = "user", content = prompt } });
            return ParseFoodInfo(name, content);
        }
        catch (Exception e)
        {
            _log.LogWarning(e, "GLM 食物简介调用失败");
            return new AiFoodInfo(name, "AI 介绍暂时不可用，请稍后再试。", new(), false);
        }
    }

    // ============ AI 营养顾问 · 对话 ============
    // 医疗红线触发词：涉及诊断/治疗/用药/具体疾病与症状时，绝不接医疗话题，只给饮食角度。
    private static readonly string[] MedicalTriggers =
    {
        "诊断", "确诊", "治疗", "治好", "能治", "怎么治", "根治", "吃药", "用药", "药物", "处方",
        "开药", "打针", "手术", "化疗", "放疗", "住院", "病历", "化验", "检查结果", "指标超标",
        "癌", "肿瘤", "糖尿病", "高血压", "冠心病", "心梗", "脑梗", "中风", "尿毒症", "肝硬化",
        "甲亢", "甲减", "红斑狼疮", "痛风发作", "抑郁症", "确诊", "阳性", "转氨酶", "肌酐",
        "发烧", "高烧", "呕吐", "腹泻不止", "便血", "咳血", "胸痛", "剧痛", "昏迷", "晕倒",
        "怀孕能不能", "孕妇能不能", "宝宝能不能吃药", "剂量", "副作用",
    };

    private static bool IsMedical(string msg)
    {
        var m = msg ?? "";
        return MedicalTriggers.Any(t => m.Contains(t));
    }

    private const string MedicalRefusal =
        "这个我帮不上——我只是你的饮食顾问，不看病、不做诊断、也不给用药或治疗建议。" +
        "如果身体不舒服或有指标异常，最靠谱的是去医院找医生。\n\n" +
        "不过在「怎么吃」这件事上我在行：比如想多补点抗炎、控糖的食物，或者哪一餐该加点什么，都可以问我。";

    /// <summary>
    /// 营养顾问对话：只做饮食教育与加法建议；命中医疗红线直接返回安全回应（不调用大模型）。
    /// facts 是「洞察内核」给的确定性事实块，模型只能据此措辞，不得自行编造数字或下健康判断。
    /// </summary>
    public async Task<AdvisorReply> AdvisorChatAsync(string userMessage, string facts, List<AdvisorTurn>? history, string? lang = null)
    {
        bool en = string.Equals(lang, "en", StringComparison.OrdinalIgnoreCase);
        var chips = en ? DefaultChipsEn : DefaultChips;
        userMessage = (userMessage ?? "").Trim();
        if (string.IsNullOrEmpty(userMessage))
            return new AdvisorReply(en
                ? "What would you like to chat about? I can help with what to eat and which foods to add."
                : "你想聊点什么？关于怎么吃、补哪类食物，我都可以帮你看看。", false, chips);

        if (IsMedical(userMessage))
            return new AdvisorReply(en ? MedicalRefusalEn : MedicalRefusal, true, chips);

        if (!TextConfigured)
            return new AdvisorReply(en
                ? "The advisor is offline (no text model configured). Check the insights above — they're computed from your logs."
                : "顾问暂时离线（未配置文本大模型）。你可以先看看上面的洞察，那些结论都是根据你的记录算出来的。",
                false, chips);

        var sys = en
            ? ("You are the AI nutrition advisor inside a diet-tracking app. Talk like a knowledgeable, friendly buddy — short and casual.\n" +
               "[HARD RULES]\n" +
               "1) Diet only: what/how to eat, which foods to add, what to add to a meal. Never diagnose, predict illness, or give treatment/medication advice.\n" +
               "2) Additions only: suggest 'add one more X'; never blame, never create anxiety, never label the body.\n" +
               "3) Describe eating behavior/tendencies, don't draw health conclusions. Only use numbers from [USER DATA]; never invent numbers.\n" +
               "4) If asked about illness/symptoms/meds/diagnosis, politely say you only cover diet, suggest seeing a doctor, then steer back to eating.\n" +
               "5) Keep replies under ~70 words, at most 1-2 concrete tips. Reply in English.\n" +
               "6) Wrap key food names and conclusion words in **double asterisks** (Markdown bold), e.g. **oats**, **fiber is low**.\n\n" +
               "[USER DATA (this week's insights, rule-computed, safe to cite)]\n" + facts)
            : ("你是「吃了么」App 里的 AI 营养顾问，说话像个懂行又亲切的朋友，简短口语、不啰嗦。\n" +
               "【硬规则，必须遵守】\n" +
               "1) 只谈饮食：怎么吃、补哪类食物、某餐加点什么。绝不诊断疾病、不预测病情、不给治疗或用药建议。\n" +
               "2) 只做加法：多建议「加一样什么」，不指责、不制造焦虑、不给身体贴标签（如别说『你太胖/不健康』）。\n" +
               "3) 只描述饮食行为与倾向，不下健康结论。涉及具体数字时，只能用【用户数据】里给的，不许自己编造或推算新数字。\n" +
               "4) 一旦对方在问病情、症状、吃药、诊断，你要礼貌说明自己只管饮食、建议就医，然后把话题引回怎么吃。\n" +
               "5) 回答控制在 120 字以内，最多给 1~2 条具体可执行的小建议。\n" +
               "6) 关键食物名、结论词用 **双星号** 标出（Markdown 加粗），例如 **燕麦**、**膳食纤维偏低**。\n\n" +
               "【用户数据（本周洞察，均由规则算出，可直接引用）】\n" + facts);

        var msgs = new List<object> { new { role = "system", content = sys } };
        if (history != null)
            foreach (var h in history.TakeLast(6))
                msgs.Add(new { role = h.Role == "assistant" ? "assistant" : "user", content = h.Text });
        msgs.Add(new { role = "user", content = userMessage });

        try
        {
            var content = await ChatTextAsync(msgs.ToArray(), timeoutSeconds: 30);
            var text = (content ?? "").Trim();
            if (string.IsNullOrEmpty(text))
                return new AdvisorReply(en ? "Didn't quite catch that — mind rephrasing?" : "这个我一下没想好，换个问法再问我一次？", false, chips);
            // 兜底再过一道：模型万一跑偏谈了治疗，替换为安全回应。
            if (IsMedical(text) && (text.Contains("建议你吃") && (text.Contains("药") || text.Contains("治"))))
                return new AdvisorReply(en ? MedicalRefusalEn : MedicalRefusal, true, chips);
            return new AdvisorReply(text, false, chips,
                en ? "Basis: your last 30-day trend" : "依据：近 30 天趋势");
        }
        catch (Exception e)
        {
            _log.LogWarning(e, "营养顾问对话失败");
            return new AdvisorReply(en ? "The advisor is busy — try again in a moment." : "顾问有点忙，稍等再问我一次吧。", false, chips);
        }
    }

    private static readonly List<string> DefaultChips = new()
    { "我这周吃得怎么样？", "哪一餐该加点什么？", "怎么多补点抗炎食物？" };
    private static readonly List<string> DefaultChipsEn = new()
    { "How did I eat this week?", "What should I add to a meal?", "How to add more anti-inflammatory foods?" };
    private const string MedicalRefusalEn =
        "I can't help with that — I'm just your diet advisor, not a doctor. I don't diagnose, treat, or give medication advice. " +
        "If something feels off or a lab value looks abnormal, please see a doctor.\n\n" +
        "But when it comes to how to eat, I'm all in — ask me about adding anti-inflammatory or low-GI foods, or what to put on a meal.";

    private AiFoodInfo ParseFoodInfo(string name, string content)
    {
        try
        {
            var s = content.Trim();
            var i = s.IndexOf('{'); var j = s.LastIndexOf('}');
            if (i >= 0 && j > i)
            {
                using var doc = JsonDocument.Parse(s.Substring(i, j - i + 1));
                var root = doc.RootElement;
                var intro = root.TryGetProperty("intro", out var it) ? it.GetString() ?? "" : "";
                var systems = new List<DefenseSystem>();
                if (root.TryGetProperty("systems", out var sy) && sy.ValueKind == JsonValueKind.Array)
                    foreach (var el in sy.EnumerateArray())
                        if (Enum.TryParse<DefenseSystem>(el.GetString(), true, out var ds) && !systems.Contains(ds))
                            systems.Add(ds);
                if (!string.IsNullOrWhiteSpace(intro))
                    return new AiFoodInfo(name, intro.Trim(), systems, true);
            }
            if (!string.IsNullOrWhiteSpace(s)) return new AiFoodInfo(name, s, new(), true);
        }
        catch (Exception e) { _log.LogWarning(e, "解析 GLM 简介失败"); }
        return new AiFoodInfo(name, "AI 介绍解析失败。", new(), false);
    }

    // ============ 饭圈：判图是不是食物 / AI 评分 / 随机起名 ============

    private bool AnyVisionConfigured => GlmConfigured || VisionConfigured;
    // 判图是不是食物只是一次 yes/no，用轻量快模型（glm-4v-flash）即可，不必用重的 glm-4.6v。
    private (string? baseUrl, string? key, string model) VerifyEndpoint() =>
        GlmConfigured
            ? (_cfg["Glm:BaseUrl"], _cfg["Glm:ApiKey"], _cfg["Glm:VerifyModel"] ?? "glm-4v-flash")
            : (_cfg["Vision:BaseUrl"], _cfg["Vision:ApiKey"], "glm-4v-flash");

    /// <summary>严格判断图片是否为可食用的食物/菜肴/饮品。无 AI 或调用失败时放行。</summary>
    public async Task<bool> VerifyFoodAsync(byte[] image)
    {
        if (!AnyVisionConfigured) return true;
        var (baseUrl, key, model) = VerifyEndpoint();
        try
        {
            var b64 = Convert.ToBase64String(image);
            var content = await ChatAsync(baseUrl, key, model, new object[] { new { role = "user", content = new object[] {
                new { type = "text", text = "严格判断：这张图片的主体是否是可食用的食物、菜肴或饮品？只回答 yes 或 no，不要任何其他文字。" },
                new { type = "image_url", image_url = new { url = $"data:image/jpeg;base64,{b64}" } },
            }}});
            var t = content.Trim().ToLowerInvariant();
            if (t.StartsWith("no") || t.Contains("不是") || t.Contains("否")) return false;
            return true;
        }
        catch (Exception e) { _log.LogWarning(e, "饭圈判图失败，放行"); return true; }
    }

    /// <summary>给一道菜做 AI 营养评分。无 AI 时按覆盖系统数兜底。</summary>
    public async Task<AiDishScore> ScoreDishAsync(string name, List<DefenseSystem> systems)
    {
        if (!TextConfigured) return FallbackScore(systems);
        var sys = systems.Count == 0 ? "未知" : string.Join("、", systems.Select(SysCn));
        var prompt =
            "你是循证营养评估助手。给菜肴「" + name + "」打分（主要强化的防御系统：" + sys + "）。" +
            "严格只输出 JSON：{\"health\":0-100整数,\"antiInflam\":0-100整数,\"antiOxidant\":0-100整数," +
            "\"fiber\":\"高/中/低\",\"glycemic\":\"低/中/高\",\"grade\":\"优秀/良好/一般\",\"why\":\"40字内中文解读\"}，不要任何多余文字。";
        try
        {
            var content = await ChatTextAsync(
                new object[] { new { role = "user", content = prompt } });
            return ParseScore(content, systems);
        }
        catch (Exception e) { _log.LogWarning(e, "饭圈 AI 评分失败"); return FallbackScore(systems); }
    }

    /// <summary>为库外食材从现有图标集里挑一个外形/类别最接近的键；无 AI 或无匹配返回空串。</summary>
    public async Task<string> SuggestIconKeyAsync(string name, List<string> keys)
    {
        name = (name ?? "").Trim();
        if (!TextConfigured || name.Length == 0 || keys is null || keys.Count == 0) return "";
        var list = string.Join(", ", keys);
        var prompt =
            "下面是一组食物图标的类别标识（英文）：" + list + "。\n" +
            "为食物「" + name + "」挑选**外形或类别最接近**的一个图标标识。" +
            "只输出这一个英文标识本身，必须是上面列表里的原词，不要解释、不要标点。";
        try
        {
            // 图标匹配是交互式操作，超时要短，失败就让前端回退兜底图标
            var content = await ChatTextAsync(new object[] { new { role = "user", content = prompt } }, timeoutSeconds: 12);
            var token = content.Trim().ToLowerInvariant()
                .Split(new[] { ' ', '\n', '\r', '\t', ',', '，', '"', '"', '.', '。', '`' },
                    StringSplitOptions.RemoveEmptyEntries)
                .FirstOrDefault() ?? "";
            return keys.Contains(token) ? token : "";
        }
        catch (Exception e) { _log.LogWarning(e, "AI 选图标失败（回退兜底图标）"); return ""; }
    }

    /// <summary>判断名字是否可食用食物/食材（用免费的 glm-4v-flash 文本判断）。
    /// true=是；false=不是；null=无法判断/未配置/超时（前端放行）。</summary>
    public async Task<bool?> IsFoodNameAsync(string name)
    {
        name = (name ?? "").Trim();
        if (name.Length == 0) return false;
        // 优先用 GLM 免费快模型；否则退回其它文本模型；都没配则放行
        string? baseUrl, key; string model;
        if (GlmConfigured) { baseUrl = _cfg["Glm:BaseUrl"]; key = _cfg["Glm:ApiKey"]; model = _cfg["Glm:VerifyModel"] ?? "glm-4v-flash"; }
        else if (VisionConfigured) { baseUrl = _cfg["Vision:BaseUrl"]; key = _cfg["Vision:ApiKey"]; model = "glm-4v-flash"; }
        else if (LlmConfigured) { var (b, k, m) = TextEndpoint(); baseUrl = b; key = k; model = m; }
        else return null;
        try
        {
            var content = await ChatAsync(baseUrl, key, model, new object[] { new { role = "user", content =
                "判断「" + name + "」是不是一种可食用的食物、食材、饮品或调味料。只回答 yes 或 no，不要其它内容。" } },
                timeoutSeconds: 8);
            var t = content.Trim().ToLowerInvariant();
            if (t.StartsWith("no") || t.Contains("不是")) return false;
            if (t.StartsWith("yes") || t.Contains("是")) return true;
            return null;
        }
        catch (Exception e) { _log.LogWarning(e, "AI 判断是否食材失败（放行）"); return null; }
    }

    /// <summary>AI 随机起一个中文用户名；无 AI 或失败时本地兜底。</summary>
    public async Task<string> SuggestUsernameAsync()
    {
        if (TextConfigured)
        {
            try
            {
                var content = await ChatTextAsync(
                    new object[] { new { role = "user", content =
                        "给一个健康饮食 App 随机起一个有趣、积极向上、2 到 6 个汉字的中文用户名。只输出名字本身，不要标点、引号或任何解释。" } });
                var nm = content.Trim().Trim('"', '「', '」', '　', ' ', '\n', '\r');
                if (nm.Length is >= 1 and <= 12 && !nm.Contains(' ')) return nm;
            }
            catch (Exception e) { _log.LogWarning(e, "AI 起名失败"); }
        }
        return FallbackName();
    }

    /// <summary>发帖时调用一次：逐成分分析这道菜，返回每项依据（点名食材+成分）。失败/未配置返回 null。</summary>
    public async Task<AiNutrition?> AnalyzeDishAsync(string dishName, List<string> ingredientNames)
    {
        if (!TextConfigured) return null;
        var ings = ingredientNames.Count > 0 ? string.Join("、", ingredientNames) : dishName;
        var prompt =
            "你是循证营养分析助手。分析菜肴「" + dishName + "」（食材：" + ings + "）。" +
            "为每一项打分并给依据，依据必须点名具体食材及其活性成分（例：蓝莓的花青素、燕麦的β-葡聚糖、三文鱼的ω-3）。" +
            "严格只输出 JSON：{" +
            "\"antiInflam\":{\"score\":0到100整数,\"why\":\"40字内中文依据\"}," +
            "\"antiOxidant\":{\"score\":0到100整数,\"why\":\"40字内中文依据\"}," +
            "\"fiber\":{\"level\":\"高/中/低\",\"why\":\"40字内中文依据\"}," +
            "\"glycemic\":{\"level\":\"低/中/高\",\"why\":\"40字内中文依据\"}," +
            "\"ingredients\":[\"食材1\",\"食材2\"]}，每个 why 都要含具体食材与成分，不要任何多余文字。";
        try
        {
            var content = await ChatTextAsync(
                new object[] { new { role = "user", content = prompt } });
            return ParseAiNutrition(content);
        }
        catch (Exception e) { _log.LogWarning(e, "AI 营养分析失败"); return null; }
    }

    private AiNutrition? ParseAiNutrition(string content)
    {
        try
        {
            var s = content.Trim();
            var i = s.IndexOf('{'); var j = s.LastIndexOf('}');
            if (i < 0 || j <= i) return null;
            using var doc = JsonDocument.Parse(s.Substring(i, j - i + 1));
            var r = doc.RootElement;

            AiMetric M(string key)
            {
                if (r.TryGetProperty(key, out var m))
                {
                    var sc = m.TryGetProperty("score", out var v) && v.TryGetInt32(out var n) ? Math.Clamp(n, 0, 100) : 70;
                    var wy = m.TryGetProperty("why", out var w) ? (w.GetString() ?? "").Trim() : "";
                    return new AiMetric(sc, wy);
                }
                return new AiMetric(70, "");
            }
            (string, string) Lvl(string key, string[] allow, string dft)
            {
                if (r.TryGetProperty(key, out var m))
                {
                    var lv = m.TryGetProperty("level", out var v) ? (v.GetString() ?? dft).Trim() : dft;
                    if (!allow.Contains(lv)) lv = dft;
                    var wy = m.TryGetProperty("why", out var w) ? (w.GetString() ?? "").Trim() : "";
                    return (lv, wy);
                }
                return (dft, "");
            }
            var (fl, fw) = Lvl("fiber", new[] { "高", "中", "低" }, "中");
            var (gl, gw) = Lvl("glycemic", new[] { "低", "中", "高" }, "中");
            var ings = new List<string>();
            if (r.TryGetProperty("ingredients", out var ia) && ia.ValueKind == JsonValueKind.Array)
                foreach (var el in ia.EnumerateArray()) { var t = el.GetString(); if (!string.IsNullOrWhiteSpace(t)) ings.Add(t!.Trim()); }

            var inflam = M("antiInflam"); var oxid = M("antiOxidant");
            if (string.IsNullOrWhiteSpace(inflam.Why) && string.IsNullOrWhiteSpace(oxid.Why)) return null; // 没拿到依据，判失败
            return new AiNutrition(inflam, oxid, fl, fw, gl, gw, ings);
        }
        catch (Exception e) { _log.LogWarning(e, "解析 AI 营养分析失败"); return null; }
    }

    private static string SysCn(DefenseSystem s) => s switch
    {
        DefenseSystem.angiogenesis => "血管生成",
        DefenseSystem.regeneration => "细胞再生",
        DefenseSystem.microbiome => "肠道菌群",
        DefenseSystem.dna => "DNA 保护",
        DefenseSystem.immunity => "免疫",
        _ => s.ToString(),
    };

    private AiDishScore ParseScore(string content, List<DefenseSystem> systems)
    {
        try
        {
            var s = content.Trim();
            var i = s.IndexOf('{'); var j = s.LastIndexOf('}');
            if (i >= 0 && j > i)
            {
                using var doc = JsonDocument.Parse(s.Substring(i, j - i + 1));
                var r = doc.RootElement;
                int GetI(string k, int d) => r.TryGetProperty(k, out var v) && v.TryGetInt32(out var n) ? Math.Clamp(n, 0, 100) : d;
                string GetS(string k, string d) => r.TryGetProperty(k, out var v) ? (v.GetString() ?? d) : d;
                return new AiDishScore(
                    GetI("health", 80), GetI("antiInflam", 75), GetI("antiOxidant", 75),
                    GetS("fiber", "中"), GetS("glycemic", "中"), GetS("grade", "良好"),
                    GetS("why", "").Trim());
            }
        }
        catch (Exception e) { _log.LogWarning(e, "解析评分失败"); }
        return FallbackScore(systems);
    }

    private static AiDishScore FallbackScore(List<DefenseSystem> systems)
    {
        var n = systems.Count;
        var health = Math.Clamp(64 + n * 7, 60, 96);
        return new AiDishScore(health, Math.Clamp(health - 4, 0, 100), Math.Clamp(health - 7, 0, 100),
            n >= 3 ? "高" : "中", n >= 3 ? "低" : "中", health >= 90 ? "优秀" : health >= 78 ? "良好" : "一般",
            "覆盖 " + n + " 个防御系统的均衡一餐。");
    }

    private static readonly string[] _adj = { "元气", "清新", "暖心", "活力", "轻盈", "鲜活", "知足", "悠然", "丰盛", "自在", "向阳", "莓好" };
    private static readonly string[] _noun = { "小厨", "食客", "胃口", "餐桌", "莓莓", "燕麦人", "菜篮子", "汤勺", "果实", "番茄", "豆苗", "时蔬" };
    private static string FallbackName()
    {
        var a = _adj[Random.Shared.Next(_adj.Length)];
        var b = _noun[Random.Shared.Next(_noun.Length)];
        return a + b;
    }

    public async Task<List<RecognitionCandidate>> RecognizeAsync(byte[] image)
    {
        // 视觉模型：识别 + 由模型自己判断每种是否在清单里、对应哪一项（一次调用）
        if (VisionConfigured) return await RecognizeViaVisionAsync(image);

        // 无视觉模型时：百度看图出名字 →（可选）文本大模型映射到清单
        if (BaiduConfigured)
        {
            var names = await BaiduNamesAsync(image);
            if (names.Count == 0) return new();
            if (LlmConfigured) return await MatchNamesViaLlmAsync(names);
            return ToCandidates(names);
        }
        throw new InvalidOperationException("未配置识别服务（Vision:ApiKey 或 Baidu:*）");
    }

    // ---------- 多模态模型：识别 + 自行判断是否在清单里、对应哪一项 ----------
    private async Task<List<RecognitionCandidate>> RecognizeViaVisionAsync(byte[] image)
    {
        var catalog = _store.Foods.Select(f => f.NameCn).ToList();
        var prompt =
            "你是食物识别助手。先识别这张图片里出现的所有食物（用中文常见名），" +
            "再判断每一种**是否能对应到下面【食物清单】里的某一项**：" +
            "同义词、不同写法（如“西兰花”=“西蓝花”）、同一食物的不同品种或部位、以及同一大类（如各种甘蓝、各种莓、各种瓜、各种菇）都算能对应，" +
            "归并到清单里最接近的那一项；只有完全不相关时 match 才为 null。\n" +
            "严格只输出 JSON 数组，每个识别到的食物一个元素：" +
            "{\"name\":\"你识别到的食物名\",\"match\":\"清单中对应的原词，没有则为 null\",\"score\":0到1}，不要多余文字。\n" +
            "【食物清单】" + string.Join("、", catalog);
        var b64 = Convert.ToBase64String(image);
        var content = await ChatAsync(
            _cfg["Vision:BaseUrl"], _cfg["Vision:ApiKey"], _cfg["Vision:Model"] ?? "glm-4v-flash",
            new object[] { new { role = "user", content = new object[] {
                new { type = "text", text = prompt },
                new { type = "image_url", image_url = new { url = $"data:image/jpeg;base64,{b64}" } },
            }}});
        return ParseRecognition(content);
    }

    /// 解析 [{name, match, score}]：match 命中清单则为库内，否则库外（仍可记录）
    private List<RecognitionCandidate> ParseRecognition(string content)
    {
        var list = new List<RecognitionCandidate>();
        try
        {
            var s = content.Trim();
            var i = s.IndexOf('['); var j = s.LastIndexOf(']');
            if (i < 0 || j <= i) return list;
            using var doc = JsonDocument.Parse(s[i..(j + 1)]);
            foreach (var el in doc.RootElement.EnumerateArray())
            {
                var name = el.TryGetProperty("name", out var n) ? n.GetString() ?? "" : "";
                string? match = el.TryGetProperty("match", out var m) && m.ValueKind == JsonValueKind.String
                    ? m.GetString() : null;
                double score = 0;
                if (el.TryGetProperty("score", out var sc))
                    score = sc.ValueKind == JsonValueKind.Number ? sc.GetDouble()
                          : double.TryParse(sc.GetString(), out var d) ? d : 0;
                if (string.IsNullOrWhiteSpace(name)) continue;
                var f = string.IsNullOrWhiteSpace(match) ? null : _store.FindByName(match!);
                list.Add(new RecognitionCandidate(name, Math.Round(score, 3), f?.Id, f?.NameCn));
            }
        }
        catch (Exception e) { _log.LogWarning(e, "解析识别输出失败：{Content}", content); }
        return list.OrderByDescending(c => c.FoodId != null).ThenByDescending(c => c.Score).ToList();
    }

    // ---------- 百度：看图出名字 ----------
    private async Task<List<(string name, double score)>> BaiduNamesAsync(byte[] image)
    {
        var token = await GetBaiduTokenAsync();
        var b64 = Convert.ToBase64String(image);
        var raw = new List<(string name, double score)>();
        raw.AddRange(await BaiduClassifyAsync(
            $"https://aip.baidubce.com/rest/2.0/image-classify/v1/classify/ingredient?access_token={token}", b64, "score"));
        raw.AddRange(await BaiduClassifyAsync(
            $"https://aip.baidubce.com/rest/2.0/image-classify/v2/dish?access_token={token}", b64, "probability"));

        return raw
            .Where(r => r.name != "非果蔬食材" && r.name != "非菜" && r.score >= 0.02)
            .GroupBy(r => r.name).Select(g => g.OrderByDescending(x => x.score).First())
            .OrderByDescending(r => r.score).Take(10).ToList();
    }

    // ---------- 文本大模型：把百度名字映射到我们的清单 ----------
    private async Task<List<RecognitionCandidate>> MatchNamesViaLlmAsync(List<(string name, double score)> names)
    {
        var catalog = _store.Foods.Select(f => f.NameCn).ToList();
        var detected = string.Join("、", names.Select(n => n.name));
        var prompt =
            "图像识别从一张食物照片里识别出这些名称（按可能性从高到低）：\n" + detected + "\n\n" +
            "请把它们映射到下面【食物清单】里**最接近**的食物，规则：\n" +
            "1) 字形/写法差异视为同一种，如“西兰花”=“西蓝花”、“圣女果”=“小番茄”；\n" +
            "2) 品种/部位归并到大类，如“国光苹果/蛇果”→“苹果”、“西兰花”→清单里的西蓝花相关项；\n" +
            "3) 没有完全相同的，就归并到**同一类最接近**的那项，如“紫甘蓝/紫包菜”→“羽衣甘蓝”（同为甘蓝类）；\n" +
            "4) 只有当清单里确实没有任何相关/同类食物时才舍弃。\n" +
            "按可能性从高到低，最多5个。严格只输出 JSON 数组，元素 {\"name\":\"清单中的原词\",\"score\":0到1}，不要多余文字。\n" +
            "【食物清单】" + string.Join("、", catalog);

        var content = await ChatAsync(
            _cfg["Llm:BaseUrl"], _cfg["Llm:ApiKey"], _cfg["Llm:Model"] ?? "deepseek-chat",
            new object[] { new { role = "user", content = prompt } });

        return ToCandidates(ParseNameScore(content));
    }

    // ---------- 通用 OpenAI 兼容 chat 调用 ----------
    private async Task<string> ChatAsync(string? baseUrl, string? key, string model, object[] messages, int timeoutSeconds = 40)
    {
        var url = (baseUrl ?? "").TrimEnd('/') + "/chat/completions";
        // 智谱 GLM 系列默认开启「思考链」，返回很慢；我们只要结构化结果，显式关闭大幅提速。
        var isGlm = (baseUrl ?? "").Contains("bigmodel", StringComparison.OrdinalIgnoreCase);
        object payload = isGlm
            ? new { model, temperature = 0, thinking = new { type = "disabled" }, messages }
            : new { model, temperature = 0, messages };
        var client = _http.CreateClient();
        client.Timeout = TimeSpan.FromSeconds(timeoutSeconds);
        var req = new HttpRequestMessage(HttpMethod.Post, url)
        {
            Content = new StringContent(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json")
        };
        req.Headers.Add("Authorization", $"Bearer {key}");
        var resp = await client.SendAsync(req);
        var json = await resp.Content.ReadAsStringAsync();
        if (!resp.IsSuccessStatusCode)
        {
            _log.LogWarning("大模型调用失败 {Code}: {Json}", (int)resp.StatusCode, json);
            throw new InvalidOperationException($"大模型返回 {(int)resp.StatusCode}");
        }
        using var doc = JsonDocument.Parse(json);
        return doc.RootElement.GetProperty("choices")[0].GetProperty("message").GetProperty("content").GetString() ?? "[]";
    }

    private List<RecognitionCandidate> ToCandidates(List<(string name, double score)> items)
    {
        var list = new List<RecognitionCandidate>();
        foreach (var (name, score) in items)
        {
            var f = _store.FindByName(name);
            list.Add(new RecognitionCandidate(name, Math.Round(score, 3), f?.Id, f?.NameCn));
        }
        return list.OrderByDescending(c => c.FoodId != null).ThenByDescending(c => c.Score).ToList();
    }

    /// 从模型输出里提取 JSON 数组（兼容 ```json 包裹与多余文字）
    private List<(string name, double score)> ParseNameScore(string content)
    {
        var result = new List<(string, double)>();
        try
        {
            var s = content.Trim();
            var i = s.IndexOf('['); var j = s.LastIndexOf(']');
            if (i < 0 || j <= i) return result;
            using var doc = JsonDocument.Parse(s[i..(j + 1)]);
            foreach (var el in doc.RootElement.EnumerateArray())
            {
                var name = el.TryGetProperty("name", out var n) ? n.GetString() ?? "" : "";
                double score = 0;
                if (el.TryGetProperty("score", out var sc))
                    score = sc.ValueKind == JsonValueKind.Number ? sc.GetDouble()
                          : double.TryParse(sc.GetString(), out var d) ? d : 0;
                if (!string.IsNullOrWhiteSpace(name)) result.Add((name, score));
            }
        }
        catch (Exception e) { _log.LogWarning(e, "解析大模型输出失败：{Content}", content); }
        return result;
    }

    // ---------- 百度底层 ----------
    private async Task<List<(string, double)>> BaiduClassifyAsync(string url, string b64, string scoreKey)
    {
        try
        {
            var client = _http.CreateClient();
            var content = new FormUrlEncodedContent(new Dictionary<string, string> { ["image"] = b64, ["top_num"] = "5" });
            var resp = await client.PostAsync(url, content);
            var json = await resp.Content.ReadAsStringAsync();
            using var doc = JsonDocument.Parse(json);
            var result = new List<(string, double)>();
            if (doc.RootElement.TryGetProperty("result", out var arr) && arr.ValueKind == JsonValueKind.Array)
                foreach (var item in arr.EnumerateArray())
                {
                    var name = item.TryGetProperty("name", out var n) ? n.GetString() ?? "" : "";
                    double score = 0;
                    if (item.TryGetProperty(scoreKey, out var s))
                        score = s.ValueKind == JsonValueKind.String ? (double.TryParse(s.GetString(), out var d) ? d : 0) : s.GetDouble();
                    if (!string.IsNullOrEmpty(name)) result.Add((name, score));
                }
            return result;
        }
        catch (Exception e) { _log.LogWarning(e, "百度识别调用失败 {Url}", url); return new(); }
    }

    private async Task<string> GetBaiduTokenAsync()
    {
        if (_baiduToken != null && DateTime.UtcNow < _baiduTokenExp) return _baiduToken;
        var key = _cfg["Baidu:ApiKey"]; var secret = _cfg["Baidu:SecretKey"];
        var url = $"https://aip.baidubce.com/oauth/2.0/token?grant_type=client_credentials&client_id={key}&client_secret={secret}";
        var client = _http.CreateClient();
        var json = await client.GetStringAsync(url);
        using var doc = JsonDocument.Parse(json);
        _baiduToken = doc.RootElement.GetProperty("access_token").GetString();
        var expires = doc.RootElement.TryGetProperty("expires_in", out var e) ? e.GetInt32() : 2592000;
        _baiduTokenExp = DateTime.UtcNow.AddSeconds(expires - 60);
        return _baiduToken!;
    }
}
