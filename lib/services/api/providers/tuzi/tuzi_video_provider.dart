import 'package:dio/dio.dart';
import '../../../api_config_service.dart';
import '../../contracts/video_provider.dart';
import '../../core/api_client.dart';
import '../../core/api_response.dart';
import '../../../../models/agent_command.dart';
import '../../../../utils/app_logger.dart';

/// Tuzi 视频生成 Provider
/// 
/// 使用 Tuzi Sora API 进行视频生成，支持异步任务模式。
class TuziVideoProvider implements VideoProvider {
  late Dio _dio;
  
  /// Mock 开关配置
  final bool useMock;
  
  /// Mock 视频 URL
  static const String mockVideoUrl = 
      'https://pro.filesystem.site/cdn/20251230/ffde0eb47dcae1aece1dbe9dfe7c24.mp4';
  
  /// 模型配置
  static const String defaultModel = 'veo3.1-components';

  TuziVideoProvider({this.useMock = false}) {
    _dio = ApiClient.createTuziVideoClient(
      apiKeyProvider: () => ApiConfigService.getVideoApiKey(),
    );
  }
  
  /// 用于测试的构造函数
  TuziVideoProvider.withDio(this._dio, {this.useMock = false});

  @override
  Future<VideoGenerationResponse> generateVideo({
    required String prompt,
    List<String> imageUrls = const [],
    String seconds = '10',
    String model = 'veo3.1-components',
    String size = '1280x720',
    bool sanitizePrompt = false,
  }) async {
    final finalPrompt = sanitizePrompt ? _sanitizeVideoPrompt(prompt) : prompt;

    if (useMock) {
      AppLogger.warn('视频生成', '🧪 使用 Mock 模式');
      await Future.delayed(const Duration(seconds: 2));
      return VideoGenerationResponse(
        id: 'mock_task_${DateTime.now().millisecondsSinceEpoch}',
        object: 'video',
        model: model,
        status: 'completed',
        progress: 100,
        createdAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        seconds: seconds,
        videoUrl: mockVideoUrl,
      );
    }

    try {
      AppLogger.info('视频生成', '开始生成视频: $finalPrompt, 时长: ${seconds}秒');
      AppLogger.info('视频生成', '参考图数量: ${imageUrls.length}');

      // 使用 FormData（API 要求 multipart/form-data）
      final formData = FormData.fromMap({
        'model': model,
        'prompt': finalPrompt,
        'seconds': seconds,
        'size': size,
        'watermark': 'false',
      });

      // 添加参考图
      for (final imageUrl in imageUrls) {
        formData.fields.add(MapEntry('input_reference', imageUrl));
      }

      final response = await _dio.post('/v1/videos', data: formData);
      final result = VideoGenerationResponse.fromJson(response.data);

      if (result.isCompleted && result.hasVideoUrl) {
        AppLogger.success('视频生成', '视频生成成功: ${result.videoUrl}');
      } else if (result.isFailed) {
        AppLogger.error('视频生成', '视频生成失败: ${result.error}', null, StackTrace.current);
      } else {
        AppLogger.info('视频生成', '任务已提交: ${result.id}, 状态: ${result.status}');
      }

      return result;
    } catch (e) {
      AppLogger.error('视频生成', '生成视频失败', e, StackTrace.current);
      throw ApiError(code: 'VIDEO_ERROR', message: '视频生成错误: $e');
    }
  }

