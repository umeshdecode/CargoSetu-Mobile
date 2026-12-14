import 'dart:io';

import 'package:cargo_setu/company/image_editing/company_image_editor_screen.dart';
import 'package:cargo_setu/company/model/company_model.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/widgets/section_header.dart';
import 'package:cargo_setu/widgets/dial_code_picker.dart';
import 'package:cargo_setu/widgets/api_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

/// Reusable, futuristic company form widget used by both create and edit screens.
///
/// Features:
/// - Logo, seal/stamp and signature upload via Gallery / Camera, with an
///   editor to crop, move, zoom and rotate, and paper-background removal for
///   seal and signature photos
/// - Integrated City, State, Country autocomplete API
/// - Strict field length validations matching database columns
/// - Number-only input constraints on phone fields
/// - Auto-uppercase formatting on PAN & GST
/// - "Same as WhatsApp" instant copy
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

class CompanyFormWidget extends StatefulWidget {
  final CompanyModel? company;
  final bool isSubmitting;
  /// [extraAssets] carries the seal/stamp and signature images picked in the
  /// branding step, uploaded alongside the logo.
  final Future<void> Function(
    CompanyModel company,
    File? logoFile,
    List<AssetUpload> extraAssets,
  ) onSubmit;

  const CompanyFormWidget({
    super.key,
    this.company,
    required this.isSubmitting,
    required this.onSubmit,
  });

  @override
  State<CompanyFormWidget> createState() => _CompanyFormWidgetState();
}

