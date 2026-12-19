import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:cargo_setu/util/close_screen.dart';
import 'package:cargo_setu/widgets/app_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../models/load_post_model.dart';
import '../models/marketplace_enums.dart';
import '../services/marketplace_service.dart';
import '../widgets/city_autocomplete_field.dart';
import '../widgets/load_card_widget.dart' show cargoLabel, paymentTermLabel;
import '../widgets/truck_body_icon.dart';
import '../widgets/vehicle_type_picker.dart';
import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';

/// Clean multi-step form to post freight load demand.
/// Designed for easy data entry by shippers with clear visual sections,
/// validation, and zero internal database ID exposure.
class CreateLoadPostScreen extends StatefulWidget {
  final MarketplaceService? service;

  /// When set, the screen edits this load instead of creating a new one.
  final LoadPostModel? existing;

  const CreateLoadPostScreen({super.key, this.service, this.existing});

  @override
  State<CreateLoadPostScreen> createState() => _CreateLoadPostScreenState();
}

class _CreateLoadPostScreenState extends State<CreateLoadPostScreen> {
  final _formKey = GlobalKey<FormState>();
  late final MarketplaceService _service =
      widget.service ?? MarketplaceService();

  // Route Controllers & Coordinates
  final _originCityCtrl = TextEditingController();
  final _originStateCtrl = TextEditingController();
  final _originAddressCtrl = TextEditingController();
  double? _originLat;
  double? _originLng;

  final _destCityCtrl = TextEditingController();
  final _destStateCtrl = TextEditingController();
  final _destAddressCtrl = TextEditingController();
  double? _destLat;
  double? _destLng;

  // Dates
  DateTime? _pickupDate = DateTime.now().add(const Duration(days: 1));
  DateTime? _deliveryDate = DateTime.now().add(const Duration(days: 3));

  // Cargo Specs
  CargoType _cargoType = CargoType.GENERAL;
  final _weightCtrl = TextEditingController();
  CapacityUnit _weightUnit = CapacityUnit.TONNE;
  final _volumeCtrl = TextEditingController();
  final _packageCountCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();

  // Truck Requirement
  /// VEHICLE_BODY_TYPE / VEHICLE_LENGTH codes; null means any truck / any length.
  String? _bodyCode;
  String? _lengthCode;
  bool _instantBook = true;
  bool _fixedPrice = false;
  final _lengthCtrl = TextEditingController();

  // Commercials
  final _priceCtrl = TextEditingController();
  String _priceType = 'FIXED';
  PaymentTermType _paymentTerms = PaymentTermType.ADVANCE_PERCENT;
  int _advancePct = 50;

  bool _isSubmitting = false;

  bool get _isEdit => widget.existing?.listingId != null;

  @override
  void initState() {
    super.initState();
    _prefillFromExisting();
    // Truck types, cargo types and payment terms come from the database.
    Future.wait([
      VehicleCatalog.load(),
      OptionController.to.load([OptionLists.mktCargoType, OptionLists.mktPaymentTerm]),
    ]).then((_) {
      if (!mounted) return;
      setState(() {
        // Older posts saved labels like "Open Body"; keep only codes the catalogue knows.
        if (VehicleCatalog.bodyLabel(_bodyCode) == null) _bodyCode = null;
        if (VehicleCatalog.lengthLabel(_lengthCode) == null) _lengthCode = null;
      });
    });
  }

