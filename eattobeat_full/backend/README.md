# EatToBeat.Api · C# 后端

ASP.NET Core 8 Minimal API。无数据库依赖，启动即从 JSON 种子载入 202 种食物（内存存储记录/画像）。

## 运行
```bash
cd EatToBeat.Api
dotnet run
# http://localhost:5180  ·  Swagger: http://localhost:5180/swagger
```

## 结构
```
EatToBeat.Api/
├─ Program.cs              # 入口 + 所有 Minimal API 端点
├─ Models/                 # Food / 枚举 / 领域模型
├─ Dtos/                   # 请求/响应 DTO（对应 API_CONTRACT.md）
├─ Data/
│  ├─ SeedDtos.cs          # 匹配 foods.full.json 的 snake_case 结构
│  └─ FoodStore.cs         # 内存仓库（载入种子 + 记录/画像）
├─ Services/
│  ├─ ProfileService.cs    # 问卷 → 系统权重 + 推荐食物
│  └─ SummaryService.cs    # 每日覆盖 / 补强建议 / 一周洞察
└─ wwwroot/data/*.json     # 食物种子（来自仓库 data/）
```

## 主要端点
| 方法 | 路径 | 说明 |
|------|------|------|
| GET  | /api/systems | 5 大防御系统 |
| GET  | /api/foods?system&q&category&page&pageSize | 食物列表/搜索 |
| GET  | /api/foods/{id} | 食物详情（why/evidence/dosage/cautions） |
| POST | /api/profile | 问卷 → 防御画像 |
| GET  | /api/days/{yyyy-MM-dd} | 当日 5×5×5 覆盖 + 记录 + 补强建议 |
| POST | /api/logs | 记录一份食物 |
| DELETE | /api/logs/{id} | 删除记录 |
| GET  | /api/insights/week?endDate | 一周洞察 |
| POST | /api/auth/phone/verify | 手机号登录（占位） |

请求头 `X-User-Id`（缺省 `demo`）区分用户；演示数据挂在 `demo` 上。

## 切换到 EF Core（可选）
`FoodStore` 的 `_logs`/`_profiles` 内存字典替换为 `DbContext` 即可，端点与 DTO 不变。
食物种子可改为启动时导入数据库一次。
