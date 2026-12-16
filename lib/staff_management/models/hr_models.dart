/// Models for the staff and roles screens (HR phase S1).
///
/// Backend: /role (role views), /role/permission-catalog, /role/templates,
/// /staff/{id}/documents, /staff/me/access.
library;

int? _int(dynamic v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));
String? _str(dynamic v) {
  if (v == null) return null;
  final t = v.toString().trim();
  return t.isEmpty || t == 'null' ? null : t;
}

DateTime? _date(dynamic v) {
  final t = _str(v);
  return t == null ? null : DateTime.tryParse(t.replaceFirst(' ', 'T'));
}

/// Access scopes, narrowest first. Codes match the PERMISSION_SCOPE option list.
class AccessScopes {
  static const own = 'OWN';
  static const team = 'TEAM';
  static const branch = 'BRANCH';
  static const company = 'COMPANY';
  static const all = [own, team, branch, company];

  /// Scopes up to and including [max] (all when [max] is null or unknown).
  static List<String> upTo(String? max) {
    final i = all.indexOf(max ?? company);
    return i < 0 ? all : all.sublist(0, i + 1);
  }
}

/// A role as GET /role returns it.
class RoleView {
  final int? roleId;
  final String? code;
  final String roleName;
  final String? description;
  final String? templateCode;
  final bool builtIn;
  final bool editable;
  final int staffCount;
  final List<RolePermission> permissions;

  /// Permission id -> scope (OWN / TEAM / BRANCH / COMPANY). Missing = COMPANY.
  final Map<int, String> permissionScopes;

  const RoleView({
    this.roleId,
    this.code,
    this.roleName = '',
    this.description,
    this.templateCode,
    this.builtIn = false,
    this.editable = true,
    this.staffCount = 0,
    this.permissions = const [],
    this.permissionScopes = const {},
  });

  factory RoleView.fromJson(Map<String, dynamic> json) {
    final scopes = <int, String>{};
    final raw = json['permissionScopes'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final id = _int(k);
        final s = _str(v);
        if (id != null && s != null) scopes[id] = s;
      });
    }
    return RoleView(
      roleId: _int(json['rolesId'] ?? json['roleId']),
      code: _str(json['code']),
      roleName: _str(json['roleName']) ?? _str(json['code']) ?? '',
      description: _str(json['description'] ?? json['discription']),
      templateCode: _str(json['templateCode']),
      builtIn: json['builtIn'] == true,
      editable: json['editable'] != false,
      staffCount: _int(json['staffCount']) ?? 0,
      permissions: (json['permissions'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => RolePermission.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      permissionScopes: scopes,
    );
  }

  String scopeOf(int permissionId) => permissionScopes[permissionId] ?? AccessScopes.company;
}

class RolePermission {
  final int id;
  final String code;
  final String? name;
  final String? labelHi;

  const RolePermission({required this.id, required this.code, this.name, this.labelHi});

  factory RolePermission.fromJson(Map<String, dynamic> json) => RolePermission(
    id: _int(json['id']) ?? 0,
    code: _str(json['code']) ?? '',
    name: _str(json['name']),
    labelHi: _str(json['labelHi']),
  );
}

/// One permission in the role editor catalog.
class CatalogPermission {
  final int id;
  final String code;
  final String label;
  final String? description;

  /// False when the person editing does not hold this permission (cannot give it).
  final bool grantable;

  /// The widest scope the person editing may give.
  final String? maxScope;

  const CatalogPermission({
    required this.id,
    required this.code,
    required this.label,
    this.description,
    this.grantable = true,
    this.maxScope,
  });

  factory CatalogPermission.fromJson(Map<String, dynamic> json) => CatalogPermission(
    id: _int(json['id']) ?? 0,
    code: _str(json['code']) ?? '',
    label: _str(json['label']) ?? _str(json['code']) ?? '',
    description: _str(json['description']),
    grantable: json['grantable'] != false,
    maxScope: _str(json['maxScope']),
  );
}

class CatalogGroup {
  final String code;
  final String label;
  final String? icon;
  final List<CatalogPermission> permissions;

  const CatalogGroup({required this.code, required this.label, this.icon, this.permissions = const []});