  /// Edit mode: fill the form with the load being edited.
  void _prefillFromExisting() {
    final l = widget.existing;
    if (l == null) return;
    String num(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());
    _originCityCtrl.text = l.originCity;
    _originStateCtrl.text = l.originState ?? '';
    _originAddressCtrl.text = l.originAddress ?? '';
    _originLat = l.originLat;
    _originLng = l.originLng;
    _destCityCtrl.text = l.destinationCity;
    _destStateCtrl.text = l.destinationState ?? '';
    _destAddressCtrl.text = l.destinationAddress ?? '';
    _destLat = l.destinationLat;
    _destLng = l.destinationLng;
    _pickupDate = DateTime.tryParse(l.pickupFrom ?? '') ?? _pickupDate;
    _deliveryDate = DateTime.tryParse(l.deliveryTo ?? l.deliveryFrom ?? '') ?? _deliveryDate;
    _cargoType = l.cargoType;
    _weightCtrl.text = num(l.weight);
    _weightUnit = l.weightUnit;
    _volumeCtrl.text = num(l.volume);
    _packageCountCtrl.text = l.packageCount?.toString() ?? '';
    _descriptionCtrl.text = l.cargoDescription ?? '';
    _bodyCode = l.requiredBodyType;
    _lengthCode = l.requiredLengthCode;
    _instantBook = l.instantBook;
    _fixedPrice = !l.priceNegotiable;
    _lengthCtrl.text = num(l.requiredTruckLength);
    _priceCtrl.text = num(l.askingPrice);
    if (l.priceType == 'FIXED' || l.priceType == 'PER_TON') _priceType = l.priceType!;
    _paymentTerms = l.paymentTerms;
    if (l.advancePercentage != null) _advancePct = l.advancePercentage!;
  }

  double? get _estimatedDistanceKm => LocationService.estimateCityDistanceKm(
    originLat: _originLat,
    originLng: _originLng,
    originCity: _originCityCtrl.text,
    destLat: _destLat,
    destLng: _destLng,
    destCity: _destCityCtrl.text,
  );

