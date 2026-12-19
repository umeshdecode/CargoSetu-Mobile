/// All API endpoint URLs for the CargoSetu backend.
class Urls {
  /// Base API URL configurable via --dart-define=API_BASE_URL=<url>
  /// Defaults to deployed production backend: https://code-setu-app.onrender.com
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.14:31201',
  );

  // ─── AUTH ───────────────────────────────────────────────
  static const String login = "$baseUrl/auth/login";
  static const String register = "$baseUrl/auth/user/register";
  static const String sendOtp = "$baseUrl/auth/otp/send";
  static const String verifyOtp = "$baseUrl/auth/otp/verify";
  static const String checkUser = "$baseUrl/auth/check-user";
  static const String mobileAvailable = "$baseUrl/auth/mobile/available";
  static const String myMobileSendOtp = "$baseUrl/api/v2/cargosetu/staff/myprofile/mobile/send-otp";
  static const String myMobileVerify = "$baseUrl/api/v2/cargosetu/staff/myprofile/mobile/verify";
  static const String googleAuth = "$baseUrl/auth/google";
  static const String googleLogin = "$baseUrl/auth/google/login";
  static const String googleSignup = "$baseUrl/auth/google/signup";
  static const String logout = "$baseUrl/auth/logout";

  // ─── TOKEN ──────────────────────────────────────────────
  static const String refreshToken = "$baseUrl/api/v2/cargosetu/refreshtoken";

  // ─── PUSH NOTIFICATIONS (FCM) ───────────────────────────
  static const String pushTokens = "$baseUrl/api/v2/cargosetu/push-tokens";
  static const String pushTokenCurrent = "$pushTokens/current";

  // ─── COMPANY ────────────────────────────────────────────
  static const String company = "$baseUrl/api/v2/cargosetu/company";
  static const String currentCompany = "$company/currentCompany";
  static const String options = "$baseUrl/api/v2/cargosetu/options";

  // ─── STAFF / PROFILE ───────────────────────────────────
  static const String staff = "$baseUrl/api/v2/cargosetu/staff";
  /// GET / PUT {"language":"HI"}: the language the user runs the app in.
  static const String profileLanguage = "$baseUrl/api/v2/cargosetu/profile/language";
  static const String myProfile = "$staff/myprofile";
  static const String myProfileImage = "$staff/myprofile/image";
  static String staffById(int staffId) => "$staff/$staffId";
  static String staffProfileImage(int staffId) => "$staff/$staffId/image";
  /// Photo bytes streamed by the API (`?v=` changes when the photo changes).
  static String staffProfileImageContent(int staffId, String version) =>
      "$staff/$staffId/image/content?v=$version";
  static String myProfileImageContent(String version) =>
      "$myProfileImage/content?v=$version";
  /// Company asset bytes (LOGO, SEAL, SIGNATURE, STAMP) streamed by the API.
  static String companyAssetContent(String assetType, String version) =>
      "$company/assets/$assetType/content?v=$version";

  // ─── BRANCHES ───────────────────────────────────────────
  static const String branches = "$baseUrl/api/v2/cargosetu/branches";

  // ─── ROLES & PERMISSIONS ────────────────────────────────
  static const String roles = "$baseUrl/api/v2/cargosetu/role";
  static const String permissions = "$baseUrl/api/v2/cargosetu/permission";
  /// Permissions grouped for the role editor, with Hindi labels and the widest scope you may give.
  static const String permissionCatalog = "$roles/permission-catalog";
  static const String roleTemplates = "$roles/templates";
  static String applyRoleTemplate(String code) => "$roles/templates/$code/apply";
  static String roleById(int roleId) => "$roles/$roleId";

  // ─── STAFF HR (phase S1) ────────────────────────────────
  /// Who am I: owner / admin flags and the scope of each permission I hold.
  static const String myAccess = "$staff/me/access";
  static String staffExit(int staffId) => "$staff/$staffId/exit";
  static String staffRejoin(int staffId) => "$staff/$staffId/rejoin";
  static String staffMakeOwner(int staffId) => "$staff/$staffId/make-owner";
  static String staffDocuments(int staffId) => "$staff/$staffId/documents";
  static const String myDocuments = "$staff/myprofile/documents";
  static String staffDocumentContent(int documentId) => "$staff/documents/$documentId/content";
  static String staffDocument(int documentId) => "$staff/documents/$documentId";

  // Attendance and holidays (HR phase S2)
  static const String attendance = "$baseUrl/api/v2/cargosetu/attendance";
  static const String attendancePunch = "$attendance/punch";
  static const String attendanceToday = "$attendance/me/today";
  static const String attendanceMonth = "$attendance/month";
  static const String attendanceDay = "$attendance/day";
  static const String attendanceBoard = "$attendance/today-board";
  static const String attendanceMark = "$attendance/mark";
  static const String attendanceRequests = "$attendance/requests";
  static String attendanceRequestAction(int id, String action) => "$attendance/requests/$id/$action";
  static String attendanceSelfie(int punchId) => "$attendance/punches/$punchId/selfie";
  static const String attendanceSettings = "$attendance/settings";
  static const String attendanceShifts = "$attendance/shifts";
  static String attendanceShift(int id) => "$attendance/shifts/$id";
  static const String attendanceSites = "$attendance/sites";
  static String attendanceSite(int id) => "$attendance/sites/$id";
  static const String holidays = "$baseUrl/api/v2/cargosetu/holidays";
  static String holiday(int id) => "$holidays/$id";
  static const String holidaysCopy = "$holidays/copy";
  static const String leave = "$baseUrl/api/v2/cargosetu/leave";
  static const String leaveMe = "$leave/me";
  static const String leaveBalances = "$leave/balances";
  static String leaveHistory(int typeId) => "$leave/balances/$typeId/history";
  static const String leaveAdjust = "$leave/balances/adjust";
  static const String leavePreview = "$leave/preview";
  static const String leaveRequests = "$leave/requests";
  static String leaveRequest(int id) => "$leave/requests/$id";
  static String leaveRequestAction(int id, String action) => "$leave/requests/$id/$action";
  static String leaveDocument(int id) => "$leave/requests/$id/document";
  static const String leaveCalendar = "$leave/calendar";
  static const String leaveTypes = "$leave/types";
  static String leaveType(int id) => "$leave/types/$id";
  static const String compOff = "$leave/comp-off";
  static const String compOffMe = "$leave/comp-off/me";
  static String compOffAction(int id, String action) => "$leave/comp-off/$id/$action";

  // ─── BUSINESS CARD ──────────────────────────────────────
  static const String businessCardCompany = "$baseUrl/api/v2/cargosetu/business-card/company";
  static const String businessCardMe = "$baseUrl/api/v2/cargosetu/business-card/me";
  static const String departments = "$baseUrl/api/v2/cargosetu/department";

  // ─── QUOTATIONS (saved, numbered) ──────────────────────
  static const String quotations = "$baseUrl/api/v2/cargosetu/quotation";
  static const String quotationPrefill = "$quotations/prefill";
  static const String quotationSurvey = "$quotations/survey";
  static const String quotationCalculate = "$quotations/calculate";
  static const String quotationChargeHeads = "$quotations/charge-heads";
  static String quotation(String uuid) => "$quotations/$uuid";
  static String quotationAction(String uuid, String action) => "$quotations/$uuid/$action";

  // LR / consignment notes, truck hire challans and POD (Phase D)
  static const String lrs = "$baseUrl/api/v2/cargosetu/lr";
  static const String lrPrefill = "$lrs/prefill";
  static String lr(String uuid) => "$lrs/$uuid";
  static String lrAction(String uuid, String action) => "$lrs/$uuid/$action";
  static const String challans = "$baseUrl/api/v2/cargosetu/challan";
  static String challan(String uuid) => "$challans/$uuid";
  static String challanAction(String uuid, String action) => "$challans/$uuid/$action";

  // GST invoices, payments and money receipts (Phase E1)
  static const String invoices = "$baseUrl/api/v2/cargosetu/invoice";
  static const String invoicePrefill = "$invoices/prefill";
  static const String invoiceCalculate = "$invoices/calculate";
  static const String invoiceSummary = "$invoices/summary";
  static String invoice(String uuid) => "$invoices/$uuid";
  static String invoiceAction(String uuid, String action) => "$invoices/$uuid/$action";
  static const String payments = "$baseUrl/api/v2/cargosetu/payment";
  static String payment(String uuid) => "$payments/$uuid";
  static String paymentAction(String uuid, String action) => "$payments/$uuid/$action";

  // G4: delivery receipts, payment vouchers, linked documents
  static String lrDeliveryReceipts(String lrUuid) => "$lrs/$lrUuid/delivery-receipt";
  static const String deliveryReceipts = "$baseUrl/api/v2/cargosetu/delivery-receipt";
  static String deliveryReceipt(String uuid) => "$deliveryReceipts/$uuid";
  static const String vouchers = "$baseUrl/api/v2/cargosetu/voucher";
  static String voucher(String uuid) => "$vouchers/$uuid";
  static String voucherAction(String uuid, String action) => "$vouchers/$uuid/$action";
  static const String documentLinks = "$baseUrl/api/v2/cargosetu/document-links";
  // G4c: goods declaration, vehicle condition report, survey links
  static String shiftingDoc(int shiftId, String doc) => "$baseUrl/api/v2/cargosetu/shifting/$shiftId/$doc";
  static const String goodsDeclarations = "$baseUrl/api/v2/cargosetu/goods-declaration";
  static const String vehicleReports = "$baseUrl/api/v2/cargosetu/vehicle-condition";
  static String surveyLinkRevoke(String token) => "$baseUrl/api/v2/cargosetu/survey-link/$token/revoke";
  // G6: run sheets, fleet documents, damage claims, transit insurance, service agreements
  static const String runSheets = "$baseUrl/api/v2/cargosetu/run-sheet";
  static const String fleetDocuments = "$baseUrl/api/v2/cargosetu/fleet-document";
  static const String damageClaims = "$baseUrl/api/v2/cargosetu/damage-claim";
  static const String transitInsurance = "$baseUrl/api/v2/cargosetu/transit-insurance";
  static const String serviceAgreements = "$baseUrl/api/v2/cargosetu/service-agreement";

  // ─── TEMPLATES ──────────────────────────────────────────
  static const String templates = "$baseUrl/api/v2/cargosetu/templates";
  static const String templatesByType = "$templates/by-type";
  static String templateDefault(int id) => "$templates/$id/default";
  static const String templateDefaults = "$templates/defaults";
  static String templatePreviewHtml(int id) => "$templates/$id/preview-html";
  static String quotationPdf(int shiftingId, {int? templateId}) =>
      "$templates/quotation/$shiftingId/pdf${templateId != null ? '?templateId=$templateId' : ''}";
  static String sendQuotation(int shiftingId, {int? templateId}) =>
      "$templates/quotation/$shiftingId/send${templateId != null ? '?templateId=$templateId' : ''}";
  static String packingListPdf(int shiftingId, {int? templateId}) =>
      "$templates/packing-list/$shiftingId/pdf${templateId != null ? '?templateId=$templateId' : ''}";
  static String sendPackingList(int shiftingId, {int? templateId}) =>
      "$templates/packing-list/$shiftingId/send${templateId != null ? '?templateId=$templateId' : ''}";
  /// One printable sticker per box (LR no., box no., room, fragile).
  static String packingListLabelsPdf(int shiftingId) => "$templates/packing-list/$shiftingId/labels/pdf";

  static String documentPdf(String docType, int shiftingId, {int? templateId}) {
    final typePath = docType.toLowerCase().replaceAll('_', '-');
    return "$templates/$typePath/$shiftingId/pdf${templateId != null ? '?templateId=$templateId' : ''}";
  }

  static String sendDocument(
    String docType,
    int shiftingId, {
    int? templateId,
  }) {
    final typePath = docType.toLowerCase().replaceAll('_', '-');
    return "$templates/$typePath/$shiftingId/send${templateId != null ? '?templateId=$templateId' : ''}";
  }

  // ─── SHIFTINGS ──────────────────────────────────────────
  static const String shifts = "$baseUrl/api/v2/cargosetu/shifts";
  static const String shiftsSearch = "$shifts/search";

  // ─── SHIFT INVENTORY / PACKING LIST ─────────────────────
  static const String shiftInventory =
      "$baseUrl/api/v2/cargosetu/shift-inventory";
  static String shiftInventoryByShiftId(int shiftId) =>
      "$shiftInventory/shift/$shiftId";
  static String shiftInventoryBulk(int shiftId) =>
      "$shiftInventory/bulk/$shiftId";
  static String shiftInventoryItem(int itemId) => "$shiftInventory/$itemId";

  // ─── VEHICLE & FLEET MANAGEMENT ─────────────────────────
  static const String vehicle = "$baseUrl/vehicle";
  static String vehicleById(int id) => "$vehicle/$id";
  static const String drivers = "$baseUrl/api/v2/cargosetu/drivers";
  static String driverById(int id) => "$drivers/$id";
  static String driverProvisionLogin(int id) => "$drivers/$id/provision-login";
  static const String assignments = "$baseUrl/api/v2/cargosetu/assignments";
  static String unassignDriver(int id) => "$assignments/unassign/$id";

  // ─── VEHICLE CATALOGUE ───────────────────────────────────
  static const String catalogueBrands =
      "$baseUrl/api/v2/cargosetu/vehicles/brands";
  static const String catalogueModels =
      "$baseUrl/api/v2/cargosetu/vehicles/models";
  static String catalogueModelById(int id) => "$catalogueModels/$id";
  static const String catalogueSearch = "$catalogueModels/search";

  // ─── TRIP ────────────────────────────────────────────────
  static const String trip = "$baseUrl/api/v2/cargosetu/trip";
  static String tripById(int id) => "$trip/$id";
  static const String tripStatusHistory =
      "$baseUrl/api/v2/cargosetu/trip-status-history";
  static const String tripDocument =
      "$baseUrl/api/v2/cargosetu/trip-document";
  static String tripDocumentsByTrip(int tripId) =>
      "$tripDocument/by-trip/$tripId";

  // ─── DRIVER SELF-SERVICE (driver's own minimal login) ───
  static const String driverMe = "$baseUrl/api/v2/cargosetu/driver/me";
  static const String driverMeProfile = "$driverMe/profile";
  static const String driverMeVehicle = "$driverMe/vehicle";
  static const String driverMeTrip = "$driverMe/trip";
  static String driverMeTripStatus(int tripId) => "$driverMeTrip/$tripId/status";
  static String driverMeTripPod(int tripId) => "$driverMeTrip/$tripId/pod";

  // ─── VEHICLE LOCATION (LIVE TRACKING) ───────────────────
  static const String vehicleLocation = "$baseUrl/api/v2/cargosetu/vehicle/location";
  static String vehicleLocationLatest(int vehicleId) =>
      "$baseUrl/api/v2/cargosetu/vehicle/$vehicleId/location";

  // ─── MARKETPLACE ─────────────────────────────────────────
  static const String marketplace = "$baseUrl/api/v2/cargosetu/marketplace";
  static const String marketplaceLoads = "$marketplace/loads";
  static const String marketplaceMyLoads = "$marketplaceLoads/my";
  static String marketplaceLoadById(int id) => "$marketplaceLoads/$id";
  static String marketplaceLoadPublish(int id) =>
      "$marketplaceLoads/$id/publish";
  static String marketplaceLoadClose(int id) => "$marketplaceLoads/$id/close";
  static String marketplaceLoadRenew(int id) => "$marketplaceLoads/$id/renew";

  static const String marketplaceTrucks = "$marketplace/trucks";
  static const String marketplaceMyTrucks = "$marketplaceTrucks/my";
  static String marketplaceTruckById(int id) => "$marketplaceTrucks/$id";
  static String marketplaceTruckPublish(int id) =>
      "$marketplaceTrucks/$id/publish";
  static String marketplaceTruckClose(int id) => "$marketplaceTrucks/$id/close";
  static String marketplaceTruckRenew(int id) => "$marketplaceTrucks/$id/renew";

  static const String marketplacePriceBreakup = "$marketplace/price-breakup";
  static const String marketplaceOffers = "$marketplace/offers";
  static const String marketplaceMyOffers = "$marketplaceOffers/my";
  static String marketplaceOffersForListing(int listingId) =>
      "$marketplace/listings/$listingId/offers";
  static String marketplaceOfferAccept(int id) =>
      "$marketplaceOffers/$id/accept";
  static String marketplaceOfferReject(int id) =>
      "$marketplaceOffers/$id/reject";
  static String marketplaceOfferCounter(int id) =>
      "$marketplaceOffers/$id/counter";
  static const String marketplaceIncomingOffers = "$marketplaceOffers/incoming";
  static String marketplaceOfferThread(int id) =>
      "$marketplaceOffers/$id/thread";

  static const String marketplaceBookings = "$marketplace/bookings";
  static String marketplaceBookListing(int listingId) =>
      "$marketplaceBookings/listing/$listingId";
  static String marketplaceBookingById(int id) => "$marketplaceBookings/$id";
  static String marketplaceBookingAccept(int id) =>
      "$marketplaceBookings/$id/accept";
  static String marketplaceBookingReject(int id) =>
      "$marketplaceBookings/$id/reject";
  static String marketplaceBookingCounter(int id) =>
      "$marketplaceBookings/$id/counter";
  static String marketplaceBookingCancel(int id) =>
      "$marketplaceBookings/$id/cancel";
  static String marketplaceBookingAssign(int id) =>
      "$marketplaceBookings/$id/assign";

  static const String marketplaceTrips = "$marketplace/trips";
  static String marketplaceTripById(int id) => "$marketplaceTrips/$id";
  static String marketplaceTripTimeline(int id) =>
      "$marketplaceTrips/$id/timeline";
  static String marketplaceTripEvents(int id) => "$marketplaceTrips/$id/events";
  static String marketplaceTripLocation(int id) =>
      "$marketplaceTrips/$id/location";
  static const String marketplaceActiveTrips = "$marketplaceTrips/active";
  static String marketplaceBookingTracking(int bookingId) => "$marketplaceTrips/booking/$bookingId/tracking";
  static const String driverMarketplaceTrips = "$driverMe/marketplace-trips";
  static String driverMarketplaceTripStep(int tripId) => "$driverMarketplaceTrips/$tripId/step";
  static String driverMarketplaceTripLocations(int tripId) => "$driverMarketplaceTrips/$tripId/locations";

  static const String marketplacePayments = "$marketplace/payments";
  static String marketplacePaymentHistory(int bookingId) =>
      "$marketplacePayments/history/$bookingId";
  static const String marketplacePaymentOrders = "$marketplacePayments/orders";
  static const String marketplaceWalletStatement =
      "$marketplacePayments/wallet/statement";

  static const String marketplaceConversations = "$marketplace/conversations";
  static String marketplaceMessages(int conversationId) =>
      "$marketplaceConversations/$conversationId/messages";
  static String marketplaceConversationRead(int conversationId) =>
      "$marketplaceConversations/$conversationId/read";

  static const String marketplaceDisputes = "$marketplace/disputes";
  static String marketplaceDisputeByBooking(int bookingId) =>
      "$marketplaceDisputes/booking/$bookingId";
  static String marketplaceDisputeById(int id) => "$marketplaceDisputes/$id";
  static String marketplaceDisputeEvidence(int id) =>
      "$marketplaceDisputes/$id/evidence";

  static const String marketplaceMatches = "$marketplace/matches";
  static String marketplaceMatchesForLoad(int loadId) =>
      "$marketplaceMatches/load/$loadId";
  static String marketplaceMatchesForTruck(int truckId) =>
      "$marketplaceMatches/truck/$truckId";
  static const String marketplaceRecommendations =
      "$marketplaceMatches/recommendations";
  static const String marketplaceAlerts = "$marketplaceMatches/alerts";
  static String marketplaceAlertById(int id) => "$marketplaceAlerts/$id";

  static const String marketplaceRatings = "$marketplace/ratings";
  static String marketplaceRatingsForBooking(int bookingId) =>
      "$marketplaceRatings/booking/$bookingId";
  static String marketplaceRatingsForCompany(int companyId) =>
      "$marketplaceRatings/company/$companyId";
}
