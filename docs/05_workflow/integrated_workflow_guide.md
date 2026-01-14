# 🔄 Antigravity 整合工作流程指南

本指南整合了 **Brainstorming Skill** 与阶段任务执行流程，适用于 ComicDirector 项目的 5 个开发阶段。

---

## 📋 工作流程概览

```
┌─────────────────────────────────────────────────────────────────────┐
│                    增强版阶段任务执行流程                              │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│   ┌──────────────┐    ┌──────────┐    ┌──────────┐                 │
│   │ 🧠 头脑风暴   │───▶│  设计    │───▶│  确认    │                 │
│   │ Brainstorming│    │ PLANNING │    │          │                 │
│   │   (可选)     │    │          │    │          │                 │
│   └──────────────┘    └──────────┘    └────┬─────┘                 │
│         │                                   │                       │
│         └─────────── 简单任务可跳过 ─────────┘                       │
│                                             │                       │
│                         ┌───────────────────┘                       │
│                         ▼                                           │
│   ┌──────────┐    ┌──────────┐    ┌──────────┐                     │
│   │  完成    │◀───│  测试    │◀───│  实施    │                     │
│   │          │    │  审核    │    │ EXECUTION │                     │
│   └──────────┘    └────┬─────┘    └──────────┘                     │
│                        │                                            │
│            ┌───────────┘                                            │
│            ▼                                                        │
│   ┌──────────────────┐                                             │
│   │ 反馈修改/重新设计 │──────────────────────▶ 返回头脑风暴/分析    │
│   └──────────────────┘                                             │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 🎯 决策指南：何时使用 Brainstorming？

| 场景 | 推荐方式 | 原因 |
|------|---------|------|
| 方案有多种选择 | ✅ Brainstorming | 探索最优解 |
| 创意性功能设计 | ✅ Brainstorming | 需要发散思维 |
| 架构级决策 | ✅ Brainstorming | 影响范围大 |
| 需求模糊不清 | ✅ Brainstorming | 逐步澄清意图 |
| 需求明确，只需执行 | 直接分析设计 | 效率优先 |
| 代码重构/拆分 | 直接分析设计 | 技术路径清晰 |
| Bug 修复 | 直接分析设计 | 问题明确 |

---

## 📝 指令模板

### 路径 A：使用 Brainstorming（探索性任务）

#### Step 1: 启动头脑风暴

```
请使用 brainstorming skill 来探索：
阶段 {N} 任务: {任务名称}

参考需求: @[docs/01_requirements/phases/phase{N}_{name}/requirements.md]
相关代码: @[相关源文件路径]

请一步步与我讨论方案，探索 2-3 种可能的实现方式
```

**Brainstorming 过程特点：**
- 🔸 一次只问一个问题
- 🔸 优先使用选择题
- 🔸 提出 2-3 种方案供选择
- 🔸 分段展示设计（每段 200-300 字）
- 🔸 每段确认后再继续

#### Step 2: 输出设计文档

```
方案已确定，请在以下位置创建设计文档：
@[docs/01_requirements/phases/phase{N}_{name}/designs/{设计文档名称}.md]

等待我确认后再开始实施
```

#### Step 3-5: 后续流程

与路径 B 相同，见下文。

---

### 路径 B：直接分析设计（明确性任务）

#### Step 1: 启动分析

```
请分析 @[docs/01_requirements/phases/phase{N}_{name}/requirements.md] 中的
{任务名称}，结合工程代码，给出详细的实施计划：

1. 分析涉及的源文件
2. 设计重构/实现方案
3. 列出具体的代码变更清单
4. 预估风险和注意事项

请在 @[docs/01_requirements/phases/phase{N}_{name}/designs/] 创建设计文档，
等待我确认后再开始实施。
```

#### Step 2: 确认设计

**确认实施：**
```
设计方案已确认，请开始实施
```

**需要调整：**
```
设计方案需要调整：
1. [具体调整要求]
2. [具体调整要求]

请更新设计文档
```

#### Step 3: 实施

```
设计已确认，请开始实施 {任务名称}

按照设计文档 @[docs/01_requirements/phases/phase{N}_{name}/designs/{设计文档}.md]
执行代码变更，完成后用 walkthrough 总结。
```

#### Step 4: 审核与反馈

**测试发现问题：**
```
{任务名称} 实施完成后测试发现以下问题：
1. [具体问题描述]
2. [具体问题描述]

请分析原因并修复，如需调整设计请先更新设计文档
```

**记录变更：**
```
请将本次需求调整记录到 @[docs/01_requirements/phases/phase{N}_{name}/changes/]
文件名格式: YYYY-MM-DD_变更标题.md
```

#### Step 5: 任务完成

```
{任务名称} 测试通过
请更新 @[docs/01_requirements/phases/phase{N}_{name}/README.md] 中的进度状态
```

---

## 🎬 完整示例

### 示例 1：使用 Brainstorming 设计角色一致性功能

```
请使用 brainstorming skill 来探索：
阶段 3 任务: 角色一致性引擎设计

参考需求: @[docs/01_requirements/phases/phase3_brain/requirements.md]
相关代码: @[lib/services/image_generation/]

请一步步与我讨论：
- 如何实现跨场景的角色外观一致性
- 探索 2-3 种技术方案
```

### 示例 2：直接分析代码拆分任务

```
请分析并设计 阶段 1A 任务 #1: api_service.dart 拆分

任务目标：将 @[lib/services/api_service.dart] (92KB) 拆分为模块化小文件

请：
1. 分析 api_service.dart 的代码结构
2. 参考 @[docs/01_requirements/phases/phase1_foundation/requirements.md] 中的目标结构
3. 在 @[docs/01_requirements/phases/phase1_foundation/designs/] 创建设计文档
4. 等待我确认后再开始实施
```

---

## 📌 关键提示词速查

| 场景 | 关键词 |
|------|--------|
| 启动头脑风暴 | "使用 brainstorming skill"、"探索"、"一步步讨论" |
| 只分析不实施 | "分析并设计"、"创建设计文档"、"等待确认后再实施" |
| 确认后实施 | "设计已确认"、"开始实施" |
| 测试反馈 | "测试发现问题"、"请修复" |
| 记录变更 | "记录到 changes 目录" |
| 更新状态 | "更新 README 中的进度" |

---

## 📂 相关目录

| 类型 | 路径 |
|------|------|
| 需求文档 | `docs/01_requirements/phases/phase{N}_{name}/requirements.md` |
| 设计文档 | `docs/01_requirements/phases/phase{N}_{name}/designs/` |
| 变更记录 | `docs/01_requirements/phases/phase{N}_{name}/changes/` |
| 阶段状态 | `docs/01_requirements/phases/phase{N}_{name}/README.md` |
| Skills | `.antigravity/skills/` |

---

## 📚 参考资料

- [Brainstorming Skill](.antigravity/skills/brainstorming/SKILL.md)
- [原工作流程指南](antigravity_workflow_guide.md)
