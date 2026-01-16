/// API 服务模块
/// 
/// 提供统一的 API 访问接口，内部委托给各个 Provider 实现。
/// 重构后的精简版本，保持向后兼容。
library;

import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../models/agent_command.dart';
import '../models/character_sheet.dart';
import '../utils/app_logger.dart';
import 'api_config_service.dart';
import 'api/provider_factory.dart';
import 'api/core/api_response.dart';

// === 导出核心类型，供外部使用 ===
export 'api/core/api_response.dart' show GLMStreamChunk, GLMStreamType, ApiError;

/// API 配置
/// 
/// 包含各厂商的 URL、开关配置和场景参数。
class ApiConfig {
  static const String zhipuBaseUrl = 'https://open.bigmodel.cn/api/paas/v4';
  static const String tuziBaseUrl = 'https://api.ourzhishi.top';
  static const String doubaoBaseUrl = 'https://ark.cn-beijing.volces.com/api/v3';

  // API Keys（从 ApiConfigService 读取）
  static String get zhipuApiKey => ApiConfigService.getZhipuApiKey();
  static String get videoApiKey => ApiConfigService.getVideoApiKey();
  static String get imageApiKey => ApiConfigService.getImageApiKey();
  static String get doubaoApiKey => ApiConfigService.getDoubaoApiKey();

  // 豆包模型配置
  static const String doubaoImageModel = 'doubao-seed-1-8-preview-251115';

  // ==================== 功能开关 ====================
  static const bool USE_MOCK_VIDEO_API = false;
  static const bool USE_MOCK_IMAGE_API = false;
  static const bool USE_MOCK_CHARACTER_SHEET_API = false;
  static const bool USE_THINKING_MODE = true;

  // ==================== 场景配置 ====================
  static int sceneCount = 7;
  static int concurrentScenes = 2;

  // Mock URLs（测试用）
  static const String MOCK_VIDEO_URL = 'https://www.w3schools.com/html/mov_bbb.mp4';
  static const String MOCK_IMAGE_URL = 'https://pro.filesystem.site/cdn/20251231/068472ac4cc0ac7a4a8bdb3dcfb693.jpeg';
  static const String MOCK_CHARACTER_COMBINED_URL = 'https://pro.filesystem.site/cdn/20251231/068472ac4cc0ac7a4a8bdb3dcfb693.jpeg';

  /// 创建智谱 API Dio 实例
  static Dio createDio() {
    final dio = Dio(BaseOptions(
      baseUrl: zhipuBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'Content-Type': 'application/json'},
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        options.headers['Authorization'] = 'Bearer $zhipuApiKey';
        return handler.next(options);
      },
    ));

    return dio;
  }
}

/// 处理所有 API 调用的服务类
/// 
/// 重构后的精简版本，内部通过 [ProviderFactory] 获取 Provider 并委托调用。
/// 所有公开方法签名保持不变，确保向后兼容。
class ApiService {
  /// Provider 工厂实例
  final ProviderFactory _factory = ProviderFactory.instance;
  
  /// 通用 Dio 实例（用于文件下载等通用操作）
  late Dio _dio;

  ApiService() {
    _dio = ApiConfig.createDio();
  }

  // ==================== GLM 聊天 API ====================

  /// 普通聊天方法 - 使用聊天模式的系统提示词
  /// 返回流式响应，包含思考过程和最终内容
  Stream<GLMStreamChunk> chatWithGLM(List<Map<String, String>> conversationHistory) {
    // 提取最后一条用户消息
    final lastMessage = conversationHistory.lastWhere(
      (m) => m['role'] == 'user',
      orElse: () => {'content': ''},
    )['content'] ?? '';
    
    // 构建历史（不含最后一条）
    final history = conversationHistory.length > 1
        ? conversationHistory.sublist(0, conversationHistory.length - 1)
            .map((m) => <String, dynamic>{...m}).toList()
        : <Map<String, dynamic>>[];

    return _factory.getChatProvider().chat(
      message: lastMessage,
      conversationHistory: history,
    );
  }