  @override
  void dispose() {
    _originCityCtrl.dispose();
    _originStateCtrl.dispose();
    _originAddressCtrl.dispose();
    _destCityCtrl.dispose();
    _destStateCtrl.dispose();
    _destAddressCtrl.dispose();
    _weightCtrl.dispose();
    _volumeCtrl.dispose();
    _packageCountCtrl.dispose();
    _descriptionCtrl.dispose();
    _lengthCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final distKm = _estimatedDistanceKm;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF0F172A)),
          onPressed: () => Get.back(),
        ),
        title: Text(
          _isEdit ? 'Edit Load Post'.tr : 'Post Freight Load'.tr,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E8F0), height: 1),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── Section 1: Route ───
              _sectionCard(
                title: '1. Route & Schedule'.tr,
                icon: Icons.navigation_outlined,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: CityAutocompleteField(
                          controller: _originCityCtrl,
                          label: 'Origin City (Pickup) *'.tr,
                          hint: 'e.g. Mumbai, Pune'.tr,
                          prefixIcon: const Icon(
                            Icons.circle,
                            size: 10,
                            color: Color(0xFF10B981),
                          ),
                          validator: (v) => v?.trim().isEmpty == true
                              ? 'Origin city is required'.tr
                              : null,
                          onLocationSelected: (loc) {
                            setState(() {
                              _originStateCtrl.text = loc.state;
                              _originLat = loc.latitude;
                              _originLng = loc.longitude;
                            });
                          },
                          onChanged: (_) => setState(() {
                            _originLat = null;
                            _originLng = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _textInput(
                          controller: _originStateCtrl,
                          label: 'Origin State'.tr,
                          hint: 'State'.tr,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _textInput(
                    controller: _originAddressCtrl,
                    label: 'Pickup Address / Area (Optional)'.tr,
                    hint: 'e.g. MIDC Industrial Area Phase 2'.tr,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: CityAutocompleteField(
                          controller: _destCityCtrl,
                          label: 'Destination City (Delivery) *'.tr,
                          hint: 'e.g. Delhi, Ahmedabad'.tr,
                          prefixIcon: const Icon(
                            Icons.location_on,
                            size: 12,
                            color: Color(0xFFEF4444),
                          ),
                          validator: (v) {
                            if (v?.trim().isEmpty == true) {
                              return 'Destination city is required'.tr;
                            }
                            if (v!.trim().toLowerCase() ==
                                _originCityCtrl.text.trim().toLowerCase()) {
                              return 'Destination must differ from origin'.tr;
                            }
                            return null;
                          },
                          onLocationSelected: (loc) {
                            setState(() {
                              _destStateCtrl.text = loc.state;
                              _destLat = loc.latitude;
                              _destLng = loc.longitude;
                            });
                          },
                          onChanged: (_) => setState(() {
                            _destLat = null;
                            _destLng = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _textInput(
                          controller: _destStateCtrl,
                          label: 'Dest. State'.tr,
                          hint: 'State'.tr,
                        ),
                      ),
                    ],
                  ),
                  if (_originCityCtrl.text.trim().isNotEmpty &&
                      _destCityCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.route_outlined,
                            size: 18,
                            color: AppColors.primaryBlue,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              distKm != null
                                  ? 'Route Distance: @formatDistanceKm'.trParams({'formatDistanceKm': '${LocationService.formatDistanceKm(distKm, includeMethodLabel: true)}'})
                                  : 'Route distance unavailable for selected cities'.tr,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E40AF),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _textInput(
                    controller: _destAddressCtrl,
                    label: 'Delivery Address / Area (Optional)'.tr,
                    hint: 'e.g. Transport Nagar, Warehouse #4'.tr,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _datePickerTile(
                          label: 'Pickup Date'.tr,
                          selectedDate: _pickupDate,
                          onTap: () => _pickDate(true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _datePickerTile(
                          label: 'Delivery By'.tr,
                          selectedDate: _deliveryDate,
                          onTap: () => _pickDate(false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // ─── Section 2: Commodity & Cargo ───
              _sectionCard(
                title: '2. Cargo Specifications'.tr,
                icon: Icons.inventory_2_outlined,
                children: [
                  _dropdownInput<CargoType>(
                    label: 'Cargo Category *'.tr,
                    value: _cargoType,
                    items: _cargoTypes().map((c) {
                      return DropdownMenuItem(
                        value: c,
                        child: Text(cargoLabel(c)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _cargoType = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _textInput(
                          controller: _weightCtrl,
                          label: 'Weight *'.tr,
                          hint: 'e.g. 15.5',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) {
                            final w = double.tryParse(v?.trim() ?? '');
                            if (v == null || v.trim().isEmpty) return 'Required';
                            if (w == null || w <= 0) return 'Enter a weight above 0'.tr;
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: _dropdownInput<CapacityUnit>(
                          label: 'Unit'.tr,
                          value: _weightUnit,
                          items: CapacityUnit.values.map((u) {
                            return DropdownMenuItem(
                              value: u,
                              child: Text(u.name),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _weightUnit = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _textInput(
                          controller: _packageCountCtrl,
                          label: 'Package Count'.tr,
                          hint: 'e.g. 120 boxes'.tr,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _textInput(
                          controller: _volumeCtrl,
                          label: 'Volume (CFT)'.tr,
                          hint: 'e.g. 800',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _textInput(
                    controller: _descriptionCtrl,
                    label: 'Material Description'.tr,
                    hint: 'e.g. Industrial pipes, palletized carton goods'.tr,
                    maxLines: 2,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // ─── Section 3: Vehicle Requirements ───
              _sectionCard(
                title: '3. Truck Requirements'.tr,
                icon: Icons.local_shipping_outlined,
                children: [
                  _truckTypeTile(),
                ],
              ),

              const SizedBox(height: 16),

              // ─── Section 4: Commercials ───
              _sectionCard(
                title: '4. Expected Freight & Terms'.tr,
                icon: Icons.payments_outlined,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _textInput(
                          controller: _priceCtrl,
                          label: 'Asking Freight (₹)'.tr,
                          hint: 'e.g. 45000',
                          keyboardType: TextInputType.number,
                          prefixIcon: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              '₹',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: _dropdownInput<String>(
                          label: 'Rate Type'.tr,
                          value: _priceType,
                          items: [
                            DropdownMenuItem(
                              value: 'FIXED',
                              child: Text('Fixed Rate'.tr),
                            ),
                            DropdownMenuItem(
                              value: 'PER_TON',
                              child: Text('Per Ton'.tr),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _priceType = val);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _dropdownInput<PaymentTermType>(
                    label: 'Payment Terms'.tr,
                    value: _paymentTerms,
                    items: PaymentTermType.values.map((t) {
                      return DropdownMenuItem(
                        value: t,
                        child: Text(paymentTermLabel(t)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _paymentTerms = val);
                    },
                  ),
                  if (_paymentTerms == PaymentTermType.ADVANCE_PERCENT) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Advance Percentage'.tr,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [20, 30, 50, 70, 80].map((pct) {
                        final isSel = _advancePct == pct;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('$pct%'),
                            selected: isSel,
                            onSelected: (_) =>
                                setState(() => _advancePct = pct),
                            selectedColor: AppColors.primaryBlueLight,
                            labelStyle: TextStyle(
                              color: isSel
                                  ? AppColors.primaryBlue
                                  : const Color(0xFF475569),
                              fontWeight: isSel
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 12,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SwitchListTile(
                    key: const ValueKey('instant-book-switch'),
                    contentPadding: EdgeInsets.zero,
                    value: _instantBook,
                    onChanged: (v) => setState(() => _instantBook = v),
                    title: Text('Allow instant booking'.tr,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      'A transporter who accepts your asking freight books the load at once, without waiting for you.'.tr,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    key: const ValueKey('fixed-price-switch'),
                    contentPadding: EdgeInsets.zero,
                    value: _fixedPrice,
                    onChanged: (v) => setState(() => _fixedPrice = v),
                    title: Text('Fixed price, no bids'.tr,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      'Transporters can only book at your price. They cannot ask for more or less.'.tr,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // ─── Submit CTA ───
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitPost,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Text(
                          _isEdit ? 'Save Changes'.tr : 'Publish Load on Marketplace'.tr,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitPost() async {
    if (!_formKey.currentState!.validate()) return;

    if (_deliveryDate != null &&
        _pickupDate != null &&
        _deliveryDate!.isBefore(DateUtils.dateOnly(_pickupDate!))) {
      Get.snackbar(
        'Check Dates'.tr,
        'Delivery date cannot be before the pickup date.'.tr,
        backgroundColor: Colors.amber.shade700,
        colorText: Colors.white,
      );
      return;
    }

    if (_pickupDate == null) {
      Get.snackbar(
        'Pickup Date Required'.tr,
        'Please select a scheduled pickup date.'.tr,
        backgroundColor: Colors.amber.shade700,
        colorText: Colors.white,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    // The date picker returns midnight; for a pickup today use the current time so the
    // backend never receives a pickup that is already in the past.
    final now = DateTime.now();
    final pickupAt = DateUtils.isSameDay(_pickupDate, now) ? now : _pickupDate!;
    final pickupStr = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(pickupAt);
    final deliveryStr = _deliveryDate != null
        ? DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(_deliveryDate!)
        : null;

    final resolvedOriginCoords = (_originLat != null && _originLng != null)
        ? (_originLat!, _originLng!)
        : LocationService.resolveCityCoordinates(_originCityCtrl.text);
    final resolvedDestCoords = (_destLat != null && _destLng != null)
        ? (_destLat!, _destLng!)
        : LocationService.resolveCityCoordinates(_destCityCtrl.text);

    final model = LoadPostModel(
      originCity: _originCityCtrl.text.trim(),
      originState: _originStateCtrl.text.trim().isEmpty
          ? null
          : _originStateCtrl.text.trim(),
      originLat: resolvedOriginCoords?.$1,
      originLng: resolvedOriginCoords?.$2,
      originAddress: _originAddressCtrl.text.trim().isEmpty
          ? null
          : _originAddressCtrl.text.trim(),
      destinationCity: _destCityCtrl.text.trim(),
      destinationState: _destStateCtrl.text.trim().isEmpty
          ? null
          : _destStateCtrl.text.trim(),
      destinationLat: resolvedDestCoords?.$1,
      destinationLng: resolvedDestCoords?.$2,
      destinationAddress: _destAddressCtrl.text.trim().isEmpty
          ? null
          : _destAddressCtrl.text.trim(),
      pickupFrom: pickupStr,
      deliveryTo: deliveryStr,
      cargoType: _cargoType,
      cargoDescription: _descriptionCtrl.text.trim().isEmpty
          ? null
          : _descriptionCtrl.text.trim(),
      weight: double.tryParse(_weightCtrl.text.trim()),
      weightUnit: _weightUnit,
      volume: double.tryParse(_volumeCtrl.text.trim()),
      packageCount: int.tryParse(_packageCountCtrl.text.trim()),
      requiredTruckType: VehicleCatalog.label(_bodyCode, _lengthCode),
      requiredBodyType: _bodyCode,
      requiredLengthCode: _lengthCode,
      instantBook: _instantBook,
      priceNegotiable: !_fixedPrice,
      requiredTruckLength: double.tryParse(_lengthCtrl.text.trim()),
      askingPrice: double.tryParse(_priceCtrl.text.trim()),
      priceType: _priceType,
      paymentTerms: _paymentTerms,
      advancePercentage: _advancePct,
      routeDistanceKm: _estimatedDistanceKm,
    );

    final success = _isEdit
        ? await _service.updateLoadPost(widget.existing!.listingId!, model)
        : await _service.createLoadPost(model);
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (success) {
      // Tell the hub a load was created so it refreshes its feed.
      closeScreen(true);
      Get.snackbar(
        _isEdit ? 'Load Updated'.tr : 'Load Published!'.tr,
        _isEdit
            ? 'Your load post has been updated.'.tr
            : 'Your freight load has been published. Fleet operators and truckers can now discover and bid on it.'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFECFDF5),
        colorText: const Color(0xFF065F46),
        duration: const Duration(seconds: 4),
      );
    } else {
      Get.snackbar(
        'Submission Failed'.tr,
        _service.lastError ?? 'Could not publish load. Please check details and try again.'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFFEF2F2),
        colorText: const Color(0xFFDC2626),
      );
    }
  }

  void _pickDate(bool isPickup) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) {
      setState(() {
        if (isPickup) {
          _pickupDate = picked;
        } else {
          _deliveryDate = picked;
        }
      });
    }
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.primaryBlue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _textInput({
    required TextEditingController controller,
    required String label,
    String? hint,
    Widget? prefixIcon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
            prefixIcon: prefixIcon,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
        ),
      ],
    );
  }

  /// Cargo types in the MKT_CARGO_TYPE list order, or every type the app knows when the list is not loaded.
  List<CargoType> _cargoTypes() {
    final fromDb = OptionController.to
        .list(OptionLists.mktCargoType)
        .map((o) => CargoType.values.where((c) => c.name == o.code))
        .expand((e) => e)
        .toList();
    final list = fromDb.isEmpty ? CargoType.values.where((c) => c != CargoType.ALL).toList() : fromDb;
    if (!list.contains(_cargoType)) list.add(_cargoType);
    return list;
  }

  Widget _truckTypeTile() {
    final label = VehicleCatalog.label(_bodyCode, _lengthCode);
    return InkWell(
      key: const ValueKey('truck-type-tile'),
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked = await VehicleTypePicker.pickOne(context, body: _bodyCode, length: _lengthCode);
        if (picked != null) {
          setState(() {
            _bodyCode = picked.body;
            _lengthCode = picked.length;
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryBlueLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: TruckBodyIcon(
                shape: VehicleCatalog.shapeOf(_bodyCode) ?? 'open',
                width: 50,
                color: AppColors.primaryBlue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Truck type'.tr, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(
                    label ?? 'Any truck'.tr,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                ],
              ),
            ),
            Text('Change'.tr, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primaryBlue)),
          ],
        ),
      ),
    );
  }

  Widget _dropdownInput<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    
  }) {
    final list = appItemsFromMenuItems(items);
    return AppDropdown<T>(
      label: label,
      value: list.any((i) => i.value == value) ? value : null,
      hint: 'Select @toLowerCase'.trParams({'toLowerCase': '${label.toLowerCase()}'}),
      items: list,
      onChanged: onChanged,
      
    );
  }

  Widget _datePickerTile({
    required String label,
    required DateTime? selectedDate,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today,
                  size: 14,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 8),
                Text(
                  selectedDate != null
                      ? DateFormat('dd MMM yyyy').format(selectedDate)
                      : 'Select date',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selectedDate != null
                        ? const Color(0xFF0F172A)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
