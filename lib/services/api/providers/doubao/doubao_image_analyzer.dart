import 'package:dio/dio.dart';
import '../../../api_config_service.dart';
import '../../contracts/image_analyzer_provider.dart';
import '../../core/api_client.dart';
import '../../core/api_response.dart';
import '../../../../utils/app_logger.dart';

/// 豆包 ARK 图片分析 Provider
/// 
/// 使用豆包 ARK API 进行图片分析和角色特征提取。
class DoubaoImageAnalyzer implements ImageAnalyzerProvider {
  late Dio _dio;
  
  /// 豆包模型 ID
  static const String _model = 'doubao-seed-1-8-preview-251115';
  
  /// 角色特征分析提示词
  static const String _characterAnalysisPrompt = '''
请仔细观察这张图片，提取其中主要角色或人物的详细特征描述。

请按照以下格式返回（只返回描述，不要其他内容）：

**外观特征**：[详细描述角色的外观，包括：发型、发色、面部特征、眼睛颜色、皮肤状态、体型等]

**穿着打扮**：[描述角色的服装风格、颜色、配饰等]

**姿态表情**：[描述角色的姿态、表情、气质等]

**整体风格**：[一句话总结这个角色的整体视觉风格]

请确保描述足够详细，以便后续可以根据这些描述生成一致的角色形象。
''';

  DoubaoImageAnalyzer() {
    _dio = ApiClient.createDoubaoClient(
      apiKeyProvider: () => ApiConfigService.getDoubaoApiKey(),
    );
  }
  
  /// 用于测试的构造函数，允许注入自定义 Dio 实例
  DoubaoImageAnalyzer.withDio(this._dio);

  @override
  Future<String> analyzeImageForCharacter(
    String imageBase64, {
    String mimeType = 'image/jpeg',
  }) async {
    try {
      final apiKey = ApiConfigService.getDoubaoApiKey();
      if (apiKey.isEmpty) {
        throw ApiError.configError('豆包 API Key');
      }

      // 豆包 ARK API 使用 OpenAI 兼容格式
      final requestData = {
        'model': _model,
        'messages': [
          {
            'role': 'user',
            'content': [
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:$mimeType;base64,$imageBase64',
                },
              },
              {
                'type': 'text',
                'text': _characterAnalysisPrompt,
              },
            ],
          },
        ],
      };

      AppLogger.info('豆包-ARK', '开始分析图片特征...');

      final response = await _dio.post(
        '/chat/completions',
        data: requestData,
      );

      // 解析响应（OpenAI 兼容格式）
      final choices = response.data['choices'] as List?;
      if (choices == null || choices.isEmpty) {
        AppLogger.error('豆包-ARK', '响应格式错误：没有 choices', null, StackTrace.current);
        throw ApiError.parseError('图片分析响应格式错误');
      }

      final firstChoice = choices[0] as Map<String, dynamic>?;
      final message = firstChoice?['message'] as Map<String, dynamic>?;
      final content = message?['content'] as String?;

      if (content == null || content.isEmpty) {
        AppLogger.error('豆包-ARK', '图片分析响应为空', null, StackTrace.current);
        throw ApiError.parseError('图片分析响应为空');
      }

      AppLogger.success('豆包-ARK', '图片分析完成');
      return content;
    } on DioException catch (e) {
      final error = e.error;
      if (error is ApiError) {
        throw error;
      }
      AppLogger.error('豆包-ARK', '图片分析失败', e, StackTrace.current);
      throw ApiError(
        code: 'DOUBAO_ERROR',
        message: '图片分析失败: ${e.message}',
      );
    } catch (e) {
      if (e is ApiError) rethrow;
      AppLogger.error('豆包-ARK', '图片分析失败', e, StackTrace.current);
      throw ApiError(
        code: 'DOUBAO_ERROR',
        message: '图片分析失败: $e',
      );
    }
  }

  @override
  void dispose() {
    _dio.close();
  }
}
