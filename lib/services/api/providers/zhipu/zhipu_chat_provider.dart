import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../api_config_service.dart';
import '../../contracts/chat_provider.dart';
import '../../core/api_client.dart';
import '../../core/api_response.dart';
import '../../prompts/glm_prompts.dart';
import '../../../../utils/app_logger.dart';

/// 智谱 GLM Chat Provider
/// 
/// 使用智谱 GLM-4.7 模型进行流式聊天。
class ZhipuChatProvider implements ChatProvider {
  late Dio _dio;
  
  /// 是否启用 thinking 模式
  final bool useThinkingMode;
  
  /// 模型名称
  static const String modelName = 'glm-4.7';

  ZhipuChatProvider({this.useThinkingMode = true}) {
    _dio = ApiClient.createZhipuClient(
      apiKeyProvider: () => ApiConfigService.getZhipuApiKey(),
    );
  }
  
  /// 用于测试的构造函数
  ZhipuChatProvider.withDio(this._dio, {this.useThinkingMode = true});

  @override
  Stream<GLMStreamChunk> chat({
    required String message,
    List<Map<String, dynamic>>? conversationHistory,
    String? systemPrompt,
  }) async* {
    try {
      final prompt = systemPrompt ?? glmChatPrompt;
      
      final messages = <Map<String, dynamic>>[
        {'role': 'system', 'content': prompt},
      ];

      // 添加历史对话
      if (conversationHistory != null) {
        messages.addAll(conversationHistory);
      }

      // 添加当前消息
      messages.add({'role': 'user', 'content': message});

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

      AppLogger.info('GLM-Chat', '使用模型: $modelName');

      final response = await _dio.post<ResponseBody>(
        '/chat/completions',
        data: requestData,
        options: Options(responseType: ResponseType.stream),
      );

      final contentBuffer = StringBuffer();
      final thinkingBuffer = StringBuffer();
      String incompleteLine = '';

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
              AppLogger.success('GLM-Chat', '流式响应完成');
              return;
            }
            try {
              final json = jsonDecode(data);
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
              // 忽略解析错误
            }
          }
        }
      }

      if (contentBuffer.isEmpty && thinkingBuffer.isEmpty) {
        yield GLMStreamChunk(type: GLMStreamType.content, text: '');
      }
    } catch (e) {
      AppLogger.error('聊天', 'API 调用失败', e, StackTrace.current);
      throw ApiError(code: 'CHAT_ERROR', message: '聊天错误: $e');
    }
  }

  @override
  Stream<GLMStreamChunk> chatWithImage({
    required String message,
    required String imageBase64,
    String mimeType = 'image/jpeg',
    List<Map<String, dynamic>>? conversationHistory,
    String? systemPrompt,
  }) async* {
    // 智谱 GLM-4.7 不直接支持图片，需要使用 glm-4v 模型
    // 这里暂时抛出未实现错误，实际项目中需要切换模型或使用其他方式处理
    throw ApiError(
      code: 'NOT_IMPLEMENTED',
      message: 'GLM-4.7 不支持图片聊天，请使用 glm-4v 或其他视觉模型',
    );
  }

  @override
  void dispose() {
    _dio.close();
  }
}