  /// 支持图片识别的聊天方法
  /// 有图片时使用豆包 ARK API，无图片时使用 GLM-4.7
  Stream<GLMStreamChunk> chatWithGLMImageSupport({
    required String userMessage,
    String? imageBase64,
    String? imageMimeType,
    List<Map<String, String>> conversationHistory = const [],
  }) async* {
    final hasImage = imageBase64 != null && imageBase64.isNotEmpty;

    if (hasImage) {
      // 使用图片分析 Provider
      try {
        final analyzer = _factory.getImageAnalyzerProvider();
        final result = await analyzer.analyzeImageForCharacter(
          imageBase64,
          mimeType: imageMimeType ?? 'image/jpeg',
        );
        
        // 将分析结果结合用户消息返回
        final response = '根据图片分析：\n$result\n\n关于您的问题"$userMessage"：这是一个很好的问题！';
        yield GLMStreamChunk(type: GLMStreamType.content, text: response);
      } catch (e) {
        yield GLMStreamChunk(type: GLMStreamType.content, text: '图片分析失败: $e');
      }
    } else {
      // 纯文本聊天
      final history = conversationHistory.map((m) => <String, dynamic>{...m}).toList();
      yield* _factory.getChatProvider().chat(
        message: userMessage,
        conversationHistory: history,
      );
    }
  }

  /// 发送对话历史到 GLM-4.7 并获取流式响应
  Stream<GLMStreamChunk> sendToGLMStream(
    List<Map<String, dynamic>> conversationHistory, {
    String? systemPrompt,
  }) {
    // 提取最后一条消息
    final lastMessage = conversationHistory.isNotEmpty
        ? conversationHistory.last['content']?.toString() ?? ''
        : '';
    
    final history = conversationHistory.length > 1
        ? conversationHistory.sublist(0, conversationHistory.length - 1)
        : <Map<String, dynamic>>[];

    return _factory.getChatProvider().chat(
      message: lastMessage,
      conversationHistory: history,
      systemPrompt: systemPrompt,
    );
  }

  // ==================== 剧本生成 API ====================

  /// 生成漫剧风格的剧本草稿
  Future<String> generateDramaScreenplay(
    String userPrompt, {
    String? characterAnalysis,
    String? previousFeedback,
  }) async {
    final provider = _factory.getScreenplayProvider();
    final buffer = StringBuffer();

    await for (final chunk in provider.generateScreenplay(
      userPrompt: userPrompt,
      characterAnalysis: characterAnalysis,
      previousFeedback: previousFeedback,
      isDrama: true,
      sceneCount: ApiConfig.sceneCount,
    )) {
      if (chunk.isContent) {
        buffer.write(chunk.text);
      }
    }

    return buffer.toString();
  }

  // ==================== 图片分析 API ====================

  /// 使用豆包 ARK API 分析图片，提取角色/人物特征描述
  Future<String> analyzeImageForCharacter(
    String imageBase64, {
    String mimeType = 'image/jpeg',
  }) {
    return _factory.getImageAnalyzerProvider().analyzeImageForCharacter(
      imageBase64,
      mimeType: mimeType,
    );
  }

  // ==================== 图片生成 API ====================

  /// 使用图片生成 API 生成图片
  Future<String> generateImage(
    String prompt, {
    List<String>? referenceImages,
  }) {
    return _factory.getImageProvider().generateImage(
      prompt: prompt,
      referenceImages: referenceImages,
    );
  }

  /// 使用 chat 格式图生图 API 生成图片（支持传入角色参考图 URL）
  Future<String> generateImageWithCharacterReference(
    String prompt, {
    required List<String> characterImageUrls,
  }) {
    return _factory.getImageProvider().generateImageWithCharacterReference(
      prompt: prompt,
      characterImageUrls: characterImageUrls,
    );
  }

  /// 为角色生成组合三视图
  Future<CharacterSheet> generateCharacterSheets(
    String characterName,
    String description, {
    List<String>? referenceImages,
    void Function(double progress, String status)? onProgress,
  }) {
    return _factory.getImageProvider().generateCharacterSheets(
      characterName: characterName,
      description: description,
      referenceImages: referenceImages,
      onProgress: onProgress,
    );
  }

