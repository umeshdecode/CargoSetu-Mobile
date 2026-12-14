import 'dart:async';

import 'package:cargo_setu/options/option_controller.dart';
import 'package:cargo_setu/options/option_item.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../models/quotation_model.dart';
import '../services/quotation_api.dart';

/// Builds or edits one quotation. Totals and GST come from the server's /calculate,
/// called a moment after each change, so the app never works tax out itself.
class QuotationBuilderController extends GetxController {
  QuotationBuilderController({
    this.uuid,
    this.shiftingId,
    this.customerId,
    this.quoteType,
    QuotationApi? api,
    this.calcDelay = const Duration(milliseconds: 600),
  }) : _api = api ?? QuotationApi();

  /// An existing quotation to edit; otherwise a new one is prefilled.
  final String? uuid;
  final int? shiftingId;
  final int? customerId;
  final String? quoteType;
  final Duration calcDelay;
  final QuotationApi _api;

  final Rxn<QuotationModel> quotation = Rxn<QuotationModel>();
  final RxList<ChargeHead> chargeHeads = <ChargeHead>[].obs;
  final RxBool isLoading = true.obs;
  final RxBool isCalculating = false.obs;
  final RxBool isSaving = false.obs;
  final RxnString loadError = RxnString();
  final RxnString calcError = RxnString();

  Timer? _calcTimer;
  int _calcSeq = 0;

  OptionController get options => OptionController.to;

