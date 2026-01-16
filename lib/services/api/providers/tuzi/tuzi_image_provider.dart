import 'package:dio/dio.dart';
import '../../../api_config_service.dart';
import '../../contracts/image_provider.dart';
import '../../core/api_client.dart';
import '../../core/api_response.dart';
import '../../../../models/character_sheet.dart';
import '../../../../utils/app_logger.dart';

/// Tuzi 图片生成 Provider
/// 
/// 使用 Tuzi API (Gemini) 进行图片生成，支持文生图和图生图。
class TuziImageProvider implements ImageGeneratorProvider {
  late Dio _dio;
  
  /// Mock 开关配置（可从外部配置注入）
  final bool useMock;
  
  /// Mock 图片 URL
  static const String mockImageUrl = 
      'https://pro.filesystem.site/cdn/20251231/068472ac4cc0ac7a4a8bdb3dcfb693.jpeg';
  
  /// 模型配置
  static const String imageModel = 'gemini-2.5-flash-image-vip';
  static const String chatImageModel = 'gpt-4o-image-vip';

  TuziImageProvider({this.useMock = false}) {
    _dio = ApiClient.createTuziImageClient(
      apiKeyProvider: () => ApiConfigService.getImageApiKey(),
    );
  }
  
  /// 用于测试的构造函数
  TuziImageProvider.withDio(this._dio, {this.useMock = false});

  @override
  Future<String> generateImage({
    required String prompt,
    List<String>? referenceImages,
  }) async {
    if (useMock) {
      AppLogger.warn('图片生成', '🧪 使用 Mock 模式');
      await Future.delayed(const Duration(milliseconds: 500));
      return mockImageUrl;
    }

    return _generateImageWithRetry(prompt, referenceImages: referenceImages);
  }

  /// 带重试机制的图片生成
  Future<String> _generateImageWithRetry(
    String prompt, {
    List<String>? referenceImages,
    int retryCount = 0,
  }) async {
    try {
      final requestData = <String, dynamic>{
        'model': imageModel,
        'prompt': prompt,
        'n': 1,
        'response_format': 'url',
        'size': '1024x1024',
      };

      if (referenceImages != null && referenceImages.isNotEmpty) {
        requestData['image'] = referenceImages;
        AppLogger.info('图片生成', '图生图模式，参考图数量: ${referenceImages.length}');
      }

      AppLogger.info('图片生成', '开始生成图片: $prompt');

      final response = await _dio.post(
        '/v1/images/generations',
        data: requestData,
        options: Options(
          sendTimeout: const Duration(seconds: 500),
          receiveTimeout: const Duration(seconds: 500),
        ),
      );

      final dataList = response.data['data'] as List?;
      if (dataList == null || dataList.isEmpty) {
        throw ApiError.parseError('图片生成响应中没有 data 数组');
      }

      final firstImage = dataList[0] as Map<String, dynamic>?;
      final imageUrl = firstImage?['url'] as String?;
      
      if (imageUrl == null || imageUrl.isEmpty) {
        throw ApiError.parseError('图片生成响应中 URL 为空');
      }

      AppLogger.success('图片生成', '成功生成图片: $imageUrl');
      return imageUrl;
    } on DioException catch (e) {
      // 检查是否是内容安全检查错误
      final errorData = e.response?.data;
      if (errorData is Map && retryCount == 0) {
        final message = errorData['message']?.toString() ?? '';
        if (message.contains('UNSAFE_GENERATION') || message.contains('generation_failed')) {
          AppLogger.warn('图片生成', '触发内容安全检查，正在调整提示词并重试...');
          final sanitizedPrompt = _sanitizePrompt(prompt);
          return _generateImageWithRetry(
            sanitizedPrompt,
            referenceImages: referenceImages,
            retryCount: retryCount + 1,
          );
        }
      }
      
      AppLogger.error('图片生成', '生成失败', e, StackTrace.current);
      throw ApiError(code: 'IMAGE_ERROR', message: '图片生成失败: ${e.message}');
    } catch (e) {
      if (e is ApiError) rethrow;
      AppLogger.error('图片生成', '生成失败', e, StackTrace.current);
      throw ApiError(code: 'IMAGE_ERROR', message: '图片生成失败: $e');
    }
  }

