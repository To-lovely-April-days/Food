# EatToBeat · Flutter 前端

Tesla 极简设计（`design/tesla/`），通过 HTTP 调用 C# 后端（`backend/`）。
**在 Windows 上用 Android Studio / VS Code 开发，安卓模拟器调试**；iOS 最终打包需 Mac 或云端 CI。

## 跑起来
```bash
# 1) 装 Flutter SDK（https://docs.flutter.dev/get-started/install/windows）
flutter --version

# 2) 在本目录生成各平台脚手架（会创建 android/ ios/ 等，保留 lib/ 与 pubspec）
cd flutter_app
flutter create .

# 3) 拉依赖并运行（先启动后端 backend/EatToBeat.Api: dotnet run）
flutter pub get
flutter run        # 选安卓模拟器
```

## 后端地址（重要）
`lib/api/api_client.dart` 里 `baseUrl`：
- **安卓模拟器** → `http://10.0.2.2:5180`（默认，10.0.2.2 = 模拟器里的"宿主机 localhost"）
- **iOS 模拟器** → 改成 `http://localhost:5180`
- **真机** → 改成你电脑的局域网 IP，如 `http://192.168.1.20:5180`

> 安卓默认禁明文 HTTP。开发期 `flutter create` 生成的 debug 版通常允许；若被拦，在 `android/app/src/main/AndroidManifest.xml` 的 `<application>` 加 `android:usesCleartextTraffic="true"`。

## 结构
```
lib/
├─ main.dart                 # 入口（引导 → 主框架）
├─ theme/theme.dart          # 设计令牌（电光蓝/ash/字重/圆角）
├─ models/models.dart        # 数据模型（对应 API_CONTRACT.md）
├─ api/api_client.dart       # HTTP 客户端
├─ widgets/components.dart   # 进度环/按钮/缩略图/系统圆点/标签/多选
└─ features/
   ├─ root_scaffold.dart     # 底部导航 + 中央 ＋
   ├─ onboarding/            # welcome → method → risk_assessment(18题) → risk_result(总分)
   ├─ auth/                  # login（手机号/Apple 占位）、register
   ├─ today/                 # 今日 5×5×5 + 快速记录 sheet
   ├─ foods/                 # 食物库/搜索 + 详情
   ├─ insights/              # 我的进度（柱状图 + 覆盖率）
   ├─ scan/                  # 拍照识别（深色取景器，模拟）
   └─ me/                    # 我的/设置
```

## 入职流程
欢迎页 → 开始评估 → **健康风险评估（附录B 的 18 题，单选）** → **风险评估结果（总分制，绿/黄/红 三档）** → 进入主界面。
题库与评分由后端 `/api/risk/questions`、`/api/risk/score` 提供。

## 设计令牌
电光蓝 `#3E6AE1`、Carbon `#171A20`、Pewter `#5C5E62`、Ash `#F4F4F4`、Cloud `#EEEEEE`；圆角 4；仅字重 400/500。食物用 ash 占位 + 线性图标（暂不接照片）。

## 说明
- 引导完成用内存标记；可换 `shared_preferences` 持久化。
- 食物图标统一用 leaf 占位；可按分类映射不同 Material 图标或接食物照片。
- iOS 打包：装好 Flutter 后用 Mac 执行 `flutter build ipa`，或用 Codemagic/Cirrus 等云端 CI（含 macOS）出包。
