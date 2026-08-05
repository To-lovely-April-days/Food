# 吃出自愈力 · 工程总览

iOS (SwiftUI) + C# (ASP.NET Core) 的"5×5×5 健康防御系统"饮食习惯养成 App。
设计为 Tesla 极简风（见 `design/tesla/`），数据源自《吃出自愈力》(`data/`)。

```
.
├─ API_CONTRACT.md         # 前后端接口契约（先读这个）
├─ PRD.md                  # 产品需求文档
├─ data/                   # 202 种食物循证数据（后端种子）
├─ design/                 # 设计系统 + 12 屏高保真图（design/tesla 为最终版）
├─ backend/EatToBeat.Api/  # C# ASP.NET Core 后端
├─ flutter_app/            # Flutter 前端（★ 当前选定：Windows 可开发）
└─ ios/EatToBeat/          # SwiftUI 前端（保留作原生参考）
```

> 前端方向：**Flutter**（可在 Windows/安卓模拟器开发，iOS 打包需 Mac 或云 CI）。
> SwiftUI 版保留在 `ios/` 作原生参考。后端 C# 两者通用。

## 启动后端（C# / .NET 8）
```bash
cd backend/EatToBeat.Api
dotnet run            # 监听 http://localhost:5180 ，Swagger 在 /swagger
```
启动时自动从 `wwwroot/data/foods.full.json` 载入 202 种食物，并铺好一周演示记录。

## 启动前端（Flutter · Windows 可开发）
```bash
cd flutter_app
flutter create .      # 生成 android/ios 脚手架（保留 lib/ 与 pubspec）
flutter pub get
flutter run           # 选安卓模拟器
```
- 安卓模拟器连后端用 `http://10.0.2.2:5180`（已在 `api_client.dart` 配好）。
- iOS 模拟器/真机改 `baseUrl`（见 `flutter_app/README.md`）。
- iOS 打包需 Mac 或云端 CI（Codemagic 等）。

> 另：`ios/EatToBeat`（SwiftUI 原生版）保留作参考，需 macOS + Xcode。

## 数据流
Flutter `ApiClient` ⇄ C# Minimal API ⇄ `FoodStore`(内存, 载入 JSON 种子)。
契约见 `API_CONTRACT.md`；两端模型一一对应。

> 后端目前用内存存储记录/画像；要持久化可在 `FoodStore` 后接 EF Core（接口不变）。
