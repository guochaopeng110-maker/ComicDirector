import 'package:dio/dio.dart';

/// 认证拦截器
/// 
/// 在每次请求时动态设置 Authorization header。
/// 使用回调函数获取 API Key，支持运行时更新。
class AuthInterceptor extends Interceptor {
  /// API Key 提供者回调
  final String Function() apiKeyProvider;

  AuthInterceptor({required this.apiKeyProvider});

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final apiKey = apiKeyProvider();
    
    if (apiKey.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $apiKey';
    }
    
    handler.next(options);
  }
}
