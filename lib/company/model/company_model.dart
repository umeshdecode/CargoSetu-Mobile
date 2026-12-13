import 'package:cargo_setu/util/url_const.dart';
import 'dart:io';
import 'package:dio/dio.dart';

/// Company model matching backend Company entity (tblmcompany).
class CompanyModel {
  final int? companyId;
  final String? companyUUID;
  final String companyName;
  final String companyEmail;
  final String? whatsappNumber;
  final String? contactNo1;
  final String? contactNo2;
  final String? landlineNo;
  final String? tollFreeNumber;
  final String? panNumber;
  final String? gstNumber;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? branch;
  final String? mainBranch;
  final String? website;
  final String? logoBase64;
  final String? sealBase64;
  final bool isActive;
  final List<CompanyAsset>? assets;
  final String? businessType;
  final String? legalName;
  final String? tradeName;
  final String? gstRegType;
  final String? stateCode;
  final String? pincode;
  final String? gtaTaxMode;
  final String? udyamNo;
  final String? upiId;
  final String? brandColor;
  final String? documentLanguage;
  /// Short line under the company name on documents.
  final String? tagline;
  /// WATERMARK_MODE code (NONE, LOGO, COPY).
  final String? watermarkMode;
  /// Header badges (COMPANY_BADGE). null = not loaded / unchanged.
  final List<CompanyBadge>? badges;
  final String? defaultTerms;
  final String? signatoryName;
  final String? signatoryDesignation;
  final String? bankName;
  final String? accountHolder;
  final String? accountNo;
  final String? ifscCode;
  final String? bankBranch;
  /// Modules enabled for the company's business type (read-only, from backend).
  final List<String> enabledModules;
  final bool? profileComplete;
  final List<String> missingProfileItems;

  CompanyModel({
    this.companyId,
    this.companyUUID,
    required this.companyName,
    required this.companyEmail,
    this.whatsappNumber,
    this.contactNo1,
    this.contactNo2,
    this.landlineNo,
    this.tollFreeNumber,
    this.panNumber,
    this.gstNumber,
    this.address,
    this.city,
    this.state,
    this.country,
    this.branch,
    this.mainBranch,
    this.website,
    this.logoBase64,
    this.sealBase64,
    this.isActive = true,
    this.assets,
    this.businessType,
    this.legalName,
    this.tradeName,
    this.gstRegType,
    this.stateCode,
    this.pincode,
    this.gtaTaxMode,
    this.udyamNo,
    this.upiId,
    this.brandColor,
    this.documentLanguage,
    this.tagline,
    this.watermarkMode,
    this.badges,
    this.defaultTerms,
    this.signatoryName,
    this.signatoryDesignation,
    this.bankName,
    this.accountHolder,
    this.accountNo,
    this.ifscCode,
    this.bankBranch,
    this.enabledModules = const [],
    this.profileComplete,
    this.missingProfileItems = const [],
  });

