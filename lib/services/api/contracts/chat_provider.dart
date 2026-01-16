import '../core/api_response.dart';

/// 聊天 Provider 抽象接口
/// 
/// 定义聊天功能的统一接口，支持不同厂商实现。
abstract class ChatProvider {
  /// 普通聊天
  /// 
  /// [message] 用户当前的文本消息
  /// [conversationHistory] 对话历史，每条消息包含 'role' 和 'content' 字段
  /// [systemPrompt] 可选的自定义系统提示词
  /// 返回流式响应，包含思考过程和最终内容
  Stream<GLMStreamChunk> chat({
    required String message,
    List<Map<String, dynamic>>? conversationHistory,
    String? systemPrompt,
  });

  /// 支持图片的聊天
  /// 
  /// [message] 用户当前的文本消息
  /// [imageBase64] 用户上传的图片（base64 格式，纯 base64 不带前缀）
  /// [mimeType] 图片的 MIME 类型（如 image/jpeg, image/png）
  /// [conversationHistory] 之前的对话历史
  /// [systemPrompt] 可选的自定义系统提示词
  Stream<GLMStreamChunk> chatWithImage({
    required String message,
    required String imageBase64,
    String mimeType = 'image/jpeg',
    List<Map<String, dynamic>>? conversationHistory,
    String? systemPrompt,
  });

  /// 释放资源
  void dispose() {}
}
