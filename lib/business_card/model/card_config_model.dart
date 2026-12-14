/// Card layout codes — see `DynamicBusinessCard` for what each looks like.
const String kTemplateDiagonal = 'DIAGONAL';
const String kTemplateBordered = 'BORDERED';
const String kTemplateBlock = 'BLOCK';
const String kTemplateWave = 'WAVE';
const String kTemplateSplit = 'SPLIT';

const List<String> kCardTemplates = [
  kTemplateDiagonal,
  kTemplateBordered,
  kTemplateBlock,
  kTemplateWave,
  kTemplateSplit,
];

/// A business card's look (layout, accent color + which fields show) plus the display
/// fields it's rendered from. Backs both the company card and a staff member's
/// own personal card — same shape for both owner kinds.
class CardConfigModel {
  final String template;
  final String accentColor;
  final Set<String> visibleFields;

  final String name;
  final String? subtitle;
  final String? logoUrl;
  final String? email;
  final String? phone;
  final String? city;
  final String? state;
  final String? website;

  const CardConfigModel({
    this.template = kTemplateDiagonal,
    required this.accentColor,
    required this.visibleFields,
    required this.name,
    this.subtitle,
    this.logoUrl,
    this.email,
    this.phone,
    this.city,
    this.state,
    this.website,
  });

  factory CardConfigModel.fromJson(Map<String, dynamic> json) {
    return CardConfigModel(
      template: json['template'] as String? ?? kTemplateDiagonal,
      accentColor: json['accentColor'] as String? ?? '#1E293B',
      visibleFields: json['visibleFields'] != null
          ? Set<String>.from(List<String>.from(json['visibleFields']))
          : const {},
      name: json['name'] as String? ?? '',
      subtitle: json['subtitle'] as String?,
      logoUrl: json['logoUrl'] as String?,
      email: json['email'] as String?,
      phone: json['phone'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      website: json['website'] as String?,
    );
  }

  /// Only the editable part (template/accentColor/visibleFields) — the rest is server-derived.
  Map<String, dynamic> toUpdateJson() {
    return {
      'template': template,
      'accentColor': accentColor,
      'visibleFields': visibleFields.toList(),
    };
  }

  CardConfigModel copyWith({
    String? template,
    String? accentColor,
    Set<String>? visibleFields,
  }) {
    return CardConfigModel(
      template: template ?? this.template,
      accentColor: accentColor ?? this.accentColor,
      visibleFields: visibleFields ?? this.visibleFields,
      name: name,
      subtitle: subtitle,
      logoUrl: logoUrl,
      email: email,
      phone: phone,
      city: city,
      state: state,
      website: website,
    );
  }
}

/// A field a card can show, with the label/icon/value the widget needs.
class CardField {
  final String code;
  final String label;
  final String? value;

  const CardField({required this.code, required this.label, this.value});

  bool get hasValue => value != null && value!.trim().isNotEmpty;
}