  @override
  void onInit() {
    super.onInit();
    // After the first frame: the screen puts this controller while it is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed) load();
    });
  }

  @override
  void onClose() {
    _calcTimer?.cancel();
    super.onClose();
  }

  Future<void> load() async {
    isLoading.value = true;
    loadError.value = null;
    try {
      await options.load(OptionLists.quotation);
      final results = await Future.wait([
        uuid != null
            ? _api.get(uuid!)
            : _api.prefill(shiftingId: shiftingId, customerId: customerId, type: quoteType),
        _api.chargeHeads(),
      ]);
      final q = results[0] as QuotationModel;
      if (q.isSaved && !q.editable) {
        loadError.value = 'Only a draft can be edited. Revise the quotation to change it.'.tr;
      }
      chargeHeads.assignAll(results[1] as List<ChargeHead>);
      quotation.value = q;
    } catch (e) {
      loadError.value = QuotationApi.messageOf(e);
    } finally {
      isLoading.value = false;
    }
  }

  /// Charge heads that fit this quote type and are not on the quotation yet.
  List<ChargeHead> get addableHeads {
    final q = quotation.value;
    if (q == null) return const [];
    final used = q.lines.map((l) => l.chargeCode).whereType<String>().toSet();
    return chargeHeads.where((h) => h.isActive && h.appliesTo(q.quoteType) && !used.contains(h.code)).toList();
  }

  ChargeHead? headOf(String? code) => chargeHeads.firstWhereOrNull((h) => h.code == code);

  /// Applies [change] to the quotation, redraws, and schedules a recalculation.
  void edit(void Function(QuotationModel q) change, {bool recalc = true}) {
    final q = quotation.value;
    if (q == null) return;
    change(q);
    quotation.refresh();
    if (recalc) scheduleCalculate();
  }

  void addLine(ChargeHead head) => edit((q) => q.lines.add(head.toLine()));

  /// A line not tied to a charge head; basis and GST rate start at the lists' defaults.
  void addCustomLine(String description) => edit((q) => q.lines.add(QuotationLine(
        description: description,
        rateBasis: options.defaultCode(OptionLists.rateBasis),
        gstRate: double.tryParse(options.defaultCode(OptionLists.gstRate) ?? '') ?? 0,
      )));

  void removeLine(int index) => edit((q) {
        if (index >= 0 && index < q.lines.length) q.lines.removeAt(index);
      });

  /// Puts a removed line back (undo).
  void insertLine(int index, QuotationLine line) => edit((q) => q.lines.insert(index.clamp(0, q.lines.length), line));

  void updateLine(int index, void Function(QuotationLine l) change) => edit((q) {
        if (index >= 0 && index < q.lines.length) change(q.lines[index]);
      });

  void moveLine(int oldIndex, int newIndex) => edit((q) {
        if (newIndex > oldIndex) newIndex--;
        final l = q.lines.removeAt(oldIndex);
        q.lines.insert(newIndex, l);
      }, recalc: false);

  /// Whole-quote discount: a percent clears the amount and vice versa.
  void setDiscount({double? percent, double? amount}) => edit((q) {
        q.discountPercent = percent != null && percent > 0 ? percent : null;
        q.discountAmount = q.discountPercent == null && amount != null && amount > 0 ? amount : null;
      });

  /// Reloads survey totals from the shifting's packing list.
  Future<void> refreshSurvey() async {
    final q = quotation.value;
    if (q?.shiftingId == null) return;
    try {
      final s = await _api.survey(q!.shiftingId!);
      edit((q) {
        q.itemCount = s.itemCount;
        q.roomCount = s.roomCount;
        q.totalCft = s.totalCft;
        if (s.declaredValue != null && s.declaredValue! > 0) q.declaredValue = s.declaredValue;
        q.suggestedTruck = s.suggestedTruck;
        q.suggestedTruckLabel = s.suggestedTruckLabel;
        q.truckTrips = s.truckTrips;
      });
    } catch (e) {
      calcError.value = QuotationApi.messageOf(e);
    }
  }

  void scheduleCalculate() {
    _calcTimer?.cancel();
    _calcTimer = Timer(calcDelay, calculateNow);
  }

  Future<void> calculateNow() async {
    _calcTimer?.cancel();
    final q = quotation.value;
    if (q == null || q.lines.isEmpty) return;
    final seq = ++_calcSeq;
    isCalculating.value = true;
    try {
      final calc = await _api.calculate(q);
      if (seq != _calcSeq) return; // a newer edit is on its way
      q.applyTotals(calc);
      calcError.value = null;
      quotation.refresh();
    } catch (e) {
      if (seq == _calcSeq) calcError.value = QuotationApi.messageOf(e);
    } finally {
      if (seq == _calcSeq) isCalculating.value = false;
    }
  }

  /// Checks the parts the server would refuse, so the user sees them before saving.
  String? validate() {
    final q = quotation.value;
    if (q == null) return 'Nothing to save.'.tr;
    if (q.customerId == null) return 'Choose a customer.'.tr;
    if (q.lines.isEmpty) return 'Add at least one charge.'.tr;
    for (final l in q.lines) {
      if (l.description.trim().isEmpty) return 'Every charge needs a description.'.tr;
      if (l.rate < 0 || l.quantity < 0) return 'Rates and quantities can\'t be negative.'.tr;
    }
    if ((q.discountPercent ?? 0) > 100) return 'Discount can\'t be over 100%.'.tr;
    if (q.validTill != null && q.quoteDate != null && q.validTill!.isBefore(q.quoteDate!)) {
      return 'Valid till can\'t be before the quotation date.'.tr;
    }
    return null;
  }

  /// Saves the draft and returns the saved quotation, or null with an error shown via [calcError].
  Future<QuotationModel?> save() async {
    final problem = validate();
    if (problem != null) {
      calcError.value = problem;
      return null;
    }
    _calcTimer?.cancel();
    isSaving.value = true;
    try {
      final saved = await _api.save(quotation.value!);
      quotation.value = saved;
      calcError.value = null;
      return saved;
    } catch (e) {
      calcError.value = QuotationApi.messageOf(e);
      return null;
    } finally {
      isSaving.value = false;
    }
  }

  /// Option lists the builder shows.
  List<OptionItem> get truckSizes => options.list(OptionLists.truckSize);
  List<OptionItem> get gstRates => options.list(OptionLists.gstRate);
  List<OptionItem> get gstModes => options.list(OptionLists.gstMode);

  /// The quotation's GST mode, or the list's default.
  String? get gstModeCode => quotation.value?.gstMode ?? options.defaultCode(OptionLists.gstMode);

  /// True when one GST rate goes on every charge (GST_MODE meta common).
  bool get commonGst => options.find(OptionLists.gstMode, gstModeCode)?.metaBool('common') ?? false;

  /// Switches between a GST rate per charge and one rate for all. Going back to per charge
  /// puts each charge head's own rate back.
  void setGstMode(String? code) => edit((q) {
        q.gstMode = code;
        final common = options.find(OptionLists.gstMode, code)?.metaBool('common') ?? false;
        if (common) {
          q.commonGstRate ??= double.tryParse(options.defaultCode(OptionLists.gstRate) ?? '') ?? 0;
        } else {
          for (final l in q.lines) {
            final head = headOf(l.chargeCode);
            if (head != null) l.gstRate = head.gstRate;
          }
        }
      });

  void setCommonGstRate(double rate) => edit((q) => q.commonGstRate = rate);

  /// Includes or leaves one charge out of GST.
  void setGstApplicable(int index, bool applies) => updateLine(index, (l) => l.gstApplicable = applies);
  List<OptionItem> get rateBases => options.list(OptionLists.rateBasis);
  List<OptionItem> get states => options.list(OptionLists.indianState);
  List<OptionItem> get paymentTerms => options.list(OptionLists.lrPaymentTerm);
}