  @override
  Future<String> generateImageWithCharacterReference({
    required String prompt,
    required List<String> characterImageUrls,
  }) async {
    if (useMock) {
      AppLogger.warn('图生图(角色)', '🧪 使用 Mock 模式');
      await Future.delayed(const Duration(milliseconds: 500));
      return mockImageUrl;
    }

    AppLogger.info('图生图(角色)', '开始生成，参考图数量: ${characterImageUrls.length}');

    try {
      // 构建 content 数组：文本 + 多张参考图
      final List<Map<String, dynamic>> contentItems = [
        {'type': 'text', 'text': prompt},
      ];

      for (final imageUrl in characterImageUrls) {
        if (imageUrl.isNotEmpty) {
          contentItems.add({
            'type': 'image_url',
            'image_url': {'url': imageUrl},
          });
        }
      }

      final requestBody = {
        'model': chatImageModel,
        'stream': false,
        'messages': [
          {'role': 'user', 'content': contentItems}
        ],
      };

      final response = await _dio.post(
        '/v1/chat/completions',
        data: requestBody,
      );

      if (response.statusCode == 200) {
        final choices = response.data['choices'] as List?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']['content'];
          final imageUrl = _extractImageUrl(content);
          
          if (imageUrl != null) {
            AppLogger.success('图生图(角色)', '图片生成成功: $imageUrl');
            return imageUrl;
          }
        }
      }

      throw ApiError.parseError('响应中未找到图片 URL');
    } catch (e) {
      if (e is ApiError) rethrow;
      AppLogger.error('图生图(角色)', '生成失败: $e', e, StackTrace.current);
      
      // 降级到文本生成模式
      AppLogger.warn('图生图(角色)', '降级到文本生成模式');
      return generateImage(prompt: prompt);
    }
  }

  @override
  Future<CharacterSheet> generateCharacterSheets({
    required String characterName,
    required String description,
    List<String>? referenceImages,
    void Function(double progress, String message)? onProgress,
  }) async {
    AppLogger.info('角色三视图', '开始生成角色 $characterName 的组合三视图');

    if (useMock) {
      AppLogger.warn('角色三视图', '🧪 使用 Mock 模式');
      onProgress?.call(0.0, '准备生成角色组合三视图...');
      await Future.delayed(const Duration(milliseconds: 500));
      onProgress?.call(0.5, '生成组合三视图...');
      await Future.delayed(const Duration(milliseconds: 500));

      final sheet = CharacterSheet(
        id: 'char_${DateTime.now().millisecondsSinceEpoch}',
        characterId: 'char_${characterName.hashCode}',
        characterName: characterName,
        description: description,
        role: '主角',
        combinedViewUrl: mockImageUrl,
        status: CharacterSheetStatus.completed,
      );

      onProgress?.call(1.0, '角色组合三视图生成完成！');
      return sheet;
    }

    final sheetId = 'char_${DateTime.now().millisecondsSinceEpoch}';
    final characterId = 'char_${characterName.hashCode}';

    onProgress?.call(0.0, '准备生成角色组合三视图...');

    try {
      onProgress?.call(0.2, '生成组合三视图...');
      final combinedPrompt = _buildCombinedViewPrompt(description);
      final combinedUrl = await generateImage(
        prompt: combinedPrompt,
        referenceImages: referenceImages,
      );

      final completedSheet = CharacterSheet(
        id: sheetId,
        characterId: characterId,
        characterName: characterName,
        description: description,
        role: '主角',
        combinedViewUrl: combinedUrl,
        status: CharacterSheetStatus.completed,
      );

      onProgress?.call(1.0, '角色组合三视图生成完成！');
      AppLogger.success('角色三视图', '角色 $characterName 的组合三视图生成完成');

      return completedSheet;
    } catch (e) {
      AppLogger.error('角色三视图', '生成角色组合三视图失败', e, StackTrace.current);
      throw ApiError(code: 'CHARACTER_SHEET_ERROR', message: '角色组合三视图生成失败: $e');
    }
  }

  /// 从响应内容中提取图片 URL
  String? _extractImageUrl(dynamic content) {
    if (content is String) {
      if (content.startsWith('http')) {
        return content;
      }
      
      // 匹配 markdown 图片格式
      final markdownMatch = RegExp(r'!\[.*?\]\((https://pro\.filesystem\.site/cdn/[^\)]+)\)')
          .firstMatch(content);
      if (markdownMatch != null) return markdownMatch.group(1);
      
      // 匹配 CDN URL
      final cdnMatch = RegExp(r'https://pro\.filesystem\.site/cdn/[^\s\])"]+')
          .firstMatch(content);
      if (cdnMatch != null) return cdnMatch.group(0);
      
      // 匹配任意 URL
      final urlMatch = RegExp(r'https?://[^\s\])"]+').firstMatch(content);
      if (urlMatch != null && !urlMatch.group(0)!.contains('asyncdata.net/web')) {
        return urlMatch.group(0);
      }
    } else if (content is List) {
      for (final item in content) {
        if (item['type'] == 'image_url') {
          return item['image_url']?['url'];
        }
      }
    }
    return null;
  }

  /// 构建组合三视图的提示词
  String _buildCombinedViewPrompt(String description) {
    final baseDesc = description.isNotEmpty
        ? description
        : 'A character in anime/manga style';

    return '''
Character turnaround sheet with three views side by side:
LEFT: Front view (facing forward)
CENTER: Side view (profile, facing right)
RIGHT: Back view (showing the back)

Character: $baseDesc

Layout: Three full body shots arranged horizontally in a single image
Style: anime/manga art style, clean line art, flat colors, professional character design sheet
Quality: high quality, detailed, 4k, consistent proportions across all views
Background: plain white or light gray background
Composition: all three views same size, equal spacing, full body visible, neutral standing pose
'''.trim();
  }

  /// 清理提示词
  String _sanitizePrompt(String prompt) {
    final sanitized = prompt
        .replaceAll(RegExp(r'\b(sexy|nude|naked|breast|underwear|lingerie)\b', caseSensitive: false), 'beautiful')
        .replaceAll(RegExp(r'\b(violence|blood|kill|death|weapon|gore)\b', caseSensitive: false), 'dramatic')
        .replaceAll(RegExp(r'\b(disturbing|shocking|offensive)\b', caseSensitive: false), 'artistic')
        .replaceAll(RegExp(r'\b(highly detailed|extreme|intense|anatomically correct)\b', caseSensitive: false), 'detailed')
        .trim();

    return sanitized.isEmpty
        ? 'Beautiful artistic scene, professional photography, high quality'
        : '$sanitized, professional photography, high quality';
  }

  @override
  void dispose() {
    _dio.close();
  }
}