  factory CompanyModel.fromJson(Map<String, dynamic> json) {
    return CompanyModel(
      companyId: json['companyId'] as int?,
      companyUUID: json['companyUUID'] as String?,
      companyName: json['companyName'] as String? ?? '',
      companyEmail: json['companyEmail'] as String? ?? '',
      whatsappNumber: _parsePhone(json['whatsappNumber']),
      contactNo1: _parsePhone(json['contactNo1']),
      contactNo2: _parsePhone(json['contactNo2']),
      landlineNo: json['landlineNo'] as String?,
      tollFreeNumber: json['tollFreeNumber'] as String?,
      panNumber: json['panNumber'] as String?,
      gstNumber: json['gstNumber'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      country: json['country'] as String?,
      branch: json['branch'] as String?,
      mainBranch: json['mainBranch'] as String?,
      website: json['website'] as String?,
      logoBase64: json['logoBase64'] as String?,
      sealBase64: json['sealBase64'] as String?,
      isActive: json['isActive'] as bool? ?? true,
      assets: json['assets'] != null
          ? (json['assets'] as List)
              .map((a) => CompanyAsset.fromJson(a as Map<String, dynamic>))
              .toList()
          : null,
      businessType: json['businessType'] as String?,
      legalName: json['legalName'] as String?,
      tradeName: json['tradeName'] as String?,
      gstRegType: json['gstRegType'] as String?,
      stateCode: json['stateCode'] as String?,
      pincode: json['pincode'] as String?,
      gtaTaxMode: json['gtaTaxMode'] as String?,
      udyamNo: json['udyamNo'] as String?,
      upiId: json['upiId'] as String?,
      brandColor: json['brandColor'] as String?,
      documentLanguage: json['documentLanguage'] as String?,
      tagline: json['tagline'] as String?,
      watermarkMode: json['watermarkMode'] as String?,
      badges: json['badges'] is List
          ? (json['badges'] as List)
              .whereType<Map>()
              .map((b) => CompanyBadge.fromJson(Map<String, dynamic>.from(b)))
              .toList()
          : null,
      defaultTerms: json['defaultTerms'] as String?,
      signatoryName: json['signatoryName'] as String?,
      signatoryDesignation: json['signatoryDesignation'] as String?,
      bankName: json['bankName'] as String?,
      accountHolder: json['accountHolder'] as String?,
      accountNo: json['accountNo'] as String?,
      ifscCode: json['ifscCode'] as String?,
      bankBranch: json['bankBranch'] as String?,
      enabledModules: _stringList(json['enabledModules']),
      profileComplete: json['profileComplete'] as bool?,
      missingProfileItems: _stringList(json['missingProfileItems']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (companyId != null) 'companyId': companyId,
      if (companyUUID != null) 'companyUUID': companyUUID,
      'companyName': companyName,
      'companyEmail': companyEmail,
      if (whatsappNumber != null) 'whatsappNumber': whatsappNumber,
      if (contactNo1 != null) 'contactNo1': contactNo1,
      if (contactNo2 != null) 'contactNo2': contactNo2,
      if (landlineNo != null) 'landlineNo': landlineNo,
      if (tollFreeNumber != null) 'tollFreeNumber': tollFreeNumber,
      if (panNumber != null) 'panNumber': panNumber,
      if (gstNumber != null) 'gstNumber': gstNumber,
      if (address != null) 'address': address,
      if (city != null) 'city': city,
      if (state != null) 'state': state,
      if (country != null) 'country': country,
      if (branch != null) 'branch': branch,
      if (mainBranch != null) 'mainBranch': mainBranch,
      if (website != null) 'website': website,
      'isActive': isActive,
      if (businessType != null) 'businessType': businessType,
      if (legalName != null) 'legalName': legalName,
      if (tradeName != null) 'tradeName': tradeName,
      if (gstRegType != null) 'gstRegType': gstRegType,
      if (stateCode != null) 'stateCode': stateCode,
      if (pincode != null) 'pincode': pincode,
      if (gtaTaxMode != null) 'gtaTaxMode': gtaTaxMode,
      if (udyamNo != null) 'udyamNo': udyamNo,
      if (upiId != null) 'upiId': upiId,
      if (brandColor != null) 'brandColor': brandColor,
      if (documentLanguage != null) 'documentLanguage': documentLanguage,
      if (tagline != null) 'tagline': tagline,
      if (watermarkMode != null) 'watermarkMode': watermarkMode,
      if (badges != null) 'badges': badges!.map((b) => b.toJson()).toList(),
      if (defaultTerms != null) 'defaultTerms': defaultTerms,
      if (signatoryName != null) 'signatoryName': signatoryName,
      if (signatoryDesignation != null) 'signatoryDesignation': signatoryDesignation,
      if (bankName != null) 'bankName': bankName,
      if (accountHolder != null) 'accountHolder': accountHolder,
      if (accountNo != null) 'accountNo': accountNo,
      if (ifscCode != null) 'ifscCode': ifscCode,
      if (bankBranch != null) 'bankBranch': bankBranch,
    };
  }

  /// Viewable URL of an asset type (LOGO, SEAL/STAMP, SIGNATURE), or null.
  String? assetViewUrl(String type) {
    final wanted = type.toUpperCase();
    for (final a in assets ?? const <CompanyAsset>[]) {
      if (a.assetType.toUpperCase() == wanted) {
        final url = a.viewUrl;
        if (url != null) return url;
      }
    }
    return null;
  }

  /// Get the best available logo URL or Base64 data string
  String? get logoUrlOrBase64 {
    final logo = assetViewUrl('LOGO');
    if (logo != null) return logo;
    if (logoBase64 != null && logoBase64!.isNotEmpty) {
      return logoBase64;
    }
    return null;
  }

  /// Convert to FormData for multipart upload with backend parameter alignment.
  Future<FormData> toFormData({List<AssetUpload>? assetUploads}) async {
    final formData = FormData();

    // Required and standard fields
    formData.fields.add(MapEntry('companyName', companyName.trim()));
    formData.fields.add(MapEntry('companyEmail', companyEmail.trim()));

    if (companyId != null) {
      formData.fields.add(MapEntry('companyId', companyId.toString()));
    }

    // Number fields MUST be clean digits for backend Long deserialization
    final cleanWhatsapp = _cleanDigits(whatsappNumber);
    if (cleanWhatsapp.isNotEmpty) {
      formData.fields.add(MapEntry('whatsappNumber', cleanWhatsapp));
    }

    final cleanContact1 = _cleanDigits(contactNo1);
    if (cleanContact1.isNotEmpty) {
      formData.fields.add(MapEntry('contactNo1', cleanContact1));
    }

    final cleanContact2 = _cleanDigits(contactNo2);
    if (cleanContact2.isNotEmpty) {
      formData.fields.add(MapEntry('contactNo2', cleanContact2));
    }

    if (landlineNo != null && landlineNo!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('landlineNo', landlineNo!.trim()));
    }
    if (tollFreeNumber != null && tollFreeNumber!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('tollFreeNumber', tollFreeNumber!.trim()));
    }

    // PAN and GST must be uppercase
    if (panNumber != null && panNumber!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('panNumber', panNumber!.trim().toUpperCase()));
    }
    if (gstNumber != null && gstNumber!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('gstNumber', gstNumber!.trim().toUpperCase()));
    }

    // Address fields
    if (address != null && address!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('address', address!.trim()));
    }
    if (city != null && city!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('city', city!.trim()));
    }
    if (state != null && state!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('state', state!.trim()));
    }
    if (country != null && country!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('country', country!.trim()));
    } else {
      formData.fields.add(const MapEntry('country', 'India'));
    }

    if (branch != null && branch!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('branch', branch!.trim()));
    }
    if (mainBranch != null && mainBranch!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('mainBranch', mainBranch!.trim()));
    }
    if (website != null && website!.trim().isNotEmpty) {
      formData.fields.add(MapEntry('website', website!.trim()));
    }

    // Business profile fields. null = not sent (unchanged); '' = clear.
    final profileFields = <String, String?>{
      'businessType': businessType,
      'legalName': legalName,
      'tradeName': tradeName,
      'gstRegType': gstRegType,
      'pincode': pincode,
      'gtaTaxMode': gtaTaxMode,
      'udyamNo': udyamNo,
      'upiId': upiId,
      'brandColor': brandColor,
      'documentLanguage': documentLanguage,
      'tagline': tagline,
      'watermarkMode': watermarkMode,
      'defaultTerms': defaultTerms,
      'signatoryName': signatoryName,
      'signatoryDesignation': signatoryDesignation,
      'bankName': bankName,
      'accountHolder': accountHolder,
      'accountNo': accountNo,
      'ifscCode': ifscCode,
      'bankBranch': bankBranch,
    };
    profileFields.forEach((key, value) {
      if (value != null) formData.fields.add(MapEntry(key, value.trim()));
    });

    formData.fields.add(MapEntry('isActive', isActive.toString()));

    // Header badges: badges[i].x; an empty list is sent as clearBadges=true.
    if (badges != null) {
      if (badges!.isEmpty) {
        formData.fields.add(const MapEntry('clearBadges', 'true'));
      }
      for (var i = 0; i < badges!.length; i++) {
        badges![i].toFields().forEach((key, value) {
          formData.fields.add(MapEntry('badges[$i].$key', value));
        });
      }
    }

    // Multipart asset files (e.g. LOGO, SEAL, STAMP)
    if (assetUploads != null && assetUploads.isNotEmpty) {
      for (var i = 0; i < assetUploads.length; i++) {
        final asset = assetUploads[i];
        formData.fields.add(MapEntry('assets[$i].assetType', asset.assetType));

        final fileName = asset.file.path.split(Platform.pathSeparator).last;
        formData.files.add(
          MapEntry(
            'assets[$i].file',
            await MultipartFile.fromFile(
              asset.file.path,
              filename: fileName,
            ),
          ),
        );
      }
    }

    return formData;
  }

  static String? _parsePhone(dynamic value) {
    if (value == null) return null;
    return value.toString();
  }

  static List<String> _stringList(dynamic value) {
    if (value is List) return value.map((e) => e.toString()).toList();
    return const [];
  }

  /// True when the backend enabled [module] for this company. Older backends
  /// send no module list, so everything stays visible there.
  bool hasModule(String module) =>
      enabledModules.isEmpty || enabledModules.contains(module);

  static String _cleanDigits(String? value) {
    if (value == null) return '';
    return value.replaceAll(RegExp(r'[^0-9]'), '');
  }

  CompanyModel copyWith({
    int? companyId,
    String? companyUUID,
    String? companyName,
    String? companyEmail,
    String? whatsappNumber,
    String? contactNo1,
    String? contactNo2,
    String? landlineNo,
    String? tollFreeNumber,
    String? panNumber,
    String? gstNumber,
    String? address,
    String? city,
    String? state,
    String? country,
    String? branch,
    String? mainBranch,
    String? website,
    String? logoBase64,
    String? sealBase64,
    bool? isActive,
    List<CompanyAsset>? assets,
    String? businessType,
    String? legalName,
    String? tradeName,
    String? gstRegType,
    String? stateCode,
    String? pincode,
    String? gtaTaxMode,
    String? udyamNo,
    String? upiId,
    String? brandColor,
    String? documentLanguage,
    String? tagline,
    String? watermarkMode,
    List<CompanyBadge>? badges,
    String? defaultTerms,
    String? signatoryName,
    String? signatoryDesignation,
    String? bankName,
    String? accountHolder,
    String? accountNo,
    String? ifscCode,
    String? bankBranch,
    List<String>? enabledModules,
  }) {
    return CompanyModel(
      companyId: companyId ?? this.companyId,
      companyUUID: companyUUID ?? this.companyUUID,
      companyName: companyName ?? this.companyName,
      companyEmail: companyEmail ?? this.companyEmail,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      contactNo1: contactNo1 ?? this.contactNo1,
      contactNo2: contactNo2 ?? this.contactNo2,
      landlineNo: landlineNo ?? this.landlineNo,
      tollFreeNumber: tollFreeNumber ?? this.tollFreeNumber,
      panNumber: panNumber ?? this.panNumber,
      gstNumber: gstNumber ?? this.gstNumber,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      country: country ?? this.country,
      branch: branch ?? this.branch,
      mainBranch: mainBranch ?? this.mainBranch,
      website: website ?? this.website,
      logoBase64: logoBase64 ?? this.logoBase64,
      sealBase64: sealBase64 ?? this.sealBase64,
      isActive: isActive ?? this.isActive,
      assets: assets ?? this.assets,
      businessType: businessType ?? this.businessType,
      legalName: legalName ?? this.legalName,
      tradeName: tradeName ?? this.tradeName,
      gstRegType: gstRegType ?? this.gstRegType,
      stateCode: stateCode ?? this.stateCode,
      pincode: pincode ?? this.pincode,
      gtaTaxMode: gtaTaxMode ?? this.gtaTaxMode,
      udyamNo: udyamNo ?? this.udyamNo,
      upiId: upiId ?? this.upiId,
      brandColor: brandColor ?? this.brandColor,
      documentLanguage: documentLanguage ?? this.documentLanguage,
      tagline: tagline ?? this.tagline,
      watermarkMode: watermarkMode ?? this.watermarkMode,
      badges: badges ?? this.badges,
      defaultTerms: defaultTerms ?? this.defaultTerms,
      signatoryName: signatoryName ?? this.signatoryName,
      signatoryDesignation: signatoryDesignation ?? this.signatoryDesignation,
      bankName: bankName ?? this.bankName,
      accountHolder: accountHolder ?? this.accountHolder,
      accountNo: accountNo ?? this.accountNo,
      ifscCode: ifscCode ?? this.ifscCode,
      bankBranch: bankBranch ?? this.bankBranch,
      enabledModules: enabledModules ?? this.enabledModules,
      profileComplete: profileComplete,
      missingProfileItems: missingProfileItems,
    );
  }
}

