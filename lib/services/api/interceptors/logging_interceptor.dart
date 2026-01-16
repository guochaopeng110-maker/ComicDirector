import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../utils/app_logger.dart';

/// API 日志拦截器
/// 
/// 记录 API 请求和响应日志，用于调试和问题排查。
class ApiLoggingInterceptor extends Interceptor {
  /// 是否记录请求体
  final bool logRequestBody;
  
  /// 是否记录响应体
  final bool logResponseBody;
  
  /// 是否记录请求头
  final bool logRequestHeaders;
  
  /// 最大日志长度（防止日志过长）
  final int maxLogLength;

  ApiLoggingInterceptor({
    this.logRequestBody = true,
    this.logResponseBody = true,
    this.logRequestHeaders = false,
    this.maxLogLength = 2000,
  });

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final method = options.method;
    final uri = options.uri.toString();
    
    AppLogger.info('API', '→ $method $uri');
    
    if (logRequestHeaders) {
      _logHeaders('请求头', options.headers);
    }
    
    if (logRequestBody && options.data != null) {
      _logBody('请求体', options.data);
    }
    
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final statusCode = response.statusCode;
    final method = response.requestOptions.method;
    final uri = response.requestOptions.uri.toString();
    
    if (statusCode != null && statusCode >= 200 && statusCode < 300) {
      AppLogger.success('API', '← $method $uri [$statusCode]');
    } else {
      AppLogger.warn('API', '← $method $uri [$statusCode]');
    }
    
    if (logResponseBody && response.data != null) {
      _logBody('响应体', response.data);
    }
    
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final method = err.requestOptions.method;
    final uri = err.requestOptions.uri.toString();
    final statusCode = err.response?.statusCode;
    
    AppLogger.error(
      'API',
      '✗ $method $uri ${statusCode != null ? '[$statusCode]' : ''}',
      err.error ?? err,
    );
    
    if (err.response?.data != null) {
      _logBody('错误响应', err.response!.data);
    }
    
    handler.next(err);
  }

  /// 记录请求/响应头
  void _logHeaders(String label, Map<String, dynamic> headers) {
    // 隐藏 Authorization 头的完整值
    final sanitized = Map<String, dynamic>.from(headers);
    if (sanitized.containsKey('Authorization')) {
      final auth = sanitized['Authorization'] as String?;
      if (auth != null && auth.length > 20) {
        sanitized['Authorization'] = '${auth.substring(0, 20)}...';
      }
    }
    
    AppLogger.debug('API', '$label: $sanitized');
  }

  /// 记录请求/响应体
  void _logBody(String label, dynamic data) {
    String content;
    
    if (data is Map || data is List) {
      try {
        content = const JsonEncoder.withIndent('  ').convert(data);
      } catch (_) {
        content = data.toString();
      }
    } else {
      content = data.toString();
    }
    
    // 截断过长内容
    if (content.length > maxLogLength) {
      content = '${content.substring(0, maxLogLength)}... [截断]';
    }
    
    AppLogger.debug('API', '$label:\n$content');
  }
}
