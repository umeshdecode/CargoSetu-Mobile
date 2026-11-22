import 'package:cargo_setu/services/location_service.dart';
import 'package:cargo_setu/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../models/load_post_model.dart';
import '../models/marketplace_enums.dart';
import '../services/marketplace_service.dart';
import '../widgets/city_autocomplete_field.dart';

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
  String _truckType = 'Any Standard Truck';
  String _bodyType = 'Open Body';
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
    // Dropdowns assert if the value is not one of their items, so only take known values.
    const bodyTypes = ['Open Body', 'Container / Closed', 'Flatbed', 'Trailer', 'Refrigerated'];
    const truckTypes = ['Any Standard Truck', '32 Ft Multi-Axle', '24 Ft Open', '19 Ft Container', 'Tata 407 / Pickup'];
    if (bodyTypes.contains(l.requiredBodyType)) _bodyType = l.requiredBodyType!;
    if (truckTypes.contains(l.requiredTruckType)) _truckType = l.requiredTruckType!;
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
          _isEdit ? 'Edit Load Post' : 'Post Freight Load',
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
                title: '1. Route & Schedule',
                icon: Icons.navigation_outlined,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: CityAutocompleteField(
                          controller: _originCityCtrl,
                          label: 'Origin City (Pickup) *',
                          hint: 'e.g. Mumbai, Pune',
                          prefixIcon: const Icon(
                            Icons.circle,
                            size: 10,
                            color: Color(0xFF10B981),
                          ),
                          validator: (v) => v?.trim().isEmpty == true
                              ? 'Origin city is required'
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
                          label: 'Origin State',
                          hint: 'State',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _textInput(
                    controller: _originAddressCtrl,
                    label: 'Pickup Address / Area (Optional)',
                    hint: 'e.g. MIDC Industrial Area Phase 2',
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: CityAutocompleteField(
                          controller: _destCityCtrl,
                          label: 'Destination City (Delivery) *',
                          hint: 'e.g. Delhi, Ahmedabad',
                          prefixIcon: const Icon(
                            Icons.location_on,
                            size: 12,
                            color: Color(0xFFEF4444),
                          ),
                          validator: (v) {
                            if (v?.trim().isEmpty == true) {
                              return 'Destination city is required';
                            }
                            if (v!.trim().toLowerCase() ==
                                _originCityCtrl.text.trim().toLowerCase()) {
                              return 'Destination must differ from origin';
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
                          label: 'Dest. State',
                          hint: 'State',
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
                                  ? 'Route Distance: ${LocationService.formatDistanceKm(distKm, includeMethodLabel: true)}'
                                  : 'Route distance unavailable for selected cities',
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
                    label: 'Delivery Address / Area (Optional)',
                    hint: 'e.g. Transport Nagar, Warehouse #4',
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _datePickerTile(
                          label: 'Pickup Date',
                          selectedDate: _pickupDate,
                          onTap: () => _pickDate(true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _datePickerTile(
                          label: 'Delivery By',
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
                title: '2. Cargo Specifications',
                icon: Icons.inventory_2_outlined,
                children: [
                  _dropdownInput<CargoType>(
                    label: 'Cargo Category *',
                    value: _cargoType,
                    items: CargoType.values.map((c) {
                      return DropdownMenuItem(
                        value: c,
                        child: Text(c.displayName),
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
                          label: 'Weight *',
                          hint: 'e.g. 15.5',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          validator: (v) {
                            final w = double.tryParse(v?.trim() ?? '');
                            if (v == null || v.trim().isEmpty) return 'Required';
                            if (w == null || w <= 0) return 'Enter a weight above 0';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: _dropdownInput<CapacityUnit>(
                          label: 'Unit',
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
                          label: 'Package Count',
                          hint: 'e.g. 120 boxes',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _textInput(
                          controller: _volumeCtrl,
                          label: 'Volume (CFT)',
                          hint: 'e.g. 800',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _textInput(
                    controller: _descriptionCtrl,
                    label: 'Material Description',
                    hint: 'e.g. Industrial pipes, palletized carton goods',
                    maxLines: 2,
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // ─── Section 3: Vehicle Requirements ───
              _sectionCard(
                title: '3. Truck Requirements',
                icon: Icons.local_shipping_outlined,
                children: [
                  _dropdownInput<String>(
                    label: 'Body Type',
                    value: _bodyType,
                    items:
                        [
                              'Open Body',
                              'Container / Closed',
                              'Flatbed',
                              'Trailer',
                              'Refrigerated',
                            ]
                            .map(
                              (b) => DropdownMenuItem(value: b, child: Text(b)),
                            )
                            .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _bodyType = val);
                    },
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _dropdownInput<String>(
                          label: 'Truck Category',
                          value: _truckType,
                          items:
                              [
                                    'Any Standard Truck',
                                    '32 Ft Multi-Axle',
                                    '24 Ft Open',
                                    '19 Ft Container',
                                    'Tata 407 / Pickup',
                                  ]
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(t),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _truckType = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _textInput(
                          controller: _lengthCtrl,
                          label: 'Min Length (Ft)',
                          hint: 'e.g. 32',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // ─── Section 4: Commercials ───
              _sectionCard(
                title: '4. Expected Freight & Terms',
                icon: Icons.payments_outlined,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _textInput(
                          controller: _priceCtrl,
                          label: 'Asking Freight (₹)',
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
                          label: 'Rate Type',
                          value: _priceType,
                          items: const [
                            DropdownMenuItem(
                              value: 'FIXED',
                              child: Text('Fixed Rate'),
                            ),
                            DropdownMenuItem(
                              value: 'PER_TON',
                              child: Text('Per Ton'),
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
                    label: 'Payment Terms',
                    value: _paymentTerms,
                    items: PaymentTermType.values.map((t) {
                      return DropdownMenuItem(
                        value: t,
                        child: Text(t.displayName),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _paymentTerms = val);
                    },
                  ),
                  if (_paymentTerms == PaymentTermType.ADVANCE_PERCENT) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'Advance Percentage',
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
                          _isEdit ? 'Save Changes' : 'Publish Load on Marketplace',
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
        'Check Dates',
        'Delivery date cannot be before the pickup date.',
        backgroundColor: Colors.amber.shade700,
        colorText: Colors.white,
      );
      return;
    }

    if (_pickupDate == null) {
      Get.snackbar(
        'Pickup Date Required',
        'Please select a scheduled pickup date.',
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
      requiredTruckType: _truckType,
      requiredBodyType: _bodyType,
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
      Get.back(result: true);
      Get.snackbar(
        _isEdit ? 'Load Updated' : 'Load Published!',
        _isEdit
            ? 'Your load post has been updated.'
            : 'Your freight load has been published. Fleet operators and truckers can now discover and bid on it.',
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFECFDF5),
        colorText: const Color(0xFF065F46),
        duration: const Duration(seconds: 4),
      );
    } else {
      Get.snackbar(
        'Submission Failed',
        _service.lastError ?? 'Could not publish load. Please check details and try again.',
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

  Widget _dropdownInput<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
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
