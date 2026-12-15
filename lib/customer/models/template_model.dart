import 'package:get/get.dart' show Trans;
class TemplateModel {
  final int id;
  final String name;
  final String type;
  final String? htmlContent;
  final bool isActive;
  final String? filePath;
  final int? companyId;
  /// TEMPLATE_STYLE code of a built-in design (CLASSIC, MODERN, LETTERHEAD...); null for uploaded ones.
  final String? styleCode;
  bool isFavoriteTemplate;

  TemplateModel({
    required this.id,
    required this.name,
    required this.type,
    this.htmlContent,
    this.isActive = true,
    this.filePath,
    this.companyId,
    this.styleCode,
    this.isFavoriteTemplate = false,
  });

  factory TemplateModel.fromJson(Map<String, dynamic> json) {
    return TemplateModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name']?.toString() ?? 'Template'.tr,
      type: json['type']?.toString() ?? '',
      htmlContent: json['htmlContent']?.toString(),
      isActive: json['isActive'] == true || json['active'] == true,
      filePath: json['filePath']?.toString(),
      companyId: json['companyId'] is int
          ? json['companyId']
          : int.tryParse(json['companyId']?.toString() ?? ''),
      styleCode: json['styleCode']?.toString(),
      isFavoriteTemplate: json['isFavoriteTemplate'] == true || json['favoriteTemplate'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'htmlContent': htmlContent,
      'isActive': isActive,
      'filePath': filePath,
      'companyId': companyId,
      'styleCode': styleCode,
      'isFavoriteTemplate': isFavoriteTemplate,
    };
  }
}
