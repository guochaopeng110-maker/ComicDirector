# 阶段1B：基础设施升级 - 详细设计文档

> **周期**: 2 周  
> **目标**: 跨平台视频合成 + 数据层现代化 + 测试框架 + 安全存储

---

## 1. 现状分析

### 1.1 涉及的源文件清单

| 文件路径 | 当前状态 | 问题分析 |
|---------|---------|---------|
| `lib/services/video_merger_service.dart` | 304行，依赖 Android MethodChannel | 仅支持 Android，无转场/字幕 |
| `lib/providers/video_merge_provider.dart` | 199行，状态管理 | 与视频合成服务耦合 |
| `lib/cache/hive_service.dart` | 226行，Hive 存储 | 复杂查询困难，无事务 |
| `lib/services/api_config_service.dart` | 251行，SharedPreferences | **明文存储 API Key，安全风险** |
| `lib/services/asset_pack_storage.dart` | ~200行，SharedPreferences | 存储素材包元数据 |
| `lib/models/conversation.dart` | 93行，Hive 模型 | 已有 `@HiveType` 注解 |
| `lib/models/conversation_message.dart` | ~80行，Hive 模型 | 已有 `@HiveField` 注解 |
| `lib/models/screenplay.dart` | 195行，运行时模型 | 未持久化，仅内存状态 |
| `lib/models/script.dart` | 144行，Scene 模型 | 未持久化 |
| `android/.../MainActivity.kt` | 原生 Kotlin | Mp4Parser 视频合并逻辑 |
| `pubspec.yaml` | 配置文件 | FFmpeg 已注释，需更新 |
| `test/` | **不存在** | 需从零搭建测试框架 |

---

## 2. 任务 #5: FFmpeg 视频合成引擎替换

### 2.1 设计方案

采用**策略模式**抽象视频合成引擎，支持多平台：

```
lib/services/video/
├── video_merger.dart           # 抽象接口
├── ffmpeg_video_merger.dart    # FFmpeg 实现（跨平台）
├── mp4parser_video_merger.dart # Mp4Parser 实现（Android 备选）
└── video_merger_factory.dart   # 工厂：根据平台选择实现
```

### 2.2 接口设计

```dart
/// 视频合成器抽象接口
abstract class VideoMerger {
  /// 合并多个视频文件
  Future<File> mergeVideos(
    List<File> inputFiles, {
    TransitionType transition = TransitionType.none,
    String? bgmPath,
    String? subtitlePath,
    void Function(double progress, String status)? onProgress,
  });
  
  /// 检查当前平台是否支持
  bool get isSupported;
}

/// 转场类型
enum TransitionType {
  none,
  fade,
  fadeBlack,
  dissolve,
  wipeLeft,
  wipeRight,
}
```

### 2.3 代码变更清单

| 操作 | 文件 | 说明 |
|-----|------|------|
| **[NEW]** | `lib/services/video/video_merger.dart` | 抽象接口 |
| **[NEW]** | `lib/services/video/ffmpeg_video_merger.dart` | FFmpeg 实现 |
| **[NEW]** | `lib/services/video/mp4parser_video_merger.dart` | 现有逻辑迁移 |
| **[NEW]** | `lib/services/video/video_merger_factory.dart` | 平台工厂 |
| **[MODIFY]** | `lib/services/video_merger_service.dart` | 改用工厂获取实现 |
| **[MODIFY]** | `pubspec.yaml` | 添加 `ffmpeg_kit_flutter_full: ^6.0.3` |

### 2.4 FFmpeg 命令示例

```bash
# 基础合并
ffmpeg -i input1.mp4 -i input2.mp4 -filter_complex "[0:v][1:v]concat=n=2:v=1[outv]" -map "[outv]" output.mp4

# 带淡入淡出转场
ffmpeg -i input1.mp4 -i input2.mp4 -filter_complex \
  "[0:v]fade=t=out:st=3:d=1[v0]; \
   [1:v]fade=t=in:st=0:d=1[v1]; \
   [v0][v1]concat=n=2:v=1[outv]" \
  -map "[outv]" output.mp4
```

---

## 3. 任务 #6: 数据层重构 (Drift/SQLite)

### 3.1 设计方案

采用 **Drift (SQLite)** 替代 Hive，支持：
- 强类型查询
- 复杂关联查询
- 事务支持
- 数据迁移

```
lib/data/
├── database/
│   ├── app_database.dart       # 数据库主类
│   ├── tables/
│   │   ├── projects.dart       # 项目表
│   │   ├── scenes.dart         # 场景表
│   │   ├── characters.dart     # 角色表
│   │   └── conversations.dart  # 对话表（迁移自 Hive）
│   └── daos/
│       ├── project_dao.dart    # 项目 DAO
│       ├── scene_dao.dart      # 场景 DAO
│       └── conversation_dao.dart # 对话 DAO
├── repositories/
│   ├── project_repository.dart
│   └── conversation_repository.dart
└── migrations/
    └── hive_to_drift_migration.dart  # Hive 迁移脚本
```

