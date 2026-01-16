import '../../../models/character_sheet.dart';

/// 图片生成 Provider 抽象接口
/// 
/// 定义图片生成功能的统一接口，支持不同厂商实现。
abstract class ImageGeneratorProvider {
  /// 生成图片
  /// 
  /// [prompt] 图片生成提示词
  /// [referenceImages] 参考图片 URL 列表（可选）
  /// 
  /// 返回生成的图片 URL
  Future<String> generateImage({
    required String prompt,
    List<String>? referenceImages,
  });

  /// 使用角色参考生成图片
  /// 
  /// [prompt] 图片生成提示词
  /// [characterImageUrls] 角色参考图片 URL 列表
  /// 
  /// 返回生成的图片 URL
  Future<String> generateImageWithCharacterReference({
    required String prompt,
    required List<String> characterImageUrls,
  });

  /// 生成角色三视图
  /// 
  /// [characterName] 角色名称
  /// [description] 角色描述
  /// [referenceImages] 参考图片 URL 列表（可选）
  /// [onProgress] 进度回调 (progress: 0.0-1.0, message: 状态描述)
  /// 
  /// 返回包含三视图的 CharacterSheet
  Future<CharacterSheet> generateCharacterSheets({
    required String characterName,
    required String description,
    List<String>? referenceImages,
    void Function(double progress, String message)? onProgress,
  });

  /// 释放资源
  void dispose() {}
}
