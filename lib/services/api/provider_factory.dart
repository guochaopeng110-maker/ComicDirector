import 'contracts/chat_provider.dart';
import 'contracts/screenplay_provider.dart';
import 'contracts/image_provider.dart';
import 'contracts/video_provider.dart';
import 'contracts/image_analyzer_provider.dart';
import 'providers/doubao/doubao_image_analyzer.dart';
import 'providers/tuzi/tuzi_image_provider.dart';
import 'providers/tuzi/tuzi_video_provider.dart';
import 'providers/zhipu/zhipu_chat_provider.dart';
import 'providers/zhipu/zhipu_screenplay_provider.dart';

/// 厂商类型枚举
enum ProviderVendor {
  /// 智谱 GLM
  zhipu,
  
  /// 豆包 ARK
  doubao,
  
  /// Tuzi API
  tuzi,
  
  /// OpenAI（预留）
  openai,
}

/// Provider 工厂
/// 
/// 根据配置创建对应厂商的 Provider 实例。
/// 支持运行时切换厂商。
class ProviderFactory {
  /// 单例实例
  static ProviderFactory? _instance;
  
  /// 获取工厂实例
  static ProviderFactory get instance {
    _instance ??= ProviderFactory._();
    return _instance!;
  }
  
  ProviderFactory._();

  // === 缓存的 Provider 实例 ===
  ChatProvider? _chatProvider;
  ScreenplayProvider? _screenplayProvider;
  ImageGeneratorProvider? _imageProvider;
  VideoProvider? _videoProvider;
  ImageAnalyzerProvider? _imageAnalyzerProvider;

  /// 当前聊天厂商
  ProviderVendor _chatVendor = ProviderVendor.zhipu;
  
  /// 当前剧本生成厂商
  ProviderVendor _screenplayVendor = ProviderVendor.zhipu;
  
  /// 当前图片生成厂商
  ProviderVendor _imageVendor = ProviderVendor.tuzi;
  
  /// 当前视频生成厂商
  ProviderVendor _videoVendor = ProviderVendor.tuzi;
  
  /// 当前图片分析厂商
  ProviderVendor _imageAnalyzerVendor = ProviderVendor.doubao;

  // === 获取 Provider ===

  /// 获取聊天 Provider
  ChatProvider getChatProvider() {
    if (_chatProvider != null) return _chatProvider!;
    
    switch (_chatVendor) {
      case ProviderVendor.zhipu:
        _chatProvider = ZhipuChatProvider();
        return _chatProvider!;
      case ProviderVendor.openai:
        throw UnimplementedError('OpenAI Provider 暂未实现');
      case ProviderVendor.doubao:
      case ProviderVendor.tuzi:
        throw UnsupportedError('不支持的聊天厂商: $_chatVendor');
    }
  }

  /// 获取剧本生成 Provider
  ScreenplayProvider getScreenplayProvider() {
    if (_screenplayProvider != null) return _screenplayProvider!;
    
    switch (_screenplayVendor) {
      case ProviderVendor.zhipu:
        _screenplayProvider = ZhipuScreenplayProvider();
        return _screenplayProvider!;
      case ProviderVendor.openai:
      case ProviderVendor.doubao:
      case ProviderVendor.tuzi:
        throw UnsupportedError('不支持的剧本生成厂商: $_screenplayVendor');
    }
  }

  /// 获取图片生成 Provider
  ImageGeneratorProvider getImageProvider() {
    if (_imageProvider != null) return _imageProvider!;
    
    switch (_imageVendor) {
      case ProviderVendor.tuzi:
        _imageProvider = TuziImageProvider();
        return _imageProvider!;
      case ProviderVendor.zhipu:
      case ProviderVendor.openai:
      case ProviderVendor.doubao:
        throw UnsupportedError('不支持的图片生成厂商: $_imageVendor');
    }
  }

  /// 获取视频生成 Provider
  VideoProvider getVideoProvider() {
    if (_videoProvider != null) return _videoProvider!;
    
    switch (_videoVendor) {
      case ProviderVendor.tuzi:
        _videoProvider = TuziVideoProvider();
        return _videoProvider!;
      case ProviderVendor.zhipu:
      case ProviderVendor.openai:
      case ProviderVendor.doubao:
        throw UnsupportedError('不支持的视频生成厂商: $_videoVendor');
    }
  }

  /// 获取图片分析 Provider
  ImageAnalyzerProvider getImageAnalyzerProvider() {
    if (_imageAnalyzerProvider != null) return _imageAnalyzerProvider!;
    
    switch (_imageAnalyzerVendor) {
      case ProviderVendor.doubao:
        _imageAnalyzerProvider = DoubaoImageAnalyzer();
        return _imageAnalyzerProvider!;
      case ProviderVendor.zhipu:
      case ProviderVendor.openai:
      case ProviderVendor.tuzi:
        throw UnsupportedError('不支持的图片分析厂商: $_imageAnalyzerVendor');
    }
  }

  // === 厂商切换 ===

  /// 设置聊天厂商
  void setChatVendor(ProviderVendor vendor) {
    if (_chatVendor != vendor) {
      _chatProvider?.dispose();
      _chatProvider = null;
      _chatVendor = vendor;
    }
  }

  /// 设置剧本生成厂商
  void setScreenplayVendor(ProviderVendor vendor) {
    if (_screenplayVendor != vendor) {
      _screenplayProvider?.dispose();
      _screenplayProvider = null;
      _screenplayVendor = vendor;
    }
  }

  /// 设置图片生成厂商
  void setImageVendor(ProviderVendor vendor) {
    if (_imageVendor != vendor) {
      _imageProvider?.dispose();
      _imageProvider = null;
      _imageVendor = vendor;
    }
  }

  /// 设置视频生成厂商
  void setVideoVendor(ProviderVendor vendor) {
    if (_videoVendor != vendor) {
      _videoProvider?.dispose();
      _videoProvider = null;
      _videoVendor = vendor;
    }
  }

  /// 设置图片分析厂商
  void setImageAnalyzerVendor(ProviderVendor vendor) {
    if (_imageAnalyzerVendor != vendor) {
      _imageAnalyzerProvider?.dispose();
      _imageAnalyzerProvider = null;
      _imageAnalyzerVendor = vendor;
    }
  }

  // === 资源管理 ===

  /// 释放所有资源
  void dispose() {
    _chatProvider?.dispose();
    _screenplayProvider?.dispose();
    _imageProvider?.dispose();
    _videoProvider?.dispose();
    _imageAnalyzerProvider?.dispose();
    
    _chatProvider = null;
    _screenplayProvider = null;
    _imageProvider = null;
    _videoProvider = null;
    _imageAnalyzerProvider = null;
  }

  /// 重置工厂（用于测试）
  static void reset() {
    _instance?.dispose();
    _instance = null;
  }
}