/// A certification badge printed in document headers (COMPANY_BADGE option).
class CompanyBadge {
  final String badgeCode;
  final String? certificateNo;
  /// yyyy-MM-dd; expired badges are not printed.
  final String? validTill;
  /// Display label from the server (read-only).
  final String? label;

  const CompanyBadge({
    required this.badgeCode,
    this.certificateNo,
    this.validTill,
    this.label,
  });

  factory CompanyBadge.fromJson(Map<String, dynamic> json) => CompanyBadge(
        badgeCode: (json['badgeCode'] ?? '').toString(),
        certificateNo: json['certificateNo'] as String?,
        validTill: json['validTill']?.toString(),
        label: json['label'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'badgeCode': badgeCode,
        if (certificateNo != null) 'certificateNo': certificateNo,
        if (validTill != null) 'validTill': validTill,
      };

  /// Multipart form fields (blank values left out).
  Map<String, String> toFields() => {
        'badgeCode': badgeCode,
        if ((certificateNo ?? '').trim().isNotEmpty) 'certificateNo': certificateNo!.trim(),
        if ((validTill ?? '').trim().isNotEmpty) 'validTill': validTill!.trim(),
      };

  CompanyBadge copyWith({String? certificateNo, String? validTill}) => CompanyBadge(
        badgeCode: badgeCode,
        certificateNo: certificateNo ?? this.certificateNo,
        validTill: validTill ?? this.validTill,
        label: label,
      );
}

/// Company asset (logo, seal, signature, stamp).
class CompanyAsset {
  /// URL to show the image: the API streams the stored file, so it works even
  /// when the S3 presigned [fileUrl] has expired or cannot be reached.
  String? get viewUrl {
    final key = filePath?.trim() ?? '';
    if (key.isNotEmpty) {
      return Urls.companyAssetContent(
          assetType.toUpperCase(), key.hashCode.toUnsigned(32).toRadixString(16));
    }
    final url = fileUrl?.trim() ?? '';
    return url.isEmpty ? null : url;
  }

  final int? id;
  final int? companyId;
  final String assetType;
  final String? filePath;
  final String? fileUrl;

  CompanyAsset({
    this.id,
    this.companyId,
    required this.assetType,
    this.filePath,
    this.fileUrl,
  });

  factory CompanyAsset.fromJson(Map<String, dynamic> json) {
    return CompanyAsset(
      id: json['id'] as int?,
      companyId: json['companyId'] as int?,
      assetType: json['assetType'] as String? ?? 'LOGO',
      filePath: json['filePath'] as String?,
      fileUrl: json['fileUrl'] as String?,
    );
  }
}

/// Asset upload helper for multipart requests.
class AssetUpload {
  final String assetType; // LOGO, SEAL, SIGNATURE, STAMP
  final File file;

  AssetUpload({required this.assetType, required this.file});
}
