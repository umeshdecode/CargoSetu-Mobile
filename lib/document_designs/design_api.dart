import 'package:cargo_setu/customer/models/template_model.dart';
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:get/get.dart';

/// Document designs (templates): the designs of a document type, the company's default design
/// of each type, and setting that default.
class DesignApi {
  ApiRequest get _api => ApiRequest();

  static String messageOf(Object e) =>
      e is DesignApiException ? e.message : ApiRequest.formatErrorMessage(e);

  static Map<String, dynamic> _body(dynamic data) {
    if (data is! Map) throw DesignApiException('Something went wrong, please try again later.'.tr);
    final code = data['responseCode'];
    if (code != null && code != 200 && code != 201) {
      throw DesignApiException(
          (data['responseMessege'] ?? data['message'] ?? 'Something went wrong, please try again later.'.tr).toString());
    }
    return Map<String, dynamic>.from(data);
  }

  /// Designs a document of [type] can use, the company default first.
  Future<List<TemplateModel>> designs(String type) async {
    final body = _body((await _api.get(
      url: Urls.templatesByType,
      queryParams: {'type': type, 'pageNumber': 0, 'pageSize': 50},
    ))
        .data);
    final raw = body['data'];
    final rows = raw is Map ? raw['content'] : raw;
    return (rows is List ? rows : const [])
        .whereType<Map>()
        .map((e) => TemplateModel.fromJson(Map<String, dynamic>.from(e)))
        .where((t) => t.id != 0)
        .toList();
  }

  /// The default design of each of [types] (types with no design are left out).
  Future<Map<String, TemplateModel>> defaults(List<String> types) async {
    if (types.isEmpty) return {};
    final body = _body((await _api.get(url: Urls.templateDefaults, queryParams: {'types': types.join(',')})).data);
    final raw = body['data'];
    final out = <String, TemplateModel>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (v is Map) out[k.toString()] = TemplateModel.fromJson(Map<String, dynamic>.from(v));
      });
    }
    return out;
  }

  /// Makes [templateId] the company's default design for its document type.
  Future<void> setDefault(int templateId) async {
    _body((await _api.put(url: Urls.templateDefault(templateId))).data);
  }
}

class DesignApiException implements Exception {
  final String message;
  DesignApiException(this.message);
  @override
  String toString() => message;
}

/// A design's name as people see it: the style's label (translated) for built-in designs,
/// else the uploaded template's own name.
String designName(TemplateModel t) {
  final style = OptionController.to.find(OptionLists.templateStyle, t.styleCode);
  if (style != null && style.label.isNotEmpty) return style.label;
  return t.name;
}

/// One line on how the design looks, from the TEMPLATE_STYLE list. Null for uploaded designs.
String? designDescription(TemplateModel t) =>
    OptionController.to.find(OptionLists.templateStyle, t.styleCode)?.description;
