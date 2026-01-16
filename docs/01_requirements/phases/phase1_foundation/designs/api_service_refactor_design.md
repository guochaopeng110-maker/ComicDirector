# api_service.dart 拆分设计文档

> **任务**: 阶段 1A 任务 #1  
> **优先级**: P0  
> **创建日期**: 2026-01-14  
> **状态**: ✅ 设计已确认

---

## 1. 设计决策摘要

| 决策项 | 选择 | 原因 |
|--------|------|------|
| **架构模式** | 按功能类型 + 厂商目录 | 支持多厂商扩展 |
| **厂商切换** | 配置切换 | 简单务实 |
| **提示词格式** | Dart 常量文件 | 类型安全，无需额外依赖 |
| **实施方式** | 6 批次 | 降低风险，逐步验证 |

---

## 2. 目标架构

```
lib/services/
├── api/
│   ├── core/
│   │   ├── api_client.dart           # HTTP 客户端封装
│   │   └── api_response.dart         # 统一响应模型
│   │
│   ├── interceptors/
│   │   ├── auth_interceptor.dart     # 认证拦截器
│   │   ├── error_interceptor.dart    # 错误处理
│   │   └── logging_interceptor.dart  # 日志记录
│   │
│   ├── prompts/
│   │   ├── glm_prompts.dart          # GLM 系统提示词
│   │   └── drama_prompts.dart        # 漫剧提示词
│   │
│   ├── contracts/                    # 抽象接口
│   │   ├── chat_provider.dart
│   │   ├── screenplay_provider.dart
│   │   ├── image_provider.dart
│   │   ├── video_provider.dart
│   │   └── image_analyzer_provider.dart
│   │
│   ├── providers/                    # 厂商实现
│   │   ├── zhipu/
│   │   │   ├── zhipu_chat_provider.dart
│   │   │   └── zhipu_screenplay_provider.dart
│   │   ├── doubao/
│   │   │   └── doubao_image_analyzer.dart
│   │   └── tuzi/
│   │       ├── tuzi_image_provider.dart
│   │       └── tuzi_video_provider.dart
│   │
│   └── provider_factory.dart         # Provider 工厂 (配置切换)
│
├── api_service.dart                  # 精简门面类 (~200行)
└── api_config_service.dart           # 现有配置 (保留)
```

---

## 3. 核心接口设计

### 3.1 聊天接口

```dart
abstract class ChatProvider {
  Stream<GLMStreamChunk> chat(List<Map<String, String>> history);
  
  Stream<GLMStreamChunk> chatWithImage({
    required String userMessage,
    String? imageBase64,
    List<Map<String, String>> history,
  });
}
```

### 3.2 剧本生成接口

```dart
abstract class ScreenplayProvider {
  Stream<GLMStreamChunk> generateScreenplay(
    String userPrompt, {
    String? characterAnalysis,
    String? previousFeedback,
  });
}
```

### 3.3 图片生成接口

```dart
abstract class ImageProvider {
  Future<String> generateImage({
    required String prompt,
    List<String>? referenceImages,
  });

  Future<String> generateImageWithCharacterReference({
    required String prompt,
    required List<String> characterImageUrls,
  });

  Future<CharacterSheet> generateCharacterSheets({
    required String characterName,
    required String description,
    List<String>? referenceImages,
    void Function(double, String)? onProgress,
  });
}
```

### 3.4 视频生成接口

```dart
abstract class VideoProvider {
  Future<String> generateVideo({
    required String imageUrl,
    required String motionPrompt,
    String seconds = '10',
    List<String>? referenceImageUrls,
  });

  Future<String> pollVideoStatus({
    required String taskId,
    Duration timeout,
    void Function(int, String)? onProgress,
    bool Function()? isCancelled,
  });
}
```

### 3.5 图片分析接口

```dart
abstract class ImageAnalyzerProvider {
  Future<String> analyzeImageForCharacter(
    String imageBase64, {
    String mimeType = 'image/jpeg',
  });
}
```

---

## 4. Provider 工厂设计