  factory CatalogGroup.fromJson(Map<String, dynamic> json) => CatalogGroup(
    code: _str(json['code']) ?? '',
    label: _str(json['label']) ?? _str(json['code']) ?? '',
    icon: _str(json['icon']),
    permissions: (json['permissions'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => CatalogPermission.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

class ScopeOption {
  final String code;
  final String label;
  final String? description;

  const ScopeOption({required this.code, required this.label, this.description});

  factory ScopeOption.fromJson(Map<String, dynamic> json) => ScopeOption(
    code: _str(json['code']) ?? '',
    label: _str(json['label']) ?? _str(json['code']) ?? '',
    description: _str(json['description']),
  );
}

class PermissionCatalog {
  final List<CatalogGroup> groups;
  final List<ScopeOption> scopes;

  const PermissionCatalog({this.groups = const [], this.scopes = const []});

  factory PermissionCatalog.fromJson(Map<String, dynamic> json) => PermissionCatalog(
    groups: (json['groups'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => CatalogGroup.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    scopes: (json['scopes'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => ScopeOption.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );

  String scopeLabel(String code) => scopes
      .firstWhere(
        (s) => s.code == code,
        orElse: () => ScopeOption(code: code, label: code),
      )
      .label;
}

/// A ready-made role (HR manager, supervisor, field worker...).
class RoleTemplate {
  final String code;
  final String name;
  final String? description;
  final int permissionCount;
  final bool inUse;

  const RoleTemplate({
    required this.code,
    required this.name,
    this.description,
    this.permissionCount = 0,
    this.inUse = false,
  });

  factory RoleTemplate.fromJson(Map<String, dynamic> json) => RoleTemplate(
    code: _str(json['code']) ?? '',
    name: _str(json['name']) ?? _str(json['code']) ?? '',
    description: _str(json['description']),
    permissionCount: _int(json['permissionCount']) ?? 0,
    inUse: json['inUse'] == true,
  );
}

/// A document saved on a staff record (Aadhaar, licence, offer letter...).
class StaffDocument {
  final int documentId;
  final String docType;
  final String? docTypeLabel;
  final String? docNumber;
  final bool expired;
  final DateTime? expiryDate;
  final String? fileName;
  final String? contentType;
  final String? note;
  final bool hasFile;

  const StaffDocument({
    required this.documentId,
    required this.docType,
    this.docTypeLabel,
    this.docNumber,
    this.expired = false,
    this.expiryDate,
    this.fileName,
    this.contentType,
    this.note,
    this.hasFile = false,
  });

  factory StaffDocument.fromJson(Map<String, dynamic> json) => StaffDocument(
    documentId: _int(json['documentId'] ?? json['id']) ?? 0,
    docType: _str(json['docType']) ?? '',
    docTypeLabel: _str(json['docTypeLabel']),
    docNumber: _str(json['docNumber']),
    expired: json['expired'] == true,
    expiryDate: _date(json['expiryDate']),
    fileName: _str(json['fileName']),
    contentType: _str(json['contentType']),
    note: _str(json['note']),
    hasFile: json['hasFile'] == true || _str(json['fileName']) != null,
  );

  bool get isPdf => (contentType ?? '').contains('pdf') || (fileName ?? '').toLowerCase().endsWith('.pdf');
}

/// GET /staff/me/access: who the logged-in person is and how far each permission reaches.
class MyAccess {
  final int? staffId;
  final bool owner;
  final bool companyAdmin;
  final bool superAdmin;
  final Map<String, String> scopes;

  const MyAccess({
    this.staffId,
    this.owner = false,
    this.companyAdmin = false,
    this.superAdmin = false,
    this.scopes = const {},
  });

  factory MyAccess.fromJson(Map<String, dynamic> json) {
    final scopes = <String, String>{};
    final raw = json['scopes'];
    if (raw is Map) {
      raw.forEach((k, v) {
        final s = _str(v);
        if (s != null) scopes[k.toString()] = s;
      });
    }
    return MyAccess(
      staffId: _int(json['staffId']),
      owner: json['owner'] == true,
      companyAdmin: json['companyAdmin'] == true,
      superAdmin: json['superAdmin'] == true,
      scopes: scopes,
    );
  }

  bool holds(String code) => superAdmin || scopes.containsKey(code);
}
