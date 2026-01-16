import '../core/api_response.dart';

/// 剧本生成 Provider 抽象接口
/// 
/// 定义剧本生成功能的统一接口，支持不同厂商实现。
abstract class ScreenplayProvider {
  /// 生成漫剧剧本
  /// 
  /// [userPrompt] 用户的创意描述
  /// [characterAnalysis] 角色分析结果（可选，用于保持一致性）
  /// [previousFeedback] 之前的反馈（可选，用于迭代改进）
  /// [isDrama] 是否为漫剧模式
  /// [sceneCount] 场景数量配置
  /// 
  /// 返回流式响应，最终内容为 JSON 格式的剧本
  Stream<GLMStreamChunk> generateScreenplay({
    required String userPrompt,
    String? characterAnalysis,
    String? previousFeedback,
    bool isDrama = false,
    int sceneCount = 6,
  });

  /// 解析剧本 JSON
  /// 
  /// [jsonContent] 原始 JSON 字符串
  /// 返回解析后的剧本数据
  Map<String, dynamic>? parseScreenplayJson(String jsonContent);

  /// 释放资源
  void dispose() {}
}
