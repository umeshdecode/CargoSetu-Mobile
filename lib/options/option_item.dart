/// One entry of a server-managed dropdown/option list (tblm_option_list).
/// Lists are edited in the database, so the app never hard-codes their values.
class OptionItem {
  final String code;
  final String label;
  final String? description;
  final String? icon;
  final bool isDefault;
  final Map<String, dynamic> meta;

  const OptionItem({
    required this.code,
    required this.label,
    this.description,
    this.icon,
    this.isDefault = false,
    this.meta = const {},
  });

  factory OptionItem.fromJson(Map<String, dynamic> json) {
    final meta = json['meta'];
    return OptionItem(
      code: json['code']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      description: json['description'] as String?,
      icon: json['icon'] as String?,
      isDefault: json['isDefault'] == true,
      meta: meta is Map ? Map<String, dynamic>.from(meta) : const {},
    );
  }

  bool metaBool(String key, {bool fallback = false}) {
    final v = meta[key];
    return v is bool ? v : fallback;
  }

  String? metaString(String key) => meta[key]?.toString();
}

/// Names of the option lists. Values come from the server.
class OptionLists {
  static const businessType = 'BUSINESS_TYPE';
  static const gstRegType = 'GST_REG_TYPE';
  static const gtaTaxMode = 'GTA_TAX_MODE';
  static const brandColor = 'BRAND_COLOR';
  static const documentType = 'DOCUMENT_TYPE';
  static const indianState = 'INDIAN_STATE';
  static const customerType = 'CUSTOMER_TYPE';
  static const customerTag = 'CUSTOMER_TAG';
  static const partyRole = 'PARTY_ROLE';
  static const lrPaymentTerm = 'LR_PAYMENT_TERM';
  static const shiftingType = 'SHIFTING_TYPE';
  static const countryDialCode = 'COUNTRY_DIAL_CODE';
  static const quoteType = 'QUOTE_TYPE';
  static const chargeHead = 'CHARGE_HEAD';
  static const rateBasis = 'RATE_BASIS';
  static const quotationStatus = 'QUOTATION_STATUS';
  static const quoteRejectReason = 'QUOTE_REJECT_REASON';
  static const gstRate = 'GST_RATE';
  static const gstMode = 'GST_MODE';
  static const quotationRule = 'QUOTATION_RULE';
  static const itemVolume = 'ITEM_VOLUME';
  static const truckSize = 'TRUCK_SIZE';
  // Phase D: LR, challan and POD
  static const lrStatus = 'LR_STATUS';
  static const packingType = 'PACKING_TYPE';
  static const gstPayer = 'GST_PAYER';
  static const riskType = 'RISK_TYPE';
  static const lrCopy = 'LR_COPY';
  static const podCondition = 'POD_CONDITION';
  static const lrCancelReason = 'LR_CANCEL_REASON';
  static const lrBillingParty = 'LR_BILLING_PARTY';
  static const lrCharge = 'LR_CHARGE';
  static const challanStatus = 'CHALLAN_STATUS';
  static const vehicleSource = 'VEHICLE_SOURCE';
  static const packingCondition = 'PACKING_CONDITION';
  /// Looks of the built-in document designs (Classic, Modern, Letterhead...).
  static const templateStyle = 'TEMPLATE_STYLE';
  /// Documents on the Document designs page; code = template type, meta.for = business types.
  static const templateDoc = 'TEMPLATE_DOC';
  // Marketplace M1: truck body types (meta.shape), length buckets (meta.minFt/maxFt/bodies),
  // cargo types and payment terms (meta.advancePercent).
  static const vehicleBodyType = 'VEHICLE_BODY_TYPE';
  static const vehicleLength = 'VEHICLE_LENGTH';
  static const mktCargoType = 'MKT_CARGO_TYPE';
  static const mktPaymentTerm = 'MKT_PAYMENT_TERM';
  // Phase E1: invoices, payments and receipts
  static const invoiceKind = 'INVOICE_KIND';
  static const invoiceStatus = 'INVOICE_STATUS';
  static const invoiceSource = 'INVOICE_SOURCE';
  static const invoiceCopy = 'INVOICE_COPY';
  static const invoiceCancelReason = 'INVOICE_CANCEL_REASON';
  static const paymentMode = 'PAYMENT_MODE';
  static const paymentStatus = 'PAYMENT_STATUS';
  static const receiptStatus = 'RECEIPT_STATUS';
  // Phase G: languages
  static const appLanguage = 'APP_LANGUAGE';
  static const documentLanguage = 'DOCUMENT_LANGUAGE';
  // Phase G3: template details
  static const chargeTreatment = 'CHARGE_TREATMENT';
  static const companyBadge = 'COMPANY_BADGE';
  static const watermarkMode = 'WATERMARK_MODE';
  // Phase G4: delivery receipts and payment vouchers
  static const damageType = 'DAMAGE_TYPE';
  static const voucherType = 'VOUCHER_TYPE';
  static const hireDeduction = 'HIRE_DEDUCTION';
  // Phase G4c: move documents
  static const movedVehicleType = 'MOVED_VEHICLE_TYPE';
  static const vehicleReportStage = 'VEHICLE_REPORT_STAGE';
  static const fuelLevel = 'FUEL_LEVEL';
  static const vehicleChecklistItem = 'VEHICLE_CHECKLIST_ITEM';
  static const vehicleCheckResult = 'VEHICLE_CHECK_RESULT';
  static const vehicleDamageType = 'VEHICLE_DAMAGE_TYPE';