### 3.2 Schema 设计

```dart
// Projects 表
class Projects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get coverImageUrl => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

// Scenes 表
class Scenes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get projectId => integer().references(Projects, #id)();
  IntColumn get orderIndex => integer()();
  TextColumn get narration => text()();
  TextColumn get imagePrompt => text()();
  TextColumn get videoPrompt => text()();
  TextColumn get characterDescription => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get videoUrl => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
}

// Characters 表
class Characters extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get projectId => integer().references(Projects, #id)();
  TextColumn get name => text()();
  TextColumn get description => text()();
  TextColumn get sheetImageUrl => text().nullable()();
}

// Conversations 表（迁移自 Hive）
class Conversations extends Table {
  TextColumn get id => text()();  // 保持 UUID 格式
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get lastAccessedAt => dateTime()();
  IntColumn get messageCount => integer().withDefault(const Constant(0))();
  TextColumn get previewText => text().nullable()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  TextColumn get coverImageUrl => text().nullable()();
  
  @override
  Set<Column> get primaryKey => {id};
}
```

### 3.3 代码变更清单

| 操作 | 文件 | 说明 |
|-----|------|------|
| **[NEW]** | `lib/data/database/app_database.dart` | Drift 数据库主类 |
| **[NEW]** | `lib/data/database/tables/*.dart` | 表定义 |
| **[NEW]** | `lib/data/database/daos/*.dart` | 数据访问对象 |
| **[NEW]** | `lib/data/repositories/*.dart` | Repository 模式封装 |
| **[NEW]** | `lib/data/migrations/hive_to_drift_migration.dart` | 迁移服务 |
| **[MODIFY]** | `lib/cache/hive_service.dart` | 标记为 `@Deprecated`，保留 2 个版本 |
| **[MODIFY]** | `lib/main.dart` | 初始化 Drift + 运行迁移 |
| **[MODIFY]** | `pubspec.yaml` | 添加 `drift`, `sqlite3_flutter_libs`, `drift_dev` |

### 3.4 迁移策略

```dart
class HiveToDriftMigration {
  final HiveService _hive;
  final AppDatabase _drift;
  
  Future<void> migrate() async {
    // 1. 检查是否已迁移
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('drift_migration_complete') == true) return;
    
    // 2. 迁移对话数据
    final conversations = await _hive.getAllConversations();
    for (final conv in conversations) {
      await _drift.into(_drift.conversations).insert(
        ConversationsCompanion.insert(
          id: conv.id,
          title: conv.title,
          createdAt: conv.createdAt,
          // ... 其他字段
        ),
      );
    }
    
    // 3. 迁移消息数据
    // ...
    
    // 4. 标记迁移完成
    await prefs.setBool('drift_migration_complete', true);
  }
}
```

---

## 4. 任务 #7: 测试框架搭建

### 4.1 目录结构

```
test/
├── unit/
│   ├── services/
│   │   ├── api_service_test.dart
│   │   ├── screenplay_parser_test.dart
│   │   └── video_merger_test.dart
│   ├── controllers/
│   │   └── screenplay_controller_test.dart
│   └── models/
│       ├── screenplay_test.dart
│       └── scene_test.dart
├── widget/
│   ├── screens/
│   │   └── chat_screen_test.dart
│   └── widgets/
│       └── message_bubble_test.dart
├── integration/
│   └── generation_flow_test.dart
├── mocks/
│   ├── mock_api_service.dart
│   ├── mock_providers.dart
│   └── mock_video_merger.dart
└── fixtures/
    ├── sample_screenplay.json
    └── sample_conversation.json
```

### 4.2 代码变更清单

| 操作 | 文件 | 说明 |
|-----|------|------|
| **[NEW]** | `test/unit/services/*.dart` | 服务层单元测试 |
| **[NEW]** | `test/unit/models/*.dart` | 模型单元测试 |
| **[NEW]** | `test/widget/**.dart` | Widget 测试 |
| **[NEW]** | `test/mocks/*.dart` | Mock 对象 |
| **[NEW]** | `test/fixtures/*.json` | 测试数据 |
| **[MODIFY]** | `pubspec.yaml` | 添加 `mockito: ^5.4.4` |

### 4.3 关键测试用例

```dart
// 剧本解析测试示例
void main() {
  group('ScreenplayParser', () {
    test('should parse valid JSON screenplay', () {
      final json = loadFixture('sample_screenplay.json');
      final screenplay = Screenplay.fromJson(json);
      
      expect(screenplay.scenes.length, greaterThan(0));
      expect(screenplay.scriptTitle, isNotEmpty);
    });
    
    test('should handle missing optional fields', () {
      final json = {'task_id': '123', 'script_title': 'Test', 'scenes': []};
      final screenplay = Screenplay.fromJson(json);
      
      expect(screenplay.status, equals(ScreenplayStatus.drafting));
    });
  });
}
```

---

## 5. 任务 #8: 安全存储升级

### 5.1 设计方案