  /// 批量生成多个角色的三视图
  Future<List<CharacterSheet>> generateMultipleCharacterSheets(
    List<Map<String, String>> characters, {
    List<String>? referenceImages,
    void Function(double progress, String status)? onProgress,
  }) async {
    final List<CharacterSheet> sheets = [];

    for (int i = 0; i < characters.length; i++) {
      final char = characters[i];
      final name = char['name'] ?? '角色${i + 1}';
      final desc = char['description'] ?? '';

      final overallProgress = i / characters.length;
      onProgress?.call(
        overallProgress,
        '正在生成 $name 的三视图 (${i + 1}/${characters.length})...',
      );

      final sheet = await generateCharacterSheets(
        name,
        desc,
        referenceImages: referenceImages,
        onProgress: (viewProgress, viewStatus) {
          final currentOverall = (i + viewProgress) / characters.length;
          onProgress?.call(currentOverall, viewStatus);
        },
      );

      sheets.add(sheet);
    }

    onProgress?.call(1.0, '所有角色三视图生成完成！');
    return sheets;
  }

  // ==================== 视频生成 API ====================

  /// 使用 Tuzi 视频生成 API 从图片生成视频
  Future<VideoGenerationResponse> generateVideo({
    required String prompt,
    List<String> imageUrls = const [],
    String seconds = '10',
    String model = 'veo3.1-components',
    String size = '1280x720',
    bool sanitizePrompt = false,
  }) {
    return _factory.getVideoProvider().generateVideo(
      prompt: prompt,
      imageUrls: imageUrls,
      seconds: seconds,
      model: model,
      size: size,
      sanitizePrompt: sanitizePrompt,
    );
  }

  /// 轮询视频生成任务状态
  Future<VideoGenerationResponse> pollVideoStatus({
    required String taskId,
    Duration timeout = const Duration(minutes: 10),
    Duration interval = const Duration(seconds: 2),
    void Function(int progress, String status)? onProgress,
    bool Function()? isCancelled,
  }) {
    return _factory.getVideoProvider().pollVideoStatus(
      taskId: taskId,
      timeout: timeout,
      interval: interval,
      onProgress: onProgress,
      isCancelled: isCancelled,
    );
  }

  /// 使用 AI 重写视频提示词，保留原意但使用安全的表达方式
  Future<String> rewriteVideoPromptForSafety({
    required String originalPrompt,
    required String sceneNarration,
  }) {
    return _factory.getVideoProvider().rewriteVideoPromptForSafety(
      originalPrompt: originalPrompt,
      sceneNarration: sceneNarration,
    );
  }

  // ==================== 工具方法 ====================

  /// 动态更新所有 API keys（已弃用，请使用 ApiConfigService）
  @Deprecated('使用 ApiConfigService.setXxxApiKey() 方法替代')
  Future<void> updateTokens({
    String? zhipuKey,
    String? videoKey,
    String? imageKey,
    String? doubaoKey,
  }) async {
    if (zhipuKey != null) {
      await ApiConfigService.setZhipuApiKey(zhipuKey);
    }
    if (videoKey != null) {
      await ApiConfigService.setVideoApiKey(videoKey);
    }
    if (imageKey != null) {
      await ApiConfigService.setImageApiKey(imageKey);
    }
    if (doubaoKey != null) {
      await ApiConfigService.setDoubaoApiKey(doubaoKey);
    }
    // 重置 Provider 工厂以使用新的 API keys
    ProviderFactory.reset();
  }

  /// 下载任何文件到临时目录
  Future<File> downloadFile(String url, {String? filename}) async {
    try {
      final response = await _dio.get(
        url,
        options: Options(responseType: ResponseType.bytes),
      );

      final tempDir = await getTemporaryDirectory();
      final finalFilename = filename ??
          'file_${DateTime.now().millisecondsSinceEpoch}${path.extension(url)}';
      final filePath = path.join(tempDir.path, finalFilename);

      final file = File(filePath);
      await file.writeAsBytes(response.data as List<int>);

      AppLogger.success('下载', '文件已保存: $filePath');
      return file;
    } catch (e) {
      AppLogger.error('下载', '文件下载失败', e, StackTrace.current);
      throw Exception('文件下载错误: $e');
    }
  }
}
