/// 图片分析 Provider 抽象接口
/// 
/// 定义图片分析功能的统一接口，支持不同厂商实现。
abstract class ImageAnalyzerProvider {
  /// 分析图片中的角色特征
  /// 
  /// [imageBase64] 图片的 base64 编码（不含前缀）
  /// [mimeType] 图片的 MIME 类型（如 image/jpeg, image/png）
  /// 
  /// 返回角色特征描述文本
  Future<String> analyzeImageForCharacter(
    String imageBase64, {
    String mimeType = 'image/jpeg',
  });

  /// 释放资源
  void dispose() {}
}