```
lib/services/security/
├── secure_storage.dart          # 安全存储抽象
├── secure_token_storage.dart    # Token 存储实现
└── storage_migration.dart       # 迁移服务
```

### 5.2 实现设计

```dart
class SecureTokenStorage {
  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  
  static const _keyPrefix = 'api_key_';
  
  Future<void> saveApiKey(ApiKeyType type, String key) async {
    await _storage.write(key: '$_keyPrefix${type.name}', value: key);
  }
  
  Future<String?> getApiKey(ApiKeyType type) async {
    return await _storage.read(key: '$_keyPrefix${type.name}');
  }
  
  Future<void> deleteApiKey(ApiKeyType type) async {
    await _storage.delete(key: '$_keyPrefix${type.name}');
  }
}

enum ApiKeyType { zhipu, video, image, doubao }
```

### 5.3 代码变更清单

| 操作 | 文件 | 说明 |
|-----|------|------|
| **[NEW]** | `lib/services/security/secure_storage.dart` | 抽象接口 |
| **[NEW]** | `lib/services/security/secure_token_storage.dart` | 实现类 |
| **[NEW]** | `lib/services/security/storage_migration.dart` | 迁移逻辑 |
| **[MODIFY]** | `lib/services/api_config_service.dart` | 改用 SecureTokenStorage |
| **[MODIFY]** | `lib/main.dart` | 初始化时运行迁移 |
| **[MODIFY]** | `lib/utils/app_logger.dart` | 添加敏感信息过滤 |
| **[MODIFY]** | `pubspec.yaml` | 添加 `flutter_secure_storage: ^9.0.0` |

### 5.4 迁移流程

```dart
class StorageMigration {
  Future<void> migrateApiKeys() async {
    final prefs = await SharedPreferences.getInstance();
    final secure = SecureTokenStorage();
    
    // 1. 迁移各类 API Key
    final keyMappings = {
      'zhipu_api_key': ApiKeyType.zhipu,
      'video_api_key': ApiKeyType.video,
      'image_api_key': ApiKeyType.image,
      'doubao_api_key': ApiKeyType.doubao,
    };
    
    for (final entry in keyMappings.entries) {
      final value = prefs.getString(entry.key);
      if (value != null && value.isNotEmpty) {
        await secure.saveApiKey(entry.value, value);
        await prefs.remove(entry.key);  // 删除明文
      }
    }
    
    // 2. 标记迁移完成
    await prefs.setBool('secure_storage_migrated', true);
  }
}
```

---

## 6. 依赖变更汇总

### 6.1 pubspec.yaml 更新

```yaml
dependencies:
  # 任务 #5: FFmpeg 视频合成
  ffmpeg_kit_flutter_full: ^6.0.3
  
  # 任务 #6: 数据库
  drift: ^2.14.0
  sqlite3_flutter_libs: ^0.5.18
  
  # 任务 #8: 安全存储
  flutter_secure_storage: ^9.0.0

dev_dependencies:
  # 任务 #6: Drift 代码生成
  drift_dev: ^2.14.0
  
  # 任务 #7: 测试
  mockito: ^5.4.4
  build_runner: ^2.4.8  # 已存在，确保版本
```

---

## 7. 风险与注意事项

| 风险 | 影响等级 | 缓解措施 |
|-----|---------|---------|
| FFmpeg 包体积过大 (~100MB) | 中 | 后期可切换到 `ffmpeg_kit_flutter_min` |
| Hive → Drift 迁移失败 | 高 | 保留 Hive 作为备份，迁移前自动备份 |
| FFmpeg 与 Flutter 3.x 兼容性 | 中 | 先测试 demo 项目验证 |
| 安全存储迁移中断 | 高 | 实现幂等迁移，支持重试 |
| iOS Keychain 访问权限 | 低 | 正确配置 entitlements |
| 测试覆盖不足 | 中 | 优先覆盖核心流程：剧本生成、视频合成 |

---

## 8. 实施顺序建议

```mermaid
gantt
    title 阶段1B 实施时间线
    dateFormat  YYYY-MM-DD
    section Week 1
    任务#8 安全存储     :a1, 2026-01-16, 2d
    任务#7 测试框架     :a2, after a1, 3d
    section Week 2
    任务#5 FFmpeg引擎   :b1, 2026-01-23, 3d
    任务#6 数据层重构    :b2, after b1, 4d
```

**建议顺序**：
1. **安全存储** (低风险，独立性强，可快速完成)
2. **测试框架** (为后续任务提供验证手段)
3. **FFmpeg** (跨平台关键，需验证)
4. **数据层** (依赖最多，需测试框架支持)

---

## 9. 验收清单

- [ ] FFmpeg 在 iOS/macOS/Windows 成功合并视频
- [ ] 支持至少 3 种转场效果 (none, fade, dissolve)
- [ ] Drift 数据库初始化成功
- [ ] Hive 数据成功迁移到 Drift
- [ ] 单元测试覆盖率 > 50%
- [ ] API Key 加密存储
- [ ] 旧明文数据已删除
- [ ] 日志无敏感信息输出
