import 'package:dio/dio.dart';
import '../core/api_response.dart';

/// 错误处理拦截器
/// 
/// 统一处理 API 错误，将 Dio 异常转换为 ApiError。
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final apiError = _convertToApiError(err);
    
    // 创建新的 DioException，附带 ApiError 信息
    final enrichedError = DioException(
      requestOptions: err.requestOptions,
      response: err.response,
      type: err.type,
      error: apiError,
      message: apiError.message,
    );
    
    handler.next(enrichedError);
  }

  /// 将 DioException 转换为 ApiError
  ApiError _convertToApiError(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiError.timeout('请求超时，请检查网络连接');

      case DioExceptionType.connectionError:
        return ApiError.network('网络连接失败，请检查网络设置');

      case DioExceptionType.badResponse:
        return _handleBadResponse(err.response);

      case DioExceptionType.cancel:
        return const ApiError(
          code: 'CANCELLED',
          message: '请求已取消',
        );

      case DioExceptionType.unknown:
      case DioExceptionType.badCertificate:
        final message = err.message ?? err.error?.toString() ?? '未知错误';
        return ApiError.unknown(message);
    }
  }

  /// 处理 HTTP 错误响应
  ApiError _handleBadResponse(Response? response) {
    if (response == null) {
      return ApiError.unknown('服务器无响应');
    }

    final statusCode = response.statusCode ?? 0;
    final data = response.data;

    // 尝试从响应中提取错误信息
    String? message;
    String? code;

    if (data is Map<String, dynamic>) {
      // 智谱 API 错误格式
      final error = data['error'] as Map<String, dynamic>?;
      if (error != null) {
        message = error['message'] as String?;
        code = error['code']?.toString();
      }
      
      // 通用错误格式
      message ??= data['message'] as String?;
      code ??= data['code']?.toString();
    }

    // 根据状态码返回对应错误
    switch (statusCode) {
      case 401:
        return ApiError.unauthorized(message);
      case 403:
        return ApiError(
          code: code ?? 'FORBIDDEN',
          message: message ?? '访问被拒绝',
        );
      case 404:
        return ApiError(
          code: code ?? 'NOT_FOUND',
          message: message ?? '资源不存在',
        );
      case 429:
        return ApiError(
          code: code ?? 'RATE_LIMITED',
          message: message ?? '请求过于频繁，请稍后重试',
        );
      case 500:
      case 502:
      case 503:
      case 504:
        return ApiError.serverError(statusCode, message);
      default:
        return ApiError(
          code: code ?? 'HTTP_$statusCode',
          message: message ?? 'HTTP 错误 ($statusCode)',
          metadata: {'statusCode': statusCode},
        );
    }
  }
}
