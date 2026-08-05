# API 契约 · 吃出自愈力

iOS (SwiftUI) ⟷ C# (ASP.NET Core) 之间的接口约定。两端的数据模型都以本文件为准。

- Base URL（开发）：`http://localhost:5180`
- 所有响应 `Content-Type: application/json`，UTF-8。
- 字段命名：JSON 用 `camelCase`（后端配置 `JsonNamingPolicy.CamelCase`，前端 `Codable` 默认）。
- 鉴权：MVP 用 `Authorization: Bearer <token>`（手机号登录后下发）。匿名也可访问只读食物数据（支持"先体验"）。

## 枚举

`DefenseSystem`：`angiogenesis | regeneration | microbiome | dna | immunity`
`AngioEffect`：`anti | pro | null`

---

## 1. 食物

### GET /api/systems
返回 5 大防御系统元数据。
```json
[{ "key":"angiogenesis", "nameCn":"血管生成", "desc":"饿死病灶供血，促进组织愈合" }]
```

### GET /api/foods
查询参数（全部可选）：`system`（按系统过滤）、`q`（搜索名/别名/英文）、`category`、`page`(默认1)、`pageSize`(默认50)。
```json
{
  "total": 202,
  "items": [
    { "id":"soybean", "nameCn":"大豆", "nameEn":"Soybean", "category":"豆类",
      "systems":[{"system":"angiogenesis","effect":"anti","strength":"strong"}] }
  ]
}
```

### GET /api/foods/{id}
返回完整食物（含 why / evidence / dosages / cautions）。
```json
{
  "id":"soybean","nameCn":"大豆","nameEn":"Soybean","aliases":["毛豆","豆腐"],
  "category":"豆类",
  "systems":[{"system":"angiogenesis","effect":"anti","strength":"strong"}],
  "bioactives":["异黄酮","染料木黄酮(genistein)"],
  "why":"……",
  "evidence":[{"study":"上海乳腺癌生存研究","institution":"范德比尔特大学","sample":"5042 名幸存者，随访 4 年","finding":"复发风险 −32%，死亡风险 −29%","refNote":14}],
  "dosages":[{"dose":"每天 1.2 杯","disease":"乳腺癌","estimated":false}],
  "cautions":[], "coverage":"prose"
}
```

---

## 2. 防御画像（问卷）

### POST /api/profile
请求：
```json
{ "goals":["cardio","gut","immunity"], "familyHistory":["cancer"],
  "gut":3, "energy":2, "immunity":2, "exclusions":["soy","tree_nuts"],
  "age":30, "sex":"male" }
```
响应（画像）：
```json
{ "id":"<profileId>",
  "systemWeights":[{"system":"immunity","weight":0.92,"level":"focus"}, ...],
  "exclusions":["soy"],
  "recommendedFoodIds":["shiitake","green_tea","natto","pomegranate","broccoli","blueberry"] }
```

---

## 3. 每日记录

### GET /api/days/{date}    （date = yyyy-MM-dd）
```json
{ "date":"2026-06-17",
  "coveredSystems":["angiogenesis","regeneration","microbiome","immunity"],
  "coverageCount":4,
  "rings":[{"system":"angiogenesis","filled":true},{"system":"dna","filled":false}],
  "logs":[{"id":"<logId>","foodId":"natto","nameCn":"纳豆","time":"08:20","meal":"早餐","systems":["microbiome"]}],
  "suggestions":{ "system":"dna", "foodIds":["broccoli","green_tea","carrot"] } }
```

### POST /api/logs
```json
{ "foodId":"green_tea", "date":"2026-06-17", "time":"10:05", "meal":"上午", "servings":1 }
```
响应：创建后的 log + 当日最新 `coverageCount`。

### DELETE /api/logs/{id}

---

## 4. 洞察

### GET /api/insights/week?endDate=2026-06-17
```json
{ "days":[{"label":"一","date":"2026-06-09","coverage":0.6}, ...7项],
  "avgCoverage":0.86, "avgPerDay":5.7, "deltaVsLastWeek":0.12,
  "metDays":5, "streak":12, "topSystem":"immunity" }
```

---

## 5. 鉴权（简版）

### POST /api/auth/phone/start  → 发送验证码 `{ "phone":"188..." }`
### POST /api/auth/phone/verify → `{ "phone":"188...","code":"123456" }` 返回 `{ "token":"...", "userId":"..." }`
### POST /api/auth/apple        → Apple 登录（占位）

> 错误响应统一：`{ "error":{ "code":"...", "message":"..." } }`，HTTP 4xx/5xx。
