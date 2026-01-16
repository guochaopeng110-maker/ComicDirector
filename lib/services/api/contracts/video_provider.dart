import '../../../models/agent_command.dart';

/// 视频生成 Provider 抽象接口
/// 
/// 定义视频生成功能的统一接口，支持不同厂商实现。
abstract class VideoProvider {
  /// 生成视频
  /// 
  /// [prompt] 运动描述提示词
  /// [imageUrls] 参考图片 URL 列表
  /// [seconds] 视频时长
  /// [model] 模型名称
  /// [size] 视频尺寸
  /// [sanitizePrompt] 是否清理提示词
  /// 
  /// 返回视频生成响应（包含任务ID或直接结果）
  Future<VideoGenerationResponse> generateVideo({
    required String prompt,
    List<String> imageUrls = const [],
    String seconds = '10',
    String model = 'veo3.1-components',
    String size = '1280x720',
    bool sanitizePrompt = false,
  });

  /// 轮询视频生成状态
  /// 
  /// [taskId] 生成任务 ID
  /// [timeout] 超时时间
  /// [interval] 轮询间隔
  /// [onProgress] 进度回调 (progress: 0-100, status: 状态)
  /// [isCancelled] 取消检查回调
  /// 
  /// 返回完成状态的视频生成响应
  Future<VideoGenerationResponse> pollVideoStatus({
    required String taskId,
    Duration timeout = const Duration(minutes: 10),
    Duration interval = const Duration(seconds: 2),
    void Function(int progress, String status)? onProgress,
    bool Function()? isCancelled,
  });

  /// 安全重写视频提示词
  /// 
  /// [originalPrompt] 原始提示词
  /// [sceneNarration] 场景旁白（提供上下文）
  /// 返回安全的提示词版本
  Future<String> rewriteVideoPromptForSafety({
    required String originalPrompt,
    required String sceneNarration,
  });

  /// 释放资源
  void dispose() {}
}
