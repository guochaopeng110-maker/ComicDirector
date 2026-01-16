import 'package:dio/dio.dart';
import '../interceptors/auth_interceptor.dart';
import '../interceptors/error_interceptor.dart';
import '../interceptors/logging_interceptor.dart';

/// API 端点配置
class ApiEndpoints {
  /// 智谱 GLM API
  static const String zhipu = 'https://open.bigmodel.cn/api/paas/v4';
  
  /// Tuzi API (图像 & 视频)
  static const String tuzi = 'https://api.ourzhishi.top';
  
  /// 豆包 ARK API
  static const String doubao = 'https://ark.cn-beijing.volces.com/api/v3';
}

/// API 客户端封装
/// 
/// 提供统一的 HTTP 客户端创建和管理功能，
/// 支持不同厂商的 API 配置。
class ApiClient {
  static const Duration defaultConnectTimeout = Duration(seconds: 30);
  static const Duration defaultReceiveTimeout = Duration(seconds: 60);

  /// 创建通用 Dio 实例
  /// 
  /// [baseUrl] API 基础 URL
  /// [apiKeyProvider] 获取 API Key 的回调函数
  /// [connectTimeout] 连接超时时间
  /// [receiveTimeout] 接收超时时间
  /// [enableLogging] 是否启用日志
  static Dio createDio({
    required String baseUrl,
    required String Function() apiKeyProvider,
    Duration connectTimeout = defaultConnectTimeout,
    Duration receiveTimeout = defaultReceiveTimeout,
    bool enableLogging = true,
  }) {
    final dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
      headers: {
        'Content-Type': 'application/json',
      },
    ));

    // 添加认证拦截器
    dio.interceptors.add(AuthInterceptor(apiKeyProvider: apiKeyProvider));

    // 添加错误处理拦截器
    dio.interceptors.add(ErrorInterceptor());

    // 添加日志拦截器
    if (enableLogging) {
      dio.interceptors.add(ApiLoggingInterceptor());
    }

    return dio;
  }

  /// 创建智谱 GLM API 客户端
  static Dio createZhipuClient({
    required String Function() apiKeyProvider,
    bool enableLogging = true,
  }) {
    return createDio(
      baseUrl: ApiEndpoints.zhipu,
      apiKeyProvider: apiKeyProvider,
      enableLogging: enableLogging,
    );
  }

  /// 创建 Tuzi 视频生成 API 客户端
  static Dio createTuziVideoClient({
    required String Function() apiKeyProvider,
    bool enableLogging = true,
  }) {
    return createDio(
      baseUrl: ApiEndpoints.tuzi,
      apiKeyProvider: apiKeyProvider,
      enableLogging: enableLogging,
    );
  }

  /// 创建 Tuzi 图像生成 API 客户端
  static Dio createTuziImageClient({
    required String Function() apiKeyProvider,
    bool enableLogging = true,
  }) {
    return createDio(
      baseUrl: ApiEndpoints.tuzi,
      apiKeyProvider: apiKeyProvider,
      enableLogging: enableLogging,
    );
  }

  /// 创建豆包 ARK API 客户端
  static Dio createDoubaoClient({
    required String Function() apiKeyProvider,
    bool enableLogging = true,
  }) {
    return createDio(
      baseUrl: ApiEndpoints.doubao,
      apiKeyProvider: apiKeyProvider,
      enableLogging: enableLogging,
    );
  }
}