  // Phase G6: run sheet, fleet documents, claims, insurance, agreements
  static const runSheetResult = 'RUN_SHEET_RESULT';
  static const fleetDocType = 'FLEET_DOC_TYPE';
  static const fleetDocState = 'FLEET_DOC_STATE';
  static const claimStatus = 'CLAIM_STATUS';
  static const transitCoverType = 'TRANSIT_COVER_TYPE';
  static const agreementStatus = 'AGREEMENT_STATUS';
  static const claimPackPart = 'CLAIM_PACK_PART';

  // Staff and roles (HR phase S1)
  static const designation = 'DESIGNATION';
  static const employmentType = 'EMPLOYMENT_TYPE';
  static const payType = 'PAY_TYPE';
  static const employmentStatus = 'EMPLOYMENT_STATUS';
  static const exitReason = 'EXIT_REASON';
  static const gender = 'GENDER';
  static const bloodGroup = 'BLOOD_GROUP';
  static const staffDocumentType = 'STAFF_DOCUMENT_TYPE';
  static const permissionScope = 'PERMISSION_SCOPE';

  // Attendance and holidays (HR phase S2)
  static const attendanceStatus = 'ATTENDANCE_STATUS';
  static const holidayType = 'HOLIDAY_TYPE';
  static const weekDay = 'WEEK_DAY';

  // Leave and comp off (HR phase S3)
  static const leaveAccrual = 'LEAVE_ACCRUAL';

  /// Every list the leave settings screen uses.
  static const leave = [leaveAccrual, gender, employmentType];

  /// Every list the attendance screens use.
  static const attendance = [attendanceStatus, holidayType, weekDay];

  /// Every list the staff and role screens use.
  static const staff = [
    designation, employmentType, payType, employmentStatus, exitReason, gender, bloodGroup, staffDocumentType,
    permissionScope, countryDialCode,
  ];

  /// Every list the customer forms use.
  static const customerForm = [
    customerType, customerTag, partyRole, lrPaymentTerm, shiftingType, indianState, countryDialCode, appLanguage,
  ];

  /// Every list the quotation screens use.
  static const quotation = [
    quoteType, chargeHead, rateBasis, quotationStatus, quoteRejectReason, gstRate, gstMode, truckSize,
    lrPaymentTerm, indianState, chargeTreatment,
  ];

  /// Every list the LR, challan and POD screens use.
  static const lr = [
    lrStatus, packingType, gstPayer, riskType, lrCopy, podCondition, lrCancelReason, lrBillingParty,
    lrCharge, challanStatus, vehicleSource, lrPaymentTerm, rateBasis, indianState, damageType, hireDeduction, paymentMode,
  ];

  /// Every list the goods declaration and vehicle condition screens use.
  static const moveDocs = [
    riskType, packingCondition, movedVehicleType, vehicleReportStage, fuelLevel, vehicleChecklistItem,
    vehicleCheckResult, vehicleDamageType,
  ];

  /// Every list the Phase G6 document screens use.
  static const g6 = [
    runSheetResult, fleetDocType, fleetDocState, claimStatus, transitCoverType, agreementStatus, claimPackPart,
    damageType, paymentMode,
  ];

  /// Every list the payment voucher screens use.
  static const voucher = [voucherType, paymentMode, documentType];

  /// Every list the invoice, payment and receipt screens use.
  static const invoice = [
    invoiceKind, invoiceStatus, invoiceSource, invoiceCopy, invoiceCancelReason, paymentMode, paymentStatus,
    receiptStatus, chargeHead, rateBasis, gstRate, indianState, gstPayer, documentType,
  ];
}
