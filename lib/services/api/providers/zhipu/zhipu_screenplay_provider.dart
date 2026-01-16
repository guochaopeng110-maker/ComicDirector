import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../api_config_service.dart';
import '../../contracts/screenplay_provider.dart';
import '../../core/api_client.dart';
import '../../core/api_response.dart';
import '../../prompts/glm_prompts.dart';
import '../../prompts/drama_prompts.dart';
import '../../../../utils/app_logger.dart';

/// 智谱 GLM 剧本生成 Provider
/// 
/// 使用智谱 GLM-4.7 模型生成剧本。
class ZhipuScreenplayProvider implements ScreenplayProvider {
  late Dio _dio;
  
  /// 是否启用 thinking 模式
  final bool useThinkingMode;
  
  /// 模型名称
  static const String modelName = 'glm-4.7';

  ZhipuScreenplayProvider({this.useThinkingMode = true}) {
    _dio = ApiClient.createZhipuClient(
      apiKeyProvider: () => ApiConfigService.getZhipuApiKey(),
    );
  }
  
  /// 用于测试的构造函数
  ZhipuScreenplayProvider.withDio(this._dio, {this.useThinkingMode = true});

  @override
  Stream<GLMStreamChunk> generateScreenplay({
    required String userPrompt,
    String? characterAnalysis,
    String? previousFeedback,
    bool isDrama = false,
    int sceneCount = 6,
  }) async* {
    try {
      // 选择合适的系统提示词
      final systemPrompt = isDrama ? dramaScreenplayPrompt : glmScreenplayPrompt;
      
      // 构建增强的提示词
      String enhancedPrompt = userPrompt;

      if (characterAnalysis != null && characterAnalysis.isNotEmpty) {
        enhancedPrompt = '''
用户需求：$enhancedPrompt

用户提供的参考图片角色特征分析：
$characterAnalysis

请基于以上角色特征，确保生成的场景中角色描述与此特征保持一致。
''';
      }

      if (previousFeedback != null && previousFeedback.isNotEmpty) {
        enhancedPrompt = '''
$enhancedPrompt

之前生成有以下问题需要改进：
$previousFeedback

请重新生成，解决上述问题。
''';
      }

      // 如果是漫剧模式，添加场景数量要求
      if (isDrama) {
        enhancedPrompt = '''
$enhancedPrompt

请生成正好 $sceneCount 个场景的漫剧剧本。
''';
      }

      final messages = [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': enhancedPrompt},
      ];

      final requestData = <String, dynamic>{
        'model': modelName,
        'messages': messages,
        'stream': true,
        'max_tokens': 65536,
        'temperature': 1.0,
      };

      if (useThinkingMode) {
        requestData['thinking'] = {'type': 'enabled'};
      }

      AppLogger.info('剧本生成', '开始生成${isDrama ? "漫剧" : "短视频"}剧本');

      final response = await _dio.post<ResponseBody>(
        '/chat/completions',
        data: requestData,
        options: Options(responseType: ResponseType.stream),
      );

      final contentBuffer = StringBuffer();
      final thinkingBuffer = StringBuffer();
      String incompleteLine = '';
      int chunkCount = 0;

      await for (final chunk in response.data!.stream) {
        final chunkStr = utf8.decode(chunk, allowMalformed: true);
        final fullData = incompleteLine + chunkStr;
        final lines = fullData.split('\n');
        incompleteLine = lines.removeLast();

        for (final line in lines) {
          if (line.trim().isEmpty) continue;

          if (line.startsWith('data: ')) {
            final data = line.substring(6);
            if (data.trim() == '[DONE]') {
              AppLogger.success('剧本生成', '生成完成，共 $chunkCount 个 chunk');
              return;
            }
            try {
              final json = jsonDecode(data);
              chunkCount++;

              final delta = json['choices']?[0]?['delta'];
              if (delta == null) continue;

              final reasoningContent = delta['reasoning_content'] as String?;
              final content = delta['content'] as String?;

              if (reasoningContent != null && reasoningContent.isNotEmpty) {
                thinkingBuffer.write(reasoningContent);
                yield GLMStreamChunk(type: GLMStreamType.thinking, text: reasoningContent);
              }

              if (content != null && content.isNotEmpty) {
                contentBuffer.write(content);
                yield GLMStreamChunk(type: GLMStreamType.content, text: content);
              }
            } catch (e) {
              AppLogger.warn('剧本生成', '解析流式数据失败: $e');
            }
          }
        }
      }

      // 处理残留行
      if (incompleteLine.trim().isNotEmpty && incompleteLine.startsWith('data: ')) {
        final data = incompleteLine.substring(6);
        if (data.trim() != '[DONE]') {
          try {
            final json = jsonDecode(data);
            final delta = json['choices']?[0]?['delta'];
            if (delta != null) {
              final reasoningContent = delta['reasoning_content'] as String?;
              final content = delta['content'] as String?;
              if (reasoningContent != null && reasoningContent.isNotEmpty) {
                yield GLMStreamChunk(type: GLMStreamType.thinking, text: reasoningContent);
              }
              if (content != null && content.isNotEmpty) {
                yield GLMStreamChunk(type: GLMStreamType.content, text: content);
              }
            }
          } catch (_) {}
        }
      }

      if (contentBuffer.isEmpty && thinkingBuffer.isEmpty) {
        AppLogger.warn('剧本生成', '流式响应为空');
        yield GLMStreamChunk(type: GLMStreamType.content, text: '');
      }
    } catch (e) {
      AppLogger.error('剧本生成', 'API 调用失败', e, StackTrace.current);
      throw ApiError(code: 'SCREENPLAY_ERROR', message: '剧本生成错误: $e');
    }
  }

  @override
  Map<String, dynamic>? parseScreenplayJson(String content) {
    try {
      // 尝试直接解析
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (_) {
      // 尝试提取 JSON 块
      final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(content);
      if (jsonMatch != null) {
        try {
          return jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;
        } catch (_) {}
      }
      return null;
    }
  }

  @override
  void dispose() {
    _dio.close();
  }
}
