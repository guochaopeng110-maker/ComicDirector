/// API 响应封装
/// 
/// 统一的 API 响应模型，支持成功、失败和异常情况。
class ApiResponse<T> {
  final bool success;
  final T? data;
  final ApiError? error;
  final int? statusCode;

  const ApiResponse._({
    required this.success,
    this.data,
    this.error,
    this.statusCode,
  });

  /// 创建成功响应
  factory ApiResponse.success(T data, {int? statusCode}) {
    return ApiResponse._(
      success: true,
      data: data,
      statusCode: statusCode ?? 200,
    );
  }

  /// 创建失败响应
  factory ApiResponse.failure(ApiError error, {int? statusCode}) {
    return ApiResponse._(
      success: false,
      error: error,
      statusCode: statusCode,
    );
  }

  /// 创建异常响应
  factory ApiResponse.exception(Object exception, {StackTrace? stackTrace}) {
    return ApiResponse._(
      success: false,
      error: ApiError(
        code: 'EXCEPTION',
        message: exception.toString(),
        details: stackTrace?.toString(),
      ),
    );
  }

  /// 是否成功
  bool get isSuccess => success;

  /// 是否失败
  bool get isFailure => !success;

  /// 获取数据或抛出异常
  T get dataOrThrow {
    final d = data;
    if (d != null) return d;
    throw error ?? ApiError.unknown();
  }

  /// 获取数据或默认值
  T dataOrDefault(T defaultValue) => data ?? defaultValue;

  /// 映射数据
  ApiResponse<R> map<R>(R Function(T data) mapper) {
    final d = data;
    if (success && d != null) {
      return ApiResponse.success(mapper(d), statusCode: statusCode);
    }
    return ApiResponse._(
      success: false,
      error: error,
      statusCode: statusCode,
    );
  }

  /// 异步映射数据
  Future<ApiResponse<R>> asyncMap<R>(Future<R> Function(T data) mapper) async {
    final d = data;
    if (success && d != null) {
      final mapped = await mapper(d);
      return ApiResponse.success(mapped, statusCode: statusCode);
    }
    return ApiResponse._(
      success: false,
      error: error,
      statusCode: statusCode,
    );
  }
}

/// API 错误
class ApiError implements Exception {
  final String code;
  final String message;
  final String? details;
  final Map<String, dynamic>? metadata;

  const ApiError({
    required this.code,
    required this.message,
    this.details,
    this.metadata,
  });

  /// 未知错误
  factory ApiError.unknown([String? message]) {
    return ApiError(
      code: 'UNKNOWN',
      message: message ?? '未知错误',
    );
  }

  /// 网络错误
  factory ApiError.network([String? message]) {
    return ApiError(
      code: 'NETWORK_ERROR',
      message: message ?? '网络连接失败',
    );
  }

  /// 超时错误
  factory ApiError.timeout([String? message]) {
    return ApiError(
      code: 'TIMEOUT',
      message: message ?? '请求超时',
    );
  }

  /// 认证错误
  factory ApiError.unauthorized([String? message]) {
    return ApiError(
      code: 'UNAUTHORIZED',
      message: message ?? 'API Key 无效或已过期',
    );
  }

  /// 服务器错误
  factory ApiError.serverError(int statusCode, [String? message]) {
    return ApiError(
      code: 'SERVER_ERROR',
      message: message ?? '服务器错误 ($statusCode)',
      metadata: {'statusCode': statusCode},
    );
  }

  /// 解析错误
  factory ApiError.parseError([String? message]) {
    return ApiError(
      code: 'PARSE_ERROR',
      message: message ?? '响应解析失败',
    );
  }

  /// 配置错误
  factory ApiError.configError(String key) {
    return ApiError(
      code: 'CONFIG_ERROR',
      message: '$key 未配置，请在设置中配置',
      metadata: {'missingKey': key},
    );
  }

  @override
  String toString() => 'ApiError[$code]: $message';

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'message': message,
      if (details != null) 'details': details,
      if (metadata != null) 'metadata': metadata,
    };
  }
}

/// GLM 流式响应数据类型
enum GLMStreamType {
  /// 思考过程 (reasoning_content)
  thinking,
  
  /// 最终内容 (content)
  content,
}

/// GLM 流式响应块
class GLMStreamChunk {
  final GLMStreamType type;
  final String text;

  const GLMStreamChunk({
    required this.type,
    required this.text,
  });

  /// 是否是思考内容
  bool get isThinking => type == GLMStreamType.thinking;

  /// 是否是最终内容
  bool get isContent => type == GLMStreamType.content;

  /// 创建思考块
  factory GLMStreamChunk.thinking(String text) {
    return GLMStreamChunk(type: GLMStreamType.thinking, text: text);
  }

  /// 创建内容块
  factory GLMStreamChunk.content(String text) {
    return GLMStreamChunk(type: GLMStreamType.content, text: text);
  }
}