  @override
  Future<VideoGenerationResponse> pollVideoStatus({
    required String taskId,
    Duration timeout = const Duration(minutes: 10),
    Duration interval = const Duration(seconds: 2),
    void Function(int progress, String status)? onProgress,
    bool Function()? isCancelled,
  }) async {
    if (useMock) {
      AppLogger.warn('视频轮询', '🧪 Mock 模式，模拟轮询过程');
      for (int progress = 0; progress <= 100; progress += 25) {
        if (isCancelled?.call() == true) {
          throw ApiError(code: 'CANCELLED', message: '操作已取消');
        }
        await Future.delayed(const Duration(milliseconds: 500));
        onProgress?.call(progress, 'in_progress');
      }
      return VideoGenerationResponse(
        id: taskId,
        object: 'video',
        model: defaultModel,
        status: 'completed',
        progress: 100,
        createdAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        seconds: '10',
        videoUrl: mockVideoUrl,
      );
    }

    final startTime = DateTime.now();
    AppLogger.info('视频轮询', '开始轮询任务: $taskId');

    try {
      while (true) {
        if (isCancelled?.call() == true) {
          AppLogger.warn('视频轮询', '用户取消操作');
          throw ApiError(code: 'CANCELLED', message: '操作已取消');
        }

        if (DateTime.now().difference(startTime) > timeout) {
          throw ApiError(
            code: 'TIMEOUT',
            message: '视频生成超时（超过 ${timeout.inMinutes} 分钟）',
          );
        }

        final response = await _dio.get('/v1/videos/$taskId');
        final result = VideoGenerationResponse.fromJson(response.data);

        AppLogger.info('视频轮询', '状态: ${result.status}, 进度: ${result.progress ?? 0}%');
        onProgress?.call(result.progress ?? 0, result.status ?? 'unknown');

        if (result.isCompleted) {
          if (result.hasVideoUrl) {
            AppLogger.success('视频轮询', '视频生成完成: ${result.videoUrl}');
            return result;
          } else {
            throw ApiError(code: 'NO_URL', message: '任务已完成但没有视频 URL');
          }
        }

        if (result.isFailed) {
          throw ApiError(
            code: 'GENERATION_FAILED',
            message: '视频生成失败: ${result.error ?? "未知错误"}',
          );
        }

        // 分片等待以更快响应取消
        const waitSteps = 5;
        for (int i = 0; i < waitSteps; i++) {
          await Future.delayed(interval ~/ waitSteps);
          if (isCancelled?.call() == true) {
            throw ApiError(code: 'CANCELLED', message: '操作已取消');
          }
        }
      }
    } catch (e) {
      if (e is ApiError) rethrow;
      AppLogger.error('视频轮询', '轮询失败', e, StackTrace.current);
      throw ApiError(code: 'POLL_ERROR', message: '视频轮询失败: $e');
    }
  }

  @override
  Future<String> rewriteVideoPromptForSafety({
    required String originalPrompt,
    required String sceneNarration,
  }) async {
    // 简单实现：使用规则清理
    AppLogger.info('提示词重写', '使用规则清理提示词');
    return _sanitizeVideoPrompt(originalPrompt);
  }

  /// 清理视频提示词
  String _sanitizeVideoPrompt(String prompt) {
    String sanitized = prompt;

    // 移除危险词汇
    final dangerousPatterns = [
      r'lightning\s+effects?',
      r'glowing\s+(eyes|hands|body)',
      r'electric\s+\w+',
      r'energy\s+swirl',
      r'explosion',
      r'fire\s+\w+',
      r'violent?\s+\w+',
      r'attack\s+\w+',
      r'battle\s+\w+',
      r'fight\s+\w+',
      r'weapon',
      r'fierce',
      r'intense',
    ];

    for (final pattern in dangerousPatterns) {
      sanitized = sanitized.replaceAll(RegExp(pattern, caseSensitive: false), 'gentle');
    }

    // 替换为积极词汇
    final replacements = {
      'lightning': 'soft light',
      'glowing': 'bright',
      'energy': 'atmosphere',
      'powerful': 'beautiful',
      'strong': 'elegant',
      'fierce': 'calm',
      'intense': 'warm',
      'dramatic': 'peaceful',
      'dynamic': 'smooth',
    };

    for (final entry in replacements.entries) {
      sanitized = sanitized.replaceAll(
        RegExp(entry.key, caseSensitive: false),
        entry.value,
      );
    }

    return 'Peaceful anime style scene. $sanitized. Calm and positive atmosphere.';
  }

  @override
  void dispose() {
    _dio.close();
  }
}