class _CompanyFormWidgetState extends State<CompanyFormWidget> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  AutovalidateMode _autoValidateMode = AutovalidateMode.disabled;

  // ─── Selected Logo File ─────────────────────────────────
  File? _logoFile;

  // ─── Location Autocomplete ──────────────────────────────
  List<LocationSuggestion> _locationSuggestions = [];
  bool _isSearchingLocation = false;

  // ─── Country Codes ──────────────────────────────────────
  // Values come from the COUNTRY_DIAL_CODE table once it loads.
  String _whatsappCode = fallbackDialCode;
  String _contact1Code = fallbackDialCode;
  String _contact2Code = fallbackDialCode;

  // ─── Controllers ────────────────────────────────────────
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _whatsappCtrl;
  late final TextEditingController _contact1Ctrl;
  late final TextEditingController _contact2Ctrl;
  late final TextEditingController _landlineCtrl;
  late final TextEditingController _tollFreeCtrl;
  late final TextEditingController _panCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _countryCtrl;
  late final TextEditingController _branchCtrl;
  late final TextEditingController _mainBranchCtrl;
  late final TextEditingController _websiteCtrl;

  // ─── Business profile (onboarding wizard) ──────────────
  int _currentStep = 0;
  static const _stepTitles = ['Business type', 'Legal & GST', 'Address', 'Branding & bank'];
  String? _businessType;
  // Codes from server option lists (GST_REG_TYPE, GTA_TAX_MODE); defaults
  // come from the list once it loads.
  String? _gstRegType;
  String? _gtaTaxMode;
  final OptionController _options = OptionController.to;
  String? _brandColor;
  String? _documentLanguage;
  String? _watermarkMode;
  late final TextEditingController _taglineCtrl;
  /// Selected header badges in order; certificate no. controllers by badge code.
  final List<CompanyBadge> _badges = [];
  final Map<String, TextEditingController> _badgeCertCtrls = {};
  static const _maxBadges = 6;
  File? _sealFile;
  File? _signatureFile;

  // Photos as picked, before editing, so "Adjust" starts from the original.
  File? _logoSource;
  File? _sealSource;
  File? _signatureSource;
  late final TextEditingController _legalNameCtrl;
  late final TextEditingController _tradeNameCtrl;
  late final TextEditingController _pincodeCtrl;
  late final TextEditingController _udyamCtrl;
  late final TextEditingController _upiCtrl;
  late final TextEditingController _termsCtrl;
  late final TextEditingController _signatoryNameCtrl;
  late final TextEditingController _signatoryDesignationCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _accountHolderCtrl;
  late final TextEditingController _accountNoCtrl;
  late final TextEditingController _ifscCtrl;
  late final TextEditingController _bankBranchCtrl;

  static final _gstinRegex =
      RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');
  static final _panRegex = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]{1}$');

  bool _sameAsWhatsappContact1 = false;
  bool _legalSameAsCompany = false;
  bool _sameAsWhatsappContact2 = false;

  bool get _isEditMode => widget.company != null;

  @override
  void initState() {
    super.initState();
    final c = widget.company;

    _nameCtrl = TextEditingController(text: c?.companyName ?? '');
    _emailCtrl = TextEditingController(text: c?.companyEmail ?? '');

    _whatsappCtrl = TextEditingController(
        text: _stripLeadingCode(c?.whatsappNumber));
    _contact1Ctrl =
        TextEditingController(text: _stripLeadingCode(c?.contactNo1));
    _contact2Ctrl =
        TextEditingController(text: _stripLeadingCode(c?.contactNo2));
    _loadDialCodes();

    _landlineCtrl = TextEditingController(text: c?.landlineNo ?? '');
    _tollFreeCtrl = TextEditingController(text: c?.tollFreeNumber ?? '');
    _panCtrl = TextEditingController(text: c?.panNumber ?? '');
    _gstCtrl = TextEditingController(text: c?.gstNumber ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _cityCtrl = TextEditingController(text: c?.city ?? '');
    _stateCtrl = TextEditingController(text: c?.state ?? '');
    _countryCtrl = TextEditingController(text: c?.country ?? 'India');
    _branchCtrl = TextEditingController(text: c?.branch ?? '');
    _mainBranchCtrl = TextEditingController(text: c?.mainBranch ?? '');
    _websiteCtrl = TextEditingController(text: c?.website ?? '');

    _businessType = c?.businessType;
    _gstRegType = c?.gstRegType;
    _gtaTaxMode = c?.gtaTaxMode;
    _loadOptions();
    _brandColor = c?.brandColor;
    _documentLanguage = c?.documentLanguage;
    _watermarkMode = c?.watermarkMode;
    _taglineCtrl = TextEditingController(text: c?.tagline ?? '');
    for (final b in c?.badges ?? const <CompanyBadge>[]) {
      _badges.add(b);
      _badgeCertCtrls[b.badgeCode] = TextEditingController(text: b.certificateNo ?? '');
    }
    _legalNameCtrl = TextEditingController(text: c?.legalName ?? '');
    _legalSameAsCompany = c != null &&
        (c.legalName ?? '').trim().isNotEmpty &&
        c.legalName!.trim().toLowerCase() == c.companyName.trim().toLowerCase();
    _nameCtrl.addListener(_syncLegalName);
    _tradeNameCtrl = TextEditingController(text: c?.tradeName ?? '');
    _pincodeCtrl = TextEditingController(text: c?.pincode ?? '');
    _udyamCtrl = TextEditingController(text: c?.udyamNo ?? '');
    _upiCtrl = TextEditingController(text: c?.upiId ?? '');
    _termsCtrl = TextEditingController(text: c?.defaultTerms ?? '');
    _signatoryNameCtrl = TextEditingController(text: c?.signatoryName ?? '');
    _signatoryDesignationCtrl =
        TextEditingController(text: c?.signatoryDesignation ?? '');
    _bankNameCtrl = TextEditingController(text: c?.bankName ?? '');
    _accountHolderCtrl = TextEditingController(text: c?.accountHolder ?? '');
    _accountNoCtrl = TextEditingController(text: c?.accountNo ?? '');
    _ifscCtrl = TextEditingController(text: c?.ifscCode ?? '');
    _bankBranchCtrl = TextEditingController(text: c?.bankBranch ?? '');
  }

  /// Loads the dial code table, then picks the default code and splits any saved
  /// numbers (e.g. "+9715xxxxxxxx") into code and number.
  Future<void> _loadDialCodes() async {
    await OptionController.to.loadDialCodes();
    if (!mounted) return;
    final c = widget.company;
    final def = defaultDialCode();
    String pick(String? full, TextEditingController ctrl) {
      final split = splitDialCode(full);
      if (split == null) return def;
      ctrl.text = split.$2;
      return split.$1;
    }
    setState(() {
      _whatsappCode = pick(c?.whatsappNumber, _whatsappCtrl);
      _contact1Code = pick(c?.contactNo1, _contact1Ctrl);
      _contact2Code = pick(c?.contactNo2, _contact2Ctrl);
    });
  }

  String _stripLeadingCode(String? fullNumber) {
    if (fullNumber == null || fullNumber.isEmpty) return '';
    if (fullNumber.startsWith('+91') && fullNumber.length > 3) {
      return fullNumber.substring(3);
    }
    if (fullNumber.startsWith('91') && fullNumber.length == 12) {
      return fullNumber.substring(2);
    }
    return fullNumber;
  }

  void _syncLegalName() {
    if (_legalSameAsCompany && _legalNameCtrl.text != _nameCtrl.text) {
      _legalNameCtrl.text = _nameCtrl.text;
    }
  }

  @override
  void dispose() {
    _nameCtrl.removeListener(_syncLegalName);
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _whatsappCtrl.dispose();
    _contact1Ctrl.dispose();
    _contact2Ctrl.dispose();
    _landlineCtrl.dispose();
    _tollFreeCtrl.dispose();
    _panCtrl.dispose();
    _gstCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _countryCtrl.dispose();
    _branchCtrl.dispose();
    _mainBranchCtrl.dispose();
    _websiteCtrl.dispose();
    for (final c in [
      _legalNameCtrl, _tradeNameCtrl, _pincodeCtrl, _udyamCtrl, _upiCtrl,
      _termsCtrl, _signatoryNameCtrl, _signatoryDesignationCtrl, _bankNameCtrl,
      _accountHolderCtrl, _accountNoCtrl, _ifscCtrl, _bankBranchCtrl, _taglineCtrl,
      ..._badgeCertCtrls.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ─── Pick & edit logo / seal / signature ────────────────
  File? _sourceFor(CompanyImageKind kind) => switch (kind) {
        CompanyImageKind.logo => _logoSource,
        CompanyImageKind.seal => _sealSource,
        CompanyImageKind.signature => _signatureSource,
      };

  Future<void> _pickImage(CompanyImageKind kind, ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        // Larger than the saved size so cropping and zooming stay sharp;
        // the editor saves a smaller file.
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 95,
      );
      if (picked == null) return;
      await _editImage(kind, File(picked.path));
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  /// Opens the editor; keeps the result only when the user taps Done.
  Future<void> _editImage(CompanyImageKind kind, File source) async {
    if (!mounted) return;
    final edited = await CompanyImageEditorScreen.open(
      context,
      source: source,
      kind: kind,
    );
    if (edited == null || !mounted) return;
    setState(() {
      switch (kind) {
        case CompanyImageKind.logo:
          _logoSource = source;
          _logoFile = edited;
        case CompanyImageKind.seal:
          _sealSource = source;
          _sealFile = edited;
        case CompanyImageKind.signature:
          _signatureSource = source;
          _signatureFile = edited;
      }
    });
  }

  void _showLogoPickerSheet() => _showImageSourceSheet(CompanyImageKind.logo);

  void _showImageSourceSheet(CompanyImageKind kind) {
    final title = switch (kind) {
      CompanyImageKind.logo => 'Select Company Logo',
      CompanyImageKind.seal => 'Seal / Stamp',
      CompanyImageKind.signature => 'Signature',
    };
    final tip = switch (kind) {
      CompanyImageKind.logo => null,
      _ => 'Tip: photograph it on plain white paper in good light. '
          'The paper is removed automatically.',
    };
    final original = _sourceFor(kind);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (tip != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    tip,
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _logoPickerOption(
                        icon: Icons.camera_alt_outlined,
                        label: 'Take Photo'.tr,
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickImage(kind, ImageSource.camera);
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _logoPickerOption(
                        icon: Icons.photo_library_outlined,
                        label: 'Choose Gallery'.tr,
                        onTap: () {
                          Navigator.pop(ctx);
                          _pickImage(kind, ImageSource.gallery);
                        },
                      ),
                    ),
                  ],
                ),
                if (original != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _editImage(kind, original);
                      },
                      icon: const Icon(Icons.crop_rotate,
                          color: AppColors.primaryBlue, size: 18),
                      label: Text('Adjust current image'.tr),
                    ),
                  ),
                ],
                if (kind == CompanyImageKind.logo &&
                    (_logoFile != null ||
                        widget.company?.logoUrlOrBase64 != null)) ...[
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _logoFile = null;
                          _logoSource = null;
                        });
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.error, size: 18),
                      label: Text(
                        'Remove Logo'.tr,
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _logoPickerOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: AppColors.bgLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: AppColors.primaryBlue),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Country Code Picker Helper ─────────────────────────
  void _openCountryPicker(Function(String) onSelected) {
    showDialCodePicker(context, onSelect: (code) {
      setState(() => onSelected(code));
    });
  }

  // ─── Location Search (City, State, Country) ──────────────
  Future<void> _searchLocation(String query) async {
    if (query.trim().length < 2) {
      setState(() => _locationSuggestions.clear());
      return;
    }

    setState(() => _isSearchingLocation = true);

    try {
      final results = await LocationService.searchLocations(query);
      if (mounted) {
        setState(() {
          _locationSuggestions = results;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _locationSuggestions.clear());
    } finally {
      if (mounted) setState(() => _isSearchingLocation = false);
    }
  }

  static const _optionLists = [
    OptionLists.businessType,
    OptionLists.gstRegType,
    OptionLists.gtaTaxMode,
    OptionLists.brandColor,
    OptionLists.documentLanguage,
    OptionLists.watermarkMode,
    OptionLists.companyBadge,
  ];

  Future<void> _loadOptions({bool force = false}) async {
    await _options.load(_optionLists, force: force);
    if (!mounted) return;
    setState(() {
      if (_isEditMode) {
        _businessType ??= _options.defaultCode(OptionLists.businessType);
      }
      _gstRegType ??= _defaultGstRegType();
      _gtaTaxMode ??= _options.defaultCode(OptionLists.gtaTaxMode);
    });
  }

  /// Existing company without a GSTIN starts on a type that needs none.
  String? _defaultGstRegType() {
    final hasGstin = (widget.company?.gstNumber ?? '').isNotEmpty;
    if (_isEditMode && !hasGstin) {
      for (final o in _options.list(OptionLists.gstRegType)) {
        if (!o.metaBool('requiresGstin', fallback: true)) return o.code;
      }
    }
    return _options.defaultCode(OptionLists.gstRegType);
  }

  bool get _gstinRequired =>
      _options.find(OptionLists.gstRegType, _gstRegType)?.metaBool('requiresGstin', fallback: true) ?? true;

  bool get _isGtaBusiness =>
      _options.find(OptionLists.businessType, _businessType)?.metaBool('gta') ?? false;

  static const Map<String, IconData> _iconByName = {
    'inventory_2': Icons.inventory_2_outlined,
    'local_shipping': Icons.local_shipping_outlined,
    'hub': Icons.hub_outlined,
    'business': Icons.business_outlined,
    'warehouse': Icons.warehouse_outlined,
  };

  /// Validates the fields of the step on screen (only that step is built).
  bool _validateCurrentStep() {
    setState(() => _autoValidateMode = AutovalidateMode.onUserInteraction);
    if (_businessType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Choose what your business does to continue'.tr)),
      );
      return false;
    }
    return _formKey.currentState!.validate();
  }

  void _goNext() {
    if (!_validateCurrentStep()) return;
    setState(() {
      _currentStep++;
      _autoValidateMode = AutovalidateMode.disabled;
    });
    _scrollToTop();
  }

  void _goBack() {
    if (_currentStep == 0) return;
    setState(() => _currentStep--);
    _scrollToTop();
  }

  /// A new step starts at its first field (e.g. contact details), not at the
  /// scroll position the previous step was left at.
  void _scrollToTop() {
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final position = Scrollable.maybeOf(context)?.position;
      if (position == null) return;
      position.animateTo(
        position.minScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  String _t(TextEditingController c) => c.text.trim();

  void _handleSubmit() {
    if (!_validateCurrentStep()) return;

    final fullWhatsapp = _combineCodeAndNumber(_whatsappCode, _whatsappCtrl.text);
    final fullContact1 = _combineCodeAndNumber(_contact1Code, _contact1Ctrl.text);
    final fullContact2 = _combineCodeAndNumber(_contact2Code, _contact2Ctrl.text);

    final company = CompanyModel(
      companyId: widget.company?.companyId,
      companyUUID: widget.company?.companyUUID,
      companyName: _nameCtrl.text.trim(),
      companyEmail: _emailCtrl.text.trim(),
      whatsappNumber: fullWhatsapp.isNotEmpty ? fullWhatsapp : null,
      contactNo1: fullContact1.isNotEmpty ? fullContact1 : null,
      contactNo2: fullContact2.isNotEmpty ? fullContact2 : null,
      landlineNo: _landlineCtrl.text.trim().isNotEmpty
          ? _landlineCtrl.text.trim()
          : null,
      tollFreeNumber: _tollFreeCtrl.text.trim().isNotEmpty
          ? _tollFreeCtrl.text.trim()
          : null,
      panNumber: _panCtrl.text.trim().toUpperCase(),
      gstNumber: _gstinRequired ? _gstCtrl.text.trim().toUpperCase() : '',
      businessType: _businessType,
      gstRegType: _gstRegType,
      gtaTaxMode: _isGtaBusiness ? _gtaTaxMode : null,
      legalName: _t(_legalNameCtrl),
      tradeName: _t(_tradeNameCtrl),
      pincode: _t(_pincodeCtrl),
      udyamNo: _t(_udyamCtrl),
      upiId: _t(_upiCtrl),
      brandColor: _brandColor ?? '',
      documentLanguage: _documentLanguage,
      tagline: _t(_taglineCtrl),
      watermarkMode: _watermarkMode,
      badges: [
        for (final b in _badges)
          b.copyWith(
            certificateNo: _badgeCertCtrls[b.badgeCode]?.text.trim() ?? '',
            validTill: b.validTill ?? '',
          ),
      ],
      defaultTerms: _t(_termsCtrl),
      signatoryName: _t(_signatoryNameCtrl),
      signatoryDesignation: _t(_signatoryDesignationCtrl),
      bankName: _t(_bankNameCtrl),
      accountHolder: _t(_accountHolderCtrl),
      accountNo: _t(_accountNoCtrl),
      ifscCode: _t(_ifscCtrl).toUpperCase(),
      bankBranch: _t(_bankBranchCtrl),
      address: _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      state: _stateCtrl.text.trim(),
      country: _countryCtrl.text.trim().isNotEmpty
          ? _countryCtrl.text.trim()
          : 'India',
      // The wizard asks only for the main branch; other branches live on the
      // Branches screen. Keep a previously saved current-branch value.
      branch: _branchCtrl.text.trim().isNotEmpty
          ? _branchCtrl.text.trim()
          : (_mainBranchCtrl.text.trim().isNotEmpty
              ? _mainBranchCtrl.text.trim()
              : null),
      mainBranch: _mainBranchCtrl.text.trim().isNotEmpty
          ? _mainBranchCtrl.text.trim()
          : null,
      website: _websiteCtrl.text.trim().isNotEmpty
          ? _websiteCtrl.text.trim()
          : null,
    );

    widget.onSubmit(company, _logoFile, [
      if (_sealFile != null) AssetUpload(assetType: 'SEAL', file: _sealFile!),
      if (_signatureFile != null)
        AssetUpload(assetType: 'SIGNATURE', file: _signatureFile!),
    ]);
  }

  String _combineCodeAndNumber(String code, String number) {
    final cleanNum = number.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanNum.isEmpty) return '';
    final cleanCode = code.replaceAll('+', '');
    return '$cleanCode$cleanNum';
  }

  @override
  Widget build(BuildContext context) {
    final steps = <List<Widget>>[
      _businessTypeStep(),
      [..._basicSection(), ..._taxSection()],
      [..._contactSection(), ..._addressSection()],
      [
        ..._logoSection(),
        ..._brandingSection(),
        ..._bankSection(),
        ..._onlineSection(),
      ],
    ];

    return Form(
      key: _formKey,
      autovalidateMode: _autoValidateMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_isEditMode) ...[
            _buildStepIndicator(),
            const SizedBox(height: 18),
          ],
          if (_isEditMode)
            for (final step in steps) ...step
          else
            ...steps[_currentStep],
          const SizedBox(height: 12),
          _buildNavigationButtons(),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // ─── Existing sections, grouped into wizard steps ────────
  List<Widget> _logoSection() => [
          // ─── LOGO UPLOAD SECTION ──────────────────────────
          _buildLogoUploadCard(),
          const SizedBox(height: 20),

      ];

  List<Widget> _basicSection() => [
          // ─── SECTION 1: BASIC INFO ────────────────────────
          _buildCardContainer(
            icon: Icons.business,
            title: 'Basic Information'.tr,
            children: [
              _buildField(
                controller: _nameCtrl,
                label: 'Company Name'.tr,
                hint: 'e.g. Setu Logistics Pvt Ltd'.tr,
                icon: Icons.business_center_outlined,
                isRequired: true,
                maxLength: 150,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Company name is required'.tr;
                  }
                  if (v.trim().length < 3) {
                    return 'Must be at least 3 characters'.tr;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              _buildField(
                controller: _emailCtrl,
                label: 'Company Email'.tr,
                hint: 'official@company.com'.tr,
                icon: Icons.email_outlined,
                isRequired: true,
                maxLength: 150,
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Company email is required'.tr;
                  }
                  if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
                      .hasMatch(v.trim())) {
                    return 'Enter a valid email address'.tr;
                  }
                  return null;
                },
              ),
            ],
          ),

          const SizedBox(height: 20),

      ];

  List<Widget> _contactSection() => [
          // ─── SECTION 2: CONTACT DETAILS ───────────────────
          _buildCardContainer(
            icon: Icons.phone_in_talk,
            title: 'Contact Details'.tr,
            children: [
              _buildPhoneField(
                controller: _whatsappCtrl,
                label: 'WhatsApp Number'.tr,
                hint: '9876543210',
                countryCode: _whatsappCode,
                isRequired: true,
                onCodeTap: () => _openCountryPicker((c) => _whatsappCode = c),
                onChanged: (val) {
                  if (_sameAsWhatsappContact1) {
                    _contact1Ctrl.text = val;
                    _contact1Code = _whatsappCode;
                  }
                  if (_sameAsWhatsappContact2) {
                    _contact2Ctrl.text = val;
                    _contact2Code = _whatsappCode;
                  }
                },
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'WhatsApp number is required'.tr;
                  }
                  if (v.trim().length < 7 || v.trim().length > 15) {
                    return 'Enter 7-15 digits'.tr;
                  }
                  return null;
                },
              ),

              const SizedBox(height: 8),

              // Same as WhatsApp Checkbox 1
              _buildSameAsCheckbox(
                label: 'Primary contact same as WhatsApp'.tr,
                value: _sameAsWhatsappContact1,
                onChanged: (val) {
                  setState(() {
                    _sameAsWhatsappContact1 = val ?? false;
                    if (_sameAsWhatsappContact1) {
                      _contact1Ctrl.text = _whatsappCtrl.text;
                      _contact1Code = _whatsappCode;
                    }
                  });
                },
              ),

              const SizedBox(height: 8),

              _buildPhoneField(
                controller: _contact1Ctrl,
                label: 'Primary Contact (Contact No. 1)'.tr,
                hint: '9876543210',
                countryCode: _contact1Code,
                isRequired: true,
                readOnly: _sameAsWhatsappContact1,
                onCodeTap: () => _openCountryPicker((c) => _contact1Code = c),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Primary contact number is required'.tr;
                  }
                  if (v.trim().length < 7 || v.trim().length > 15) {
                    return 'Enter 7-15 digits'.tr;
                  }
                  return null;
                },
              ),

              const SizedBox(height: 8),

              // Same as WhatsApp Checkbox 2
              _buildSameAsCheckbox(
                label: 'Alternate contact same as WhatsApp'.tr,
                value: _sameAsWhatsappContact2,
                onChanged: (val) {
                  setState(() {
                    _sameAsWhatsappContact2 = val ?? false;
                    if (_sameAsWhatsappContact2) {
                      _contact2Ctrl.text = _whatsappCtrl.text;
                      _contact2Code = _whatsappCode;
                    }
                  });
                },
              ),

              const SizedBox(height: 8),

              _buildPhoneField(
                controller: _contact2Ctrl,
                label: 'Alternate Contact (Contact No. 2)'.tr,
                hint: 'Optional'.tr,
                countryCode: _contact2Code,
                readOnly: _sameAsWhatsappContact2,
                onCodeTap: () => _openCountryPicker((c) => _contact2Code = c),
              ),

              const SizedBox(height: 16),

              _buildField(
                controller: _landlineCtrl,
                label: 'Landline Number'.tr,
                hint: 'e.g. 079-12345678',
                icon: Icons.phone_callback_outlined,
                maxLength: 20,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9\-]')),
                ],
              ),

              const SizedBox(height: 16),

              _buildField(
                controller: _tollFreeCtrl,
                label: 'Toll-Free Number'.tr,
                hint: 'e.g. 1800-123-4567',
                icon: Icons.support_agent_outlined,
                maxLength: 20,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9\-]')),
                ],
              ),
            ],
          ),

          const SizedBox(height: 20),

      ];

  List<Widget> _addressSection() => [
          // ─── SECTION 4: ADDRESS (WITH CITY AUTOCOMPLETE) ──
          _buildCardContainer(
            icon: Icons.location_on,
            title: 'Registered Address'.tr,
            children: [
              _buildField(
                controller: _addressCtrl,
                label: 'Street Address'.tr,
                hint: 'Full physical address (Shop / Office / Plot / Area)'.tr,
                icon: Icons.location_on_outlined,
                isRequired: true,
                maxLength: 300,
                maxLines: 2,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Address is required'.tr
                    : null,
              ),

              const SizedBox(height: 16),

              // City field with Autocomplete trigger
              _buildField(
                controller: _cityCtrl,
                label: 'City (Search or Type)'.tr,
                hint: 'e.g. Ahmedabad, Mumbai, Delhi'.tr,
                icon: Icons.location_city_outlined,
                isRequired: true,
                maxLength: 100,
                onChanged: (v) {
                  _searchLocation(v);
                },
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'City is required'
                    : null,
              ),

              // Location Search Indicator
              if (_isSearchingLocation)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Searching places...'.tr,
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),

              // Suggestions Dropdown
              if (_locationSuggestions.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 8, bottom: 8),
                  constraints: const BoxConstraints(maxHeight: 210),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primaryBlue.withValues(alpha: 0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: _locationSuggestions.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: Colors.grey.shade200),
                    itemBuilder: (_, index) {
                      final s = _locationSuggestions[index];
                      return ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.primaryBlue,
                        ),
                        title: Text(
                          s.city.isNotEmpty ? s.city : s.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (s.state.isNotEmpty) s.state,
                            if (s.country.isNotEmpty) s.country,
                          ].join(', '),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        onTap: () {
                          final selectedCity =
                              s.city.isNotEmpty ? s.city : s.name;
                          _cityCtrl.text = selectedCity;
                          _stateCtrl.text = s.state;
                          if (s.country.isNotEmpty) {
                            _countryCtrl.text = s.country;
                          }
                          setState(() {
                            _locationSuggestions.clear();
                          });
                        },
                      );
                    },
                  ),
                ),

              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      controller: _stateCtrl,
                      label: 'State'.tr,
                      hint: 'State'.tr,
                      icon: Icons.map_outlined,
                      isRequired: true,
                      maxLength: 100,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'State is required'.tr
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      controller: _countryCtrl,
                      label: 'Country'.tr,
                      hint: 'India',
                      icon: Icons.public_outlined,
                      isRequired: true,
                      maxLength: 100,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Country is required'.tr
                          : null,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              _buildField(
                controller: _mainBranchCtrl,
                label: 'Main branch name'.tr,
                hint: 'e.g. Head Office, Ahmedabad'.tr,
                icon: Icons.hub_outlined,
                maxLength: 100,
              ),
              const SizedBox(height: 6),
              Text(
                'Add more branches later from Company profile > Branches.'.tr,
                style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),

              const SizedBox(height: 16),

              _buildField(
                controller: _pincodeCtrl,
                label: 'Pincode'.tr,
                hint: 'e.g. 380015',
                icon: Icons.pin_drop_outlined,
                isRequired: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Pincode is required'.tr;
                  if (!RegExp(r'^[1-9][0-9]{5}$').hasMatch(t)) {
                    return 'Enter a valid 6-digit pincode'.tr;
                  }
                  return null;
                },
              ),
            ],
          ),

          const SizedBox(height: 20),

      ];

  List<Widget> _onlineSection() => [
          // ─── SECTION 5: ONLINE PRESENCE ───────────────────
          _buildCardContainer(
            icon: Icons.language,
            title: 'Online Presence'.tr,
            children: [
              _buildField(
                controller: _websiteCtrl,
                label: 'Website URL'.tr,
                hint: 'https://www.cargosetu.com',
                icon: Icons.link_outlined,
                maxLength: 255,
                keyboardType: TextInputType.url,
              ),
            ],
          ),

          const SizedBox(height: 32),

      ];

  // ─── Step indicator & navigation ─────────────────────────
  Widget _buildStepIndicator() {
    return Row(
      children: [
        for (var i = 0; i < _stepTitles.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= _currentStep
                        ? AppColors.primaryBlue
                        : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _stepTitles[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: i == _currentStep ? FontWeight.w700 : FontWeight.w500,
                    color: i == _currentStep
                        ? AppColors.primaryBlue
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (i < _stepTitles.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }

  Widget _buildNavigationButtons() {
    final isLast = _isEditMode || _currentStep == _stepTitles.length - 1;
    return Row(
      children: [
        if (!_isEditMode && _currentStep > 0) ...[
          Expanded(
            child: SizedBox(
              height: 54,
              child: OutlinedButton(
                onPressed: widget.isSubmitting ? null : _goBack,
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text('Back'.tr),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          flex: 2,
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton(
              onPressed: widget.isSubmitting
                  ? null
                  : (isLast ? _handleSubmit : _goNext),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: widget.isSubmitting
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      isLast
                          ? (_isEditMode ? 'Update Company'.tr : 'Create Company'.tr)
                          : 'Continue',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── Step 1: Business type ───────────────────────────────
  List<Widget> _businessTypeStep() {
    final options = _options.list(OptionLists.businessType);
    return [
      _buildCardContainer(
        icon: Icons.category_outlined,
        title: 'What does your business do?'.tr,
        children: [
          if (_isEditMode)
            Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Changing this only adds or hides modules. Your existing customers and documents stay.'.tr,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ),
          if (options.isEmpty) _optionsLoadingOrError(),
          for (final o in options) ...[
            _businessTypeCard(
              o.code,
              _iconByName[o.icon] ?? Icons.category_outlined,
              o.label,
              o.description ?? '',
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
      const SizedBox(height: 20),
    ];
  }

  Widget _optionsLoadingOrError() {
    return Obx(() {
      if (_options.isLoading.value) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return Column(
        children: [
          Text(
            _options.error.value ?? 'Options are not available.'.tr,
            style: const TextStyle(fontSize: 12.5, color: AppColors.error),
          ),
          TextButton(
            onPressed: () => _loadOptions(force: true),
            child: Text('Try again'.tr),
          ),
        ],
      );
    });
  }

  Widget _businessTypeCard(String value, IconData icon, String title, String subtitle) {
    final selected = _businessType == value;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _businessType = value),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryBlueLight : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primaryBlue : const Color(0xFFE2E8F0),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 30, color: AppColors.primaryBlue),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.3)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? AppColors.primaryBlue : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  // ─── Step 2: Legal & GST ─────────────────────────────────
  Widget _choiceChips({
    required List<(String, String)> options,
    required String? value,
    required ValueChanged<String> onChanged,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(o.$2),
            selected: value == o.$1,
            onSelected: (_) => onChanged(o.$1),
            selectedColor: AppColors.primaryBlueLight,
            labelStyle: TextStyle(
              fontSize: 12.5,
              fontWeight: value == o.$1 ? FontWeight.w700 : FontWeight.w500,
              color: value == o.$1 ? AppColors.primaryBlue : AppColors.textPrimary,
            ),
          ),
      ],
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary)),
      );

  List<Widget> _taxSection() {
    final registered = _gstinRequired;
    final showGta = _isGtaBusiness;
    return [
      _buildCardContainer(
        icon: Icons.receipt_long,
        title: 'Legal & GST details'.tr,
        children: [
          _buildSameAsCheckbox(
            label: 'Legal name is the same as company name'.tr,
            value: _legalSameAsCompany,
            onChanged: (val) {
              setState(() {
                _legalSameAsCompany = val ?? false;
                if (_legalSameAsCompany) _legalNameCtrl.text = _nameCtrl.text;
              });
            },
          ),
          const SizedBox(height: 10),
          _buildField(
            controller: _legalNameCtrl,
            label: 'Legal name (as on PAN/GST)'.tr,
            hint: 'Name exactly as on PAN / GST certificate'.tr,
            icon: Icons.gavel_outlined,
            maxLength: 200,
            readOnly: _legalSameAsCompany,
          ),
          const SizedBox(height: 16),
          _buildField(
            controller: _tradeNameCtrl,
            label: 'Trade name'.tr,
            hint: 'Optional'.tr,
            icon: Icons.storefront_outlined,
            maxLength: 200,
          ),
          const SizedBox(height: 16),
          _label('GST registration'.tr),
          _choiceChips(
            options: [
              for (final o in _options.list(OptionLists.gstRegType)) (o.code, o.label),
            ],
            value: _gstRegType,
            onChanged: (v) => setState(() => _gstRegType = v),
          ),
          const SizedBox(height: 16),
          if (registered) ...[
            _buildField(
              controller: _gstCtrl,
              label: 'GSTIN',
              hint: 'e.g. 24ABCDE1234F1Z5'.tr,
              icon: Icons.account_balance_outlined,
              isRequired: true,
              maxLength: 15,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                UpperCaseTextFormatter(),
              ],
              onChanged: (v) {
                final g = v.trim().toUpperCase();
                // PAN is characters 3-12 of the GSTIN.
                if (_gstinRegex.hasMatch(g) && _panCtrl.text.trim().isEmpty) {
                  _panCtrl.text = g.substring(2, 12);
                }
                setState(() {});
              },
              suffixIcon: _gstinRegex.hasMatch(_gstCtrl.text.trim().toUpperCase())
                  ? const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 20)
                  : null,
              validator: (v) {
                final g = v?.trim().toUpperCase() ?? '';
                if (g.isEmpty) return 'GSTIN is required when GST registered'.tr;
                if (!_gstinRegex.hasMatch(g)) return 'Invalid GSTIN (15 characters)'.tr;
                return null;
              },
            ),
            const SizedBox(height: 16),
          ],
          _buildField(
            controller: _panCtrl,
            label: 'PAN',
            hint: registered ? 'Filled from GSTIN'.tr : 'Optional, e.g. ABCDE1234F'.tr,
            icon: Icons.badge_outlined,
            maxLength: 10,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
              UpperCaseTextFormatter(),
            ],
            validator: (v) {
              final p = v?.trim().toUpperCase() ?? '';
              if (p.isEmpty) return null;
              if (!_panRegex.hasMatch(p)) return 'Invalid PAN (e.g. ABCDE1234F)'.tr;
              final g = _gstCtrl.text.trim().toUpperCase();
              if (registered && _gstinRegex.hasMatch(g) && g.substring(2, 12) != p) {
                return "PAN doesn't match the GSTIN".tr;
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          _buildField(
            controller: _udyamCtrl,
            label: 'Udyam / MSME number'.tr,
            hint: 'Optional, e.g. UDYAM-GJ-01-0012345'.tr,
            icon: Icons.workspace_premium_outlined,
            maxLength: 30,
            textCapitalization: TextCapitalization.characters,
          ),
          if (showGta) ...[
            const SizedBox(height: 16),
            _label('GST on freight (GTA)'.tr),
            _choiceChips(
              options: [
                for (final o in _options.list(OptionLists.gtaTaxMode)) (o.code, o.label),
              ],
              value: _gtaTaxMode,
              onChanged: (v) => setState(() => _gtaTaxMode = v),
            ),
            if ((_options.find(OptionLists.gtaTaxMode, _gtaTaxMode)?.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                _options.find(OptionLists.gtaTaxMode, _gtaTaxMode)!.description!,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ],
          ],
        ],
      ),
      const SizedBox(height: 20),
    ];
  }

  // ─── Step 4: Branding & bank ─────────────────────────────
  String? _existingAsset(String type) {
    final company = widget.company;
    if (company == null) return null;
    if (type == 'SEAL') {
      return company.assetViewUrl('SEAL') ?? company.assetViewUrl('STAMP');
    }
    return company.assetViewUrl(type);
  }

  Widget _assetTile(String title, File? file, String? existing, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 110,
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 60,
                child: file != null
                    ? Image.file(file, fit: BoxFit.contain)
                    : existing != null
                        ? _buildImageFromUrlOrBase64(existing, fit: BoxFit.contain)
                        : const Icon(Icons.add_photo_alternate_outlined,
                            size: 30, color: AppColors.primaryBlue),
              ),
              const SizedBox(height: 6),
              Text(title,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _brandingSection() {
    return [
      _buildCardContainer(
        icon: Icons.draw_outlined,
        title: 'Seal, signature & brand colour'.tr,
        children: [
          Text(
            'These appear on your quotations, LRs and invoices. A photo of your stamp or signature on white paper is cleaned up so only the ink shows. You can skip them now and add them later.'.tr,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _assetTile('Seal / stamp'.tr, _sealFile, _existingAsset('SEAL'),
                  () => _showImageSourceSheet(CompanyImageKind.seal)),
              const SizedBox(width: 12),
              _assetTile('Signature'.tr, _signatureFile, _existingAsset('SIGNATURE'),
                  () => _showImageSourceSheet(CompanyImageKind.signature)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildField(
                  controller: _signatoryNameCtrl,
                  label: 'Authorised signatory'.tr,
                  hint: 'Full name'.tr,
                  icon: Icons.person_outline,
                  maxLength: 150,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildField(
                  controller: _signatoryDesignationCtrl,
                  label: 'Designation'.tr,
                  hint: 'e.g. Proprietor'.tr,
                  icon: Icons.work_outline,
                  maxLength: 100,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _label('Brand colour'.tr),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final hex in _options
                  .list(OptionLists.brandColor)
                  .map((o) => o.metaString('hex') ?? o.code)
                  .where((h) => RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(h)))
                GestureDetector(
                  onTap: () => setState(() => _brandColor = hex),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Color(int.parse('FF${hex.substring(1)}', radix: 16)),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _brandColor == hex ? Colors.black : Colors.white,
                        width: 3,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          ..._documentLanguagePicker(),
          _buildField(
            controller: _taglineCtrl,
            label: 'Tagline'.tr,
            hint: 'e.g. Trusted household movers since 2005'.tr,
            icon: Icons.short_text,
            maxLength: 200,
          ),
          const SizedBox(height: 16),
          ..._watermarkPicker(),
          ..._badgePicker(),
          _buildField(
            controller: _termsCtrl,
            label: 'Default terms & conditions'.tr,
            hint: 'Printed at the bottom of quotations and invoices'.tr,
            icon: Icons.notes_outlined,
            maxLength: 2000,
            maxLines: 4,
          ),
        ],
      ),
      const SizedBox(height: 20),
    ];
  }

  /// PDF language for quotations, LRs and invoices (DOCUMENT_LANGUAGE: English, Hindi, both).
  List<Widget> _documentLanguagePicker() {
    final langs = _options.list(OptionLists.documentLanguage);
    if (langs.isEmpty) return const [];
    final selected = _documentLanguage ?? _options.defaultCode(OptionLists.documentLanguage);
    return [
      _label('PDF language'.tr),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in langs)
            ChoiceChip(
              label: Text(o.label),
              selected: selected == o.code,
              onSelected: (_) => setState(() => _documentLanguage = o.code),
            ),
        ],
      ),
      const SizedBox(height: 16),
    ];
  }

  /// Faint watermark behind every page (WATERMARK_MODE: none, logo, "COPY").
  List<Widget> _watermarkPicker() {
    final modes = _options.list(OptionLists.watermarkMode);
    if (modes.isEmpty) return const [];
    final selected = _watermarkMode ?? _options.defaultCode(OptionLists.watermarkMode);
    return [
      _label('Watermark on documents'.tr),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in modes)
            ChoiceChip(
              label: Text(o.label),
              selected: selected == o.code,
              onSelected: (_) => setState(() => _watermarkMode = o.code),
            ),
        ],
      ),
      const SizedBox(height: 16),
    ];
  }

  /// Certification badges printed in the header (COMPANY_BADGE: MSME, IBA approved, ISO ...).
  List<Widget> _badgePicker() {
    final options = _options.list(OptionLists.companyBadge);
    if (options.isEmpty) return const [];
    final chosen = _badges.map((b) => b.badgeCode).toSet();
    return [
      _label('Certifications shown on documents'.tr),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            FilterChip(
              label: Text(o.label),
              selected: chosen.contains(o.code),
              onSelected: (on) => setState(() {
                if (on) {
                  if (_badges.length >= _maxBadges) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('You can show up to @n badges.'.trParams({'n': '$_maxBadges'}))));
                    return;
                  }
                  _badges.add(CompanyBadge(badgeCode: o.code, label: o.label));
                  _badgeCertCtrls.putIfAbsent(o.code, () => TextEditingController());
                } else {
                  _badges.removeWhere((b) => b.badgeCode == o.code);
                }
              }),
            ),
        ],
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < _badges.length; i++) _badgeDetails(i, options),
      const SizedBox(height: 4),
    ];
  }

  Widget _badgeDetails(int i, List<OptionItem> options) {
    final b = _badges[i];
    final label = options.firstWhereOrNull((o) => o.code == b.badgeCode)?.label ?? b.label ?? b.badgeCode;
    final till = (b.validTill ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: _buildField(
              controller: _badgeCertCtrls[b.badgeCode]!,
              label: '@name certificate no.'.trParams({'name': label}),
              hint: 'Optional'.tr,
              icon: Icons.verified_outlined,
              maxLength: 60,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(top: 22),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.event, size: 18),
                label: Text(till.isEmpty ? 'Valid till'.tr : till, overflow: TextOverflow.ellipsis),
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.tryParse(till) ?? now.add(const Duration(days: 365)),
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 20),
                  );
                  if (picked == null || !mounted) return;
                  final iso = '${picked.year.toString().padLeft(4, '0')}-'
                      '${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                  setState(() => _badges[i] = b.copyWith(validTill: iso));
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _bankSection() {
    return [
      _buildCardContainer(
        icon: Icons.account_balance,
        title: 'Bank & UPI (for invoices)'.tr,
        children: [
          _buildField(
            controller: _bankNameCtrl,
            label: 'Bank name'.tr,
            hint: 'e.g. State Bank of India'.tr,
            icon: Icons.account_balance_outlined,
            maxLength: 150,
          ),
          const SizedBox(height: 16),
          _buildField(
            controller: _accountHolderCtrl,
            label: 'Account holder name'.tr,
            hint: 'As per bank records'.tr,
            icon: Icons.person_outline,
            maxLength: 150,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildField(
                  controller: _accountNoCtrl,
                  label: 'Account number'.tr,
                  hint: 'e.g. 123456789012',
                  icon: Icons.numbers,
                  maxLength: 34,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                  ],
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return null;
                    if (t.length < 6) return 'Too short'.tr;
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildField(
                  controller: _ifscCtrl,
                  label: 'IFSC',
                  hint: 'e.g. SBIN0001234'.tr,
                  icon: Icons.qr_code_2,
                  maxLength: 11,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                    UpperCaseTextFormatter(),
                  ],
                  validator: (v) {
                    final t = v?.trim().toUpperCase() ?? '';
                    if (t.isEmpty) return null;
                    if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(t)) {
                      return 'Invalid IFSC'.tr;
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildField(
            controller: _bankBranchCtrl,
            label: 'Bank branch'.tr,
            hint: 'Optional'.tr,
            icon: Icons.location_city_outlined,
            maxLength: 150,
          ),
          const SizedBox(height: 16),
          _buildField(
            controller: _upiCtrl,
            label: 'UPI ID'.tr,
            hint: 'e.g. setumovers@okaxis (shown as a QR on invoices)'.tr,
            icon: Icons.qr_code,
            maxLength: 100,
            validator: (v) {
              final t = v?.trim() ?? '';
              if (t.isEmpty) return null;
              if (!RegExp(r'^[a-zA-Z0-9._-]{2,256}@[a-zA-Z]{2,64}$').hasMatch(t)) {
                return 'Invalid UPI ID'.tr;
              }
              return null;
            },
          ),
        ],
      ),
      const SizedBox(height: 20),
    ];
  }

  // ─── Futuristic Logo Upload Card ──────────────────────────
  Widget _buildLogoUploadCard() {
    final existingLogo = widget.company?.logoUrlOrBase64;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Logo Display / Picker Box
          GestureDetector(
            onTap: _showLogoPickerSheet,
            child: Stack(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlueLight,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.primaryBlue.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(17),
                    child: _logoFile != null
                        ? Image.file(_logoFile!, fit: BoxFit.contain)
                        : (existingLogo != null && existingLogo.isNotEmpty)
                            ? _buildImageFromUrlOrBase64(existingLogo)
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo_outlined,
                                      size: 28, color: AppColors.primaryBlue),
                                  SizedBox(height: 4),
                                  Text(
                                    'Logo'.tr,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryBlue,
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ),
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.edit, size: 10, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Company Brand Logo'.tr,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Upload a JPG or PNG, then crop, move, zoom or rotate it to fit. It will appear on your LR, Invoices & Quotations.'.tr,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _showLogoPickerSheet,
                  child: Text(
                    _logoFile != null || existingLogo != null
                        ? 'Change Brand Logo'.tr
                        : 'Upload Logo'.tr,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageFromUrlOrBase64(String source, {BoxFit fit = BoxFit.cover}) {
    return ApiImage(source,
        fit: fit, fallback: const Icon(Icons.business, size: 32));
  }

  // ─── Section Card Wrapper ─────────────────────────────────
  Widget _buildCardContainer({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            icon: icon,
            title: title,
            padding: const EdgeInsets.only(bottom: 14),
          ),
          ...children,
        ],
      ),
    );
  }

  // ─── Same as WhatsApp Checkbox ────────────────────────────
  Widget _buildSameAsCheckbox({
    required String label,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 24,
          height: 24,
          child: Checkbox(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.primaryBlue,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  // ─── Phone Field with Country Picker ──────────────────────
  Widget _buildPhoneField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String countryCode,
    required VoidCallback onCodeTap,
    bool isRequired = false,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
    FormFieldValidator<String>? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            children: isRequired
                ? [
                    const TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: readOnly ? null : onCodeTap,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: readOnly ? const Color(0xFFF1F5F9) : Colors.white,
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text(
                      countryCode,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down,
                        size: 18, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                controller: controller,
                keyboardType: TextInputType.number,
                maxLength: 15,
                readOnly: readOnly,
                validator: validator,
                onChanged: onChanged,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: hint,
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textHint,
                  ),
                  filled: true,
                  fillColor:
                      readOnly ? const Color(0xFFF1F5F9) : Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: AppColors.borderFocused, width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.error),
                  ),
                  errorStyle: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ─── Standard Text Field ──────────────────────────────────
  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool isRequired = false,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int maxLines = 1,
    int? maxLength,
    bool readOnly = false,
    FormFieldValidator<String>? validator,
    ValueChanged<String>? onChanged,
    List<TextInputFormatter>? inputFormatters,
    AutovalidateMode? autovalidateMode,
    Widget? suffixIcon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
            children: isRequired
                ? [
                    const TextSpan(
                      text: ' *',
                      style: TextStyle(color: AppColors.error),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          maxLines: maxLines,
          maxLength: maxLength,
          readOnly: readOnly,
          validator: validator,
          onChanged: onChanged,
          inputFormatters: inputFormatters,
          autovalidateMode: autovalidateMode ?? _autoValidateMode,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: AppColors.textHint,
            ),
            prefixIcon: Icon(icon, size: 20, color: AppColors.textSecondary),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: readOnly ? const Color(0xFFF1F5F9) : Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: AppColors.borderFocused, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.error),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.error, width: 2),
            ),
            errorStyle: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
