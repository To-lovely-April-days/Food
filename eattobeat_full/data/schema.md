# 食物数据库 Schema（《吃出自愈力》循证版）

数据来源：威廉·李《吃出自愈力》(William W. Li, *Eat to Beat Disease*)。
原则：`why` 与 `evidence` 字段均依据原书引用的**科学事实**（研究名称、机构、样本量、结论、尾注编号）用我们自己的语言重新组织，**不照抄原文段落、配图与食谱文字**，以规避版权。

## 文件

| 文件 | 内容 | 状态 |
|------|------|------|
| `foods.full.json` | **202 种食物完整库**（why + evidence + dosage + cautions + general_cautions） | ✅ 全量 |
| `food_system_matrix.json` | 202 种食物 → 防御系统的纯映射（解析自附录A） | ✅ 完整 |
| `dosage_table.json` | **第十五章《食物剂量表》完整誊清**（55 行，food/dose/disease，人工读图校对） | ✅ 完整 |
| `foods.sample.json` | 早期 3 条精修样本（格式参考） | 🟢 参考 |
| `dosage_table_p438/439/440.png` | 剂量表原图（备查） | 🟢 参考 |

## 覆盖度标记 `_coverage`

| 值 | 含义 | 数量 |
|----|------|----|
| `prose` | 正文有独立论述（why/evidence 来自原文摘录） | 132 |
| `category` | 按品类归纳（鱼类/奶酪/菊苣等） | 33 |
| `list-only` | 仅见于食物清单，why 由所属系统生成 | 37 |

## 5 大防御系统枚举

| 枚举值 | 中文 | 说明 |
|--------|------|------|
| `angiogenesis` | 血管生成 | 带 `effect`：`anti`=饿死疾病/抗血管，`pro`=促进愈合/刺激血管 |
| `regeneration` | 再生 | 干细胞与组织修复 |
| `microbiome` | 微生物组 | 肠道菌群 |
| `dna` | DNA 保护 | — |
| `immunity` | 免疫 | — |

## 食物条目字段

| 字段 | 类型 | 必填 | 说明 |
|------|------|:--:|------|
| `id` | string | ✓ | 英文唯一标识（SwiftData 主键） |
| `name_cn` | string | ✓ | 中文名 |
| `name_en` | string | | 英文名 |
| `aliases` | string[] | | 别名/常见形态（用于搜索） |
| `category` | string | | 分类（豆类/蔬菜/水果/饮品/海鲜/坚果…） |
| `systems` | object[] | ✓ | `{system, effect, strength}`，一种食物可作用多个系统 |
| `systems[].system` | enum | ✓ | 见上方枚举 |
| `systems[].effect` | enum\|null | | 仅 angiogenesis 用 `anti`/`pro`；其余为 `null` |
| `systems[].strength` | enum | | `strong`/`moderate`/`mild`（证据强度，主观分级） |
| `bioactives` | string[] | | 关键生物活性物质 |
| `why` | string | ✓ | **为什么这么吃**：机制 + 健康关联 |
| `evidence` | object[] | | **书中引用的研究/实验** |
| `evidence[].study` | string | ✓ | 研究名称 |
| `evidence[].institution` | string | | 研究机构 |
| `evidence[].sample` | string | | 样本量/人群/时长 |
| `evidence[].finding` | string | ✓ | 结论（量化指标优先） |
| `evidence[].ref_note` | int\|null | | 原书尾注编号（便于溯源） |
| `dosage` | string\|null | | 食用量建议（人类可读字符串，由 `dosages` 拼成） |
| `dosages` | object[] | | 结构化剂量：`{dose, disease, estimated}`，来自《食物剂量表》（53 种食物有数据） |
| `cautions` | string[] | | **注意事项/禁忌**：该食物相关的避免/慎用/相互作用等原文摘录 |
| `_coverage` | enum | | 数据来源标记，见上表 |

## 顶层字段

| 字段 | 说明 |
|------|------|
| `general_cautions` | 全书通用注意事项（第十五章 5 条）：流行病学局限、小样本、个体差异、就医咨询、无灵丹妙药。**App 应在"研究/证据"页统一展示这条免责声明。** |

## SwiftData 映射提示（C# 视角）

- 每个食物条目 → 一个 `@Model class Food`（≈ EF Core 实体）。
- `systems` / `evidence` 用嵌套 `@Model` 或 `Codable` 值类型存储。
- `food_system_matrix.json` 与富集后的 `foods.json` 作为 **bundle 种子数据**，首次启动导入本地库（纯本地、无后端，契合一次买断）。