```dart
class ProviderFactory {
  final ApiConfigService _config;

  ChatProvider getChatProvider() {
    switch (_config.chatVendor) {
      case 'zhipu': return ZhipuChatProvider();
      case 'openai': return OpenAIChatProvider(); // 未来扩展
      default: return ZhipuChatProvider();
    }
  }

  ImageProvider getImageProvider() {
    switch (_config.imageVendor) {
      case 'tuzi': return TuziImageProvider();
      default: return TuziImageProvider();
    }
  }
  
  // ... 其他 Provider
}
```

---

## 5. 批次实施计划

### Batch 1: 基础设施 + 抽象接口 (1天)

| 文件 | 说明 |
|------|------|
| `api/core/api_client.dart` | HTTP 客户端封装 |
| `api/core/api_response.dart` | 统一响应模型 |
| `api/interceptors/*.dart` | 3 个拦截器 |
| `api/contracts/*.dart` | 5 个抽象接口 |
| `api/provider_factory.dart` | Provider 工厂 |

**验证**: `flutter analyze` 无错误

---

### Batch 2: 提示词 + 豆包 Provider (0.5天)

| 文件 | 说明 |
|------|------|
| `api/prompts/glm_prompts.dart` | GLM 提示词常量 |
| `api/prompts/drama_prompts.dart` | 漫剧提示词常量 |
| `api/providers/doubao/doubao_image_analyzer.dart` | 豆包实现 |

**验证**: 图片分析功能正常

---

### Batch 3: 图片 Provider (0.5天)

| 文件 | 说明 |
|------|------|
| `api/providers/tuzi/tuzi_image_provider.dart` | 图片生成实现 |

**迁移方法**:
- `generateImage()`
- `_generateImageWithRetry()`
- `_sanitizePrompt()`
- `generateImageWithCharacterReference()`
- `generateCharacterSheets()`

**验证**: 图片生成 + 角色三视图功能正常

---

### Batch 4: 视频 Provider (0.5天)

| 文件 | 说明 |
|------|------|
| `api/providers/tuzi/tuzi_video_provider.dart` | 视频生成实现 |

**迁移方法**:
- `generateVideo()`
- `pollVideoStatus()`
- `_sanitizeVideoPrompt()`
- `rewriteVideoPromptForSafety()`

**验证**: 视频生成 + 轮询功能正常

---

### Batch 5: GLM Provider (1天)

| 文件 | 说明 |
|------|------|
| `api/providers/zhipu/zhipu_chat_provider.dart` | 聊天实现 |
| `api/providers/zhipu/zhipu_screenplay_provider.dart` | 剧本生成实现 |

**迁移方法**:
- `chatWithGLM()`
- `chatWithGLMImageSupport()`
- `sendToGLM()`
- `sendToGLMStream()`
- `generateDramaScreenplay()`

**验证**: 聊天 + 剧本生成功能正常

---

### Batch 6: 门面类重构 + 集成 (0.5天)

| 操作 | 说明 |
|------|------|
| 重构 `api_service.dart` | 改为委托模式 |
| 集成 ProviderFactory | 通过工厂获取 Provider |
| 全流程测试 | 完整创作流程测试 |
| 清理废弃代码 | 删除原 ApiConfig 等 |

**验证**: ✅ 已完成
- ✅ `flutter analyze` 无 error（仅 info 级别样式建议）
- ✅ `api_service.dart` 359 行 < 500 行
- ⏳ 功能测试待用户验证

---

## 6. 向后兼容保证

> [!IMPORTANT]
> 所有 `ApiService` 公开方法签名保持不变

```dart
// 保持不变的公开 API
ApiService.chatWithGLM()
ApiService.chatWithGLMImageSupport()
ApiService.generateDramaScreenplay()
ApiService.analyzeImageForCharacter()
ApiService.generateImage()
ApiService.generateImageWithCharacterReference()
ApiService.generateCharacterSheets()
ApiService.generateVideo()
ApiService.pollVideoStatus()
ApiService.downloadFile()
ApiService.updateTokens()
```

---

## 7. 验收标准

- [x] 单个文件 < 500 行 (359 行)
- [x] 每个 Provider 可独立实例化
- [x] `flutter analyze` 无错误
- [ ] 剧本生成流程正常（待用户验证）
- [ ] 图片生成流程正常（待用户验证）
- [ ] 视频生成流程正常（待用户验证）
- [x] 配置切换功能正常
- [x] Token 更新功能正常
