import 'dart:async';

import 'package:cargo_setu/services/location_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/load_post_model.dart';
import '../models/truck_post_model.dart';
import '../models/marketplace_offer_model.dart';
import '../models/marketplace_booking_model.dart';
import '../models/marketplace_enums.dart';
import '../services/marketplace_service.dart';
import '../widgets/vehicle_type_picker.dart' show VehicleFilter;

/// Sort orders offered on the Find Loads tab (mapped to backend sortBy/sortDir).
enum LoadSort {
  newest('Newest first', 'createdAt', 'desc'),
  pickupSoonest('Pickup soonest', 'pickupFrom', 'asc'),
  priceHigh('Price: high to low', 'askingPrice', 'desc'),
  priceLow('Price: low to high', 'askingPrice', 'asc');

  final String label;
  final String sortBy;
  final String sortDir;
  const LoadSort(this.label, this.sortBy, this.sortDir);
}

/// Sort orders offered on the Find Trucks tab. [nearest] lets the backend rank by route distance.
enum TruckSort {
  nearest('Nearest to route', null, null),
  newest('Newest first', 'createdAt', 'desc'),
  capacity('Most capacity', 'availableCapacity', 'desc');

  final String label;
  final String? sortBy;
  final String? sortDir;
  const TruckSort(this.label, this.sortBy, this.sortDir);
}

class MarketplaceHubController extends GetxController {
  final MarketplaceService _service;

  MarketplaceHubController({MarketplaceService? service})
    : _service = service ?? MarketplaceService();

  MarketplaceService get service => _service;

  static const int _pageSize = 20;
  static const Duration _activityFreshFor = Duration(seconds: 30);

  /// A feed request that takes longer than this stops the spinner and shows a retry
  /// message instead of keeping the user waiting for the network's own timeout.
  static const Duration feedTimeout = Duration(seconds: 15);

  // Main Tab State: 0 = Find Loads, 1 = Find Trucks, 2 = My Activity
  final RxInt currentTabIndex = 0.obs;

  // Sub-Tab inside My Activity:
  // 0 = My Bids, 1 = My Booking Requests, 2 = Incoming Requests, 3 = My Listings
  final RxInt activitySubTabIndex = 0.obs;

  // Feed Data State
  final RxList<LoadPostModel> loads = <LoadPostModel>[].obs;
  final RxList<TruckPostModel> trucks = <TruckPostModel>[].obs;
  final RxBool loadsHasMore = false.obs;
  final RxBool trucksHasMore = false.obs;
  final RxBool isLoadingMore = false.obs;
  final RxBool isLoadsLoading = false.obs;
  final RxBool isTrucksLoading = false.obs;
  final RxString loadsError = ''.obs;
  final RxString trucksError = ''.obs;
  int _loadsPage = 0;
  int _trucksPage = 0;
  bool _loadsStale = true;
  bool _trucksStale = true;

  // Each new search bumps the id; responses for an older id are ignored, so a slow
  // earlier request can never overwrite the results of a newer filter.
  int _loadsRequestId = 0;
  int _trucksRequestId = 0;

  final Rx<LoadSort> loadSort = LoadSort.newest.obs;

  /// The Post button tucks into the screen edge while the user scrolls through the feed.
  final RxBool postButtonCollapsed = false.obs;
  final Rx<TruckSort> truckSort = TruckSort.nearest.obs;

  // My Activity Data State
  final RxList<LoadPostModel> myLoads = <LoadPostModel>[].obs;
  final RxList<TruckPostModel> myTrucks = <TruckPostModel>[].obs;
  final RxList<MarketplaceOfferModel> myBids = <MarketplaceOfferModel>[].obs;
  final RxList<MarketplaceBookingModel> myOutgoingBookings =
      <MarketplaceBookingModel>[].obs;
  final RxList<MarketplaceBookingModel> incomingBookings =
      <MarketplaceBookingModel>[].obs;
  final RxList<MarketplaceOfferModel> incomingOffers =
      <MarketplaceOfferModel>[].obs;
  final RxList<SavedSearchModel> savedSearches = <SavedSearchModel>[].obs;
  DateTime? _activityFetchedAt;

  final RxBool isActivityLoading = false.obs;
  final RxString activityError = ''.obs;

  /// Loading flag for the currently visible feed tab (kept for existing callers).
  RxBool get isLoading =>
      currentTabIndex.value == 1 ? isTrucksLoading : isLoadsLoading;

  /// Error for the currently visible feed tab (kept for existing callers).
  RxString get errorMessage =>
      currentTabIndex.value == 1 ? trucksError : loadsError;

  /// Message from the last failed action, for snackbars.
  String get lastActionError =>
      _service.lastError ?? 'Something went wrong. Please try again.'.tr;

  // Active Filter & Route Corridor State
  final Rx<String?> filterOrigin = Rx<String?>(null);
  final Rx<String?> filterDestination = Rx<String?>(null);
  final Rx<double?> filterOriginLat = Rx<double?>(null);
  final Rx<double?> filterOriginLng = Rx<double?>(null);
  final Rx<double?> filterDestLat = Rx<double?>(null);
  final Rx<double?> filterDestLng = Rx<double?>(null);
  final RxDouble filterRadiusKm = 200.0.obs;
  final Rx<CargoType?> filterCargoType = Rx<CargoType?>(null);
  /// Truck body types and lengths picked on the load board (empty = any truck).
  final Rx<VehicleFilter> vehicleFilter = const VehicleFilter().obs;

  bool get hasActiveFilters =>
      filterOrigin.value != null ||
      filterDestination.value != null ||
      filterCargoType.value != null ||
      !vehicleFilter.value.isEmpty;

  /// Sets the truck body/length filter of the load board and reloads it.
  void setVehicleFilter(VehicleFilter filter) {
    vehicleFilter.value = filter;
    _refreshFeedsForNewFilters();
  }

  double? get filterRouteDistanceKm => LocationService.estimateCityDistanceKm(
    originLat: filterOriginLat.value,
    originLng: filterOriginLng.value,
    originCity: filterOrigin.value,
    destLat: filterDestLat.value,
    destLng: filterDestLng.value,
    destCity: filterDestination.value,
  );

  /// Requests and offers that are waiting for *my* response.
  int get pendingIncomingCount {
    final pendingB = incomingBookings
        .where(
          (b) =>
              b.status == BookingStatus.PENDING_APPROVAL ||
              b.status == BookingStatus.REQUESTED,
        )
        .length;
    final pendingO = incomingOffers
        .where((o) => o.isAwaiting(o.listingOwnerCompanyId))
        .length;
    return pendingB + pendingO;
  }

  /// Counter-offers on my bids that are waiting for my answer.
  int get bidsAwaitingMeCount =>
      myBids.where((o) => o.isAwaiting(o.bidderCompanyId)).length;

  @override
  void onInit() {
    super.onInit();
    fetchMarketplaceFeed();
  }

  void setTab(int index) {
    currentTabIndex.value = index;
    if (index == 0 && (loads.isEmpty || _loadsStale)) {
      fetchLoads();
    } else if (index == 1 && (trucks.isEmpty || _trucksStale)) {
      fetchTrucks();
    } else if (index == 2) {
      fetchMyActivity(force: false);
    }
  }

  void setActivitySubTab(int subIndex) {
    activitySubTabIndex.value = subIndex;
  }

  /// Booked and not finished yet: confirmed, waiting for payment, on the road or under dispute.
  bool isOngoing(MarketplaceBookingModel b) =>
      b.status == BookingStatus.ACCEPTED ||
      b.status == BookingStatus.CONFIRMED ||
      b.status == BookingStatus.PENDING_PAYMENT ||
      b.status == BookingStatus.IN_PROGRESS ||
      b.status == BookingStatus.DISPUTED;

  /// The booking was made on one of my company's posts.
  bool isIncomingBooking(MarketplaceBookingModel b) => incomingBookings.any((x) => identical(x, b) || (x.id != null && x.id == b.id));

  /// Ongoing orders from both sides (my requests and requests on my posts), on the road first.
  List<MarketplaceBookingModel> get ongoingBookings {
    final seen = <int>{};
    final list = <MarketplaceBookingModel>[];
    for (final b in [...incomingBookings, ...myOutgoingBookings]) {
      if (!isOngoing(b)) continue;
      if (b.id != null && !seen.add(b.id!)) continue;
      list.add(b);
    }
    int rank(BookingStatus s) => s == BookingStatus.IN_PROGRESS ? 0 : (s == BookingStatus.DISPUTED ? 2 : 1);
    list.sort((a, b) => rank(a.status).compareTo(rank(b.status)));
    return list;
  }

  /// Called when the screen becomes visible again: refreshes whatever is out of date.
  void refreshIfStale() {
    setTab(currentTabIndex.value);
  }

  Future<void> fetchMarketplaceFeed() async {
    await Future.wait([fetchLoads(), fetchTrucks()]);
  }

  // ─── FIND LOADS ─────────────────────────────────────────────

  (double, double)? _originCoords() =>
      (filterOriginLat.value != null && filterOriginLng.value != null)
      ? (filterOriginLat.value!, filterOriginLng.value!)
      : LocationService.lookupCityCoordinates(filterOrigin.value);

  (double, double)? _destCoords() =>
      (filterDestLat.value != null && filterDestLng.value != null)
      ? (filterDestLat.value!, filterDestLng.value!)
      : LocationService.lookupCityCoordinates(filterDestination.value);

  /// Loads the first page of the load board for the current filters and sort.
  Future<void> fetchLoads() async {
    final requestId = ++_loadsRequestId;
    try {
      // Inside the try so the finally always clears the spinner, even if setting the
      // flags throws.
      isLoadsLoading.value = loads.isEmpty;
      loadsError.value = '';
      final page = await _searchLoads(0).timeout(feedTimeout);
      if (requestId != _loadsRequestId) return;
      loads.assignAll(page.items);
      _loadsPage = 0;
      loadsHasMore.value = page.hasMore;
      _loadsStale = false;
    } on MarketplaceException catch (e) {
      if (requestId != _loadsRequestId) return;
      loadsError.value = e.message;
    } on TimeoutException {
      if (requestId != _loadsRequestId) return;
      loadsError.value = 'The server is taking too long to respond. Pull down or tap retry.'.tr;
    } catch (e) {
      if (requestId != _loadsRequestId) return;
      loadsError.value = 'Could not load the marketplace. Please try again.'.tr;
    } finally {
      if (requestId == _loadsRequestId) isLoadsLoading.value = false;
    }
  }

  Future<void> loadMoreLoads() async {
    if (isLoadingMore.value || !loadsHasMore.value) return;
    final requestId = _loadsRequestId;
    isLoadingMore.value = true;
    try {
      final page = await _searchLoads(_loadsPage + 1);
      if (requestId != _loadsRequestId) return;
      final known = loads.map((l) => l.listingId).toSet();
      loads.addAll(page.items.where((l) => !known.contains(l.listingId)));
      _loadsPage = page.page;
      loadsHasMore.value = page.hasMore;
    } on MarketplaceException catch (e) {
      Get.snackbar('Could not load more'.tr, e.message, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoadingMore.value = false;
    }
  }

  Future<MarketplacePage<LoadPostModel>> _searchLoads(int page) {
    final origin = filterOrigin.value != null ? _originCoords() : null;
    return _service.searchLoadsPage(
      originCity: filterOrigin.value,
      destinationCity: filterDestination.value,
      originLat: origin?.$1,
      originLng: origin?.$2,
      radiusKm: filterRadiusKm.value,
      cargoType: filterCargoType.value?.name,
      sortBy: loadSort.value.sortBy,
      sortDir: loadSort.value.sortDir,
      page: page,
      size: _pageSize,
      bodyTypes: vehicleFilter.value.bodies.toList(),
      lengthCodes: vehicleFilter.value.lengths.toList(),
    );
  }

  void setLoadSort(LoadSort sort) {
    if (loadSort.value == sort) return;
    loadSort.value = sort;
    fetchLoads();
  }

  // ─── FIND TRUCKS ────────────────────────────────────────────

  Future<void> fetchTrucks() async {
    final requestId = ++_trucksRequestId;
    try {
      // Inside the try so the finally always clears the spinner, even if setting the
      // flags throws.
      isTrucksLoading.value = trucks.isEmpty;
      trucksError.value = '';
      final page = await _searchTrucks(0).timeout(feedTimeout);
      if (requestId != _trucksRequestId) return;
      trucks.assignAll(page.items);
      _trucksPage = 0;
      trucksHasMore.value = page.hasMore;
      _trucksStale = false;
    } on MarketplaceException catch (e) {
      if (requestId != _trucksRequestId) return;
      trucksError.value = e.message;
    } on TimeoutException {
      if (requestId != _trucksRequestId) return;
      trucksError.value = 'The server is taking too long to respond. Pull down or tap retry.'.tr;
    } catch (e) {
      if (requestId != _trucksRequestId) return;
      trucksError.value = 'Could not load the marketplace. Please try again.'.tr;
    } finally {
      if (requestId == _trucksRequestId) isTrucksLoading.value = false;
    }
  }

  Future<void> loadMoreTrucks() async {
    if (isLoadingMore.value || !trucksHasMore.value) return;
    final requestId = _trucksRequestId;
    isLoadingMore.value = true;
    try {
      final page = await _searchTrucks(_trucksPage + 1);
      if (requestId != _trucksRequestId) return;
      final known = trucks.map((t) => t.listingId).toSet();
      trucks.addAll(page.items.where((t) => !known.contains(t.listingId)));
      _trucksPage = page.page;
      trucksHasMore.value = page.hasMore;
    } on MarketplaceException catch (e) {
      Get.snackbar('Could not load more'.tr, e.message, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoadingMore.value = false;
    }
  }

  Future<MarketplacePage<TruckPostModel>> _searchTrucks(int page) {
    final o = _originCoords();
    final d = _destCoords();
    return _service.searchTrucksPage(
      currentCity: filterOrigin.value,
      routeTo: filterDestination.value,
      originLat: o?.$1,
      originLng: o?.$2,
      destinationLat: d?.$1,
      destinationLng: d?.$2,
      radiusKm: filterRadiusKm.value,
      sortBy: truckSort.value.sortBy,
      sortDir: truckSort.value.sortDir,
      page: page,
      size: _pageSize,
    );
  }

  void setTruckSort(TruckSort sort) {
    if (truckSort.value == sort) return;
    truckSort.value = sort;
    fetchTrucks();
  }

  // ─── MY ACTIVITY ────────────────────────────────────────────

  Future<void> fetchMyListings() async {
    await fetchMyActivity(force: true);
  }

  /// Refreshes My Activity. Skipped when the data is younger than 30 s unless [force].
  Future<void> fetchMyActivity({bool force = true}) async {
    final fetchedAt = _activityFetchedAt;
    if (!force &&
        fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < _activityFreshFor) {
      return;
    }
    if (isActivityLoading.value) return;
    isActivityLoading.value = true;
    activityError.value = '';
    try {
      final results = await Future.wait([
        _service.getMyLoads(),
        _service.getMyTrucks(),
        _service.getMyOffers(),
        _service.getMyBookings(role: 'OUTGOING'),
        _service.getMyBookings(role: 'INCOMING'),
        _service.getIncomingOffers(),
      ]).timeout(feedTimeout);

      myLoads.assignAll(results[0] as List<LoadPostModel>);
      myTrucks.assignAll(results[1] as List<TruckPostModel>);
      myBids.assignAll(results[2] as List<MarketplaceOfferModel>);
      myOutgoingBookings.assignAll(results[3] as List<MarketplaceBookingModel>);
      incomingBookings.assignAll(results[4] as List<MarketplaceBookingModel>);
      incomingOffers.assignAll(results[5] as List<MarketplaceOfferModel>);
      _activityFetchedAt = DateTime.now();

      final everythingEmpty = results.every((r) => r.isEmpty);
      if (everythingEmpty && _service.lastError != null) {
        activityError.value = _service.lastError!;
      }
    } on TimeoutException {
      activityError.value = 'The server is taking too long to respond. Pull down to retry.'.tr;
    } catch (e) {
      activityError.value = 'Could not load your activity. Pull down to retry.'.tr;
    } finally {
      isActivityLoading.value = false;
    }
  }

  // ─── FILTERS ────────────────────────────────────────────────

  void applyFilters(
    String? origin,
    String? destination,
    CargoType? cargoType, {
    double? originLat,
    double? originLng,
    double? destLat,
    double? destLng,
    double? radiusKm,
  }) {
    filterOrigin.value = origin;
    filterDestination.value = destination;
    filterCargoType.value = cargoType;
    filterOriginLat.value = originLat;
    filterOriginLng.value = originLng;
    filterDestLat.value = destLat;
    filterDestLng.value = destLng;
    if (radiusKm != null && radiusKm > 0) {
      filterRadiusKm.value = radiusKm;
    }
    _refreshFeedsForNewFilters();
  }

  void clearFilters() {
    filterOrigin.value = null;
    filterDestination.value = null;
    filterCargoType.value = null;
    vehicleFilter.value = const VehicleFilter();
    filterOriginLat.value = null;
    filterOriginLng.value = null;
    filterDestLat.value = null;
    filterDestLng.value = null;
    filterRadiusKm.value = 200.0;
    _refreshFeedsForNewFilters();
  }

  /// Clears the feeds (so the spinner shows) and reloads the visible one; the other tab
  /// is marked stale and reloads when opened.
  void _refreshFeedsForNewFilters() {
    _loadsStale = true;
    _trucksStale = true;
    loads.clear();
    trucks.clear();
    if (currentTabIndex.value == 1) {
      fetchTrucks();
    } else {
      fetchLoads();
    }
  }

  // ─── SAVED SEARCHES ─────────────────────────────────────────

  Future<void> fetchSavedSearches() async {
    savedSearches.assignAll(await _service.getSavedSearches());
  }

  /// Saves the current filters as an alert for the visible tab (loads or trucks).
  Future<bool> saveCurrentFiltersAsAlert() async {
    if (filterOrigin.value == null && filterDestination.value == null) {
      _service.lastError = 'Pick an origin or destination first.'.tr;
      return false;
    }
    final ok = await _service.saveSearch(
      SavedSearchModel(
        searchType: currentTabIndex.value == 1 ? 'TRUCK' : 'LOAD',
        originCity: filterOrigin.value,
        destinationCity: filterDestination.value,
        cargoType: currentTabIndex.value == 1 ? null : filterCargoType.value,
      ),
    );
    if (ok) await fetchSavedSearches();
    return ok;
  }

  Future<bool> deleteSavedSearch(int id) async {
    final ok = await _service.deleteSavedSearch(id);
    if (ok) savedSearches.removeWhere((s) => s.id == id);
    return ok;
  }

  void applySavedSearch(SavedSearchModel search) {
    currentTabIndex.value = search.searchType == 'TRUCK' ? 1 : 0;
    applyFilters(search.originCity, search.destinationCity, search.cargoType);
  }

  // ─── OFFERS ─────────────────────────────────────────────────

  Future<void> submitBidOnLoad({
    required LoadPostModel load,
    required double amount,
    required int advancePct,
    required PaymentTermType terms,
    String? remarks,
  }) async {
    if (load.listingId == null) return;

    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    final offer = MarketplaceOfferModel(
      listingId: load.listingId,
      offeredAmount: amount,
      advancePercentage: advancePct,
      paymentTerms: terms,
      remarks: remarks,
    );

    bool success = false;
    try {
      success = await _service.submitOffer(offer);
    } finally {
      if (Get.isDialogOpen ?? false) {
        Get.back();
      }
    }

    if (success) {
      Get.snackbar(
        'Bid Submitted!'.tr,
        'Your bid of ₹@toStringAsFixed on route @originCity → @destinationCity has been sent to the load owner.'.trParams({'toStringAsFixed': '${amount.toStringAsFixed(0)}', 'originCity': '${load.originCity}', 'destinationCity': '${load.destinationCity}'}),
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFECFDF5),
        colorText: const Color(0xFF065F46),
        duration: const Duration(seconds: 4),
      );
      fetchMyActivity();
    } else {
      Get.snackbar(
        'Bid Not Submitted'.tr,
        lastActionError,
        snackPosition: SnackPosition.TOP,
        backgroundColor: const Color(0xFFFEF2F2),
        colorText: const Color(0xFFDC2626),
      );
    }
  }

  /// Accepts an offer. The backend creates and confirms the booking in the same step.
  Future<bool> acceptOffer(int offerId) async {
    final bookingId = await _service.acceptOfferForBooking(offerId);
    if (bookingId != null) {
      _loadsStale = true;
      _trucksStale = true;
      await fetchMyActivity();
    }
    return bookingId != null;
  }

  /// Message the backend returned for the last successful action (e.g. the booking number).
  String? get lastActionMessage => _service.lastMessage;

  /// Rejects an offer waiting on me, or withdraws my own pending offer.
  Future<bool> rejectOffer(int offerId) async {
    final ok = await _service.rejectOffer(offerId);
    if (ok) {
      await fetchMyActivity();
    }
    return ok;
  }

  Future<bool> sendCounterOffer({
    required int offerId,
    required double amount,
    int? advancePct,
    PaymentTermType? paymentTerms,
    String? remarks,
  }) async {
    final ok = await _service.counterOffer(
      offerId,
      MarketplaceOfferModel(
        offeredAmount: amount,
        advancePercentage: advancePct,
        paymentTerms: paymentTerms,
        remarks: remarks,
      ),
    );
    if (ok) {
      await fetchMyActivity();
    }
    return ok;
  }

  Future<List<MarketplaceOfferModel>> loadOfferThread(int offerId) =>
      _service.getOfferThread(offerId);

  // ─── BOOKINGS ───────────────────────────────────────────────

  Future<bool> acceptBookingRequest(
    int bookingId, {
    int? vehicleId,
    int? driverId,
  }) async {
    final res = await _service.acceptBooking(
      bookingId,
      vehicleId: vehicleId,
      driverId: driverId,
    );
    if (res != null) {
      _loadsStale = true;
      _trucksStale = true;
      await fetchMyActivity();
      return true;
    }
    return false;
  }

  Future<bool> rejectBookingRequest(int bookingId, String reason) async {
    final res = await _service.rejectBooking(bookingId, reason: reason);
    if (res != null) {
      await fetchMyActivity();
      return true;
    }
    return false;
  }

  Future<bool> counterBookingRequest(
    int bookingId, {
    required double counterFreight,
    String? remarks,
  }) async {
    final res = await _service.counterBooking(
      bookingId,
      counterFreight: counterFreight,
      remarks: remarks,
    );
    if (res != null) {
      await fetchMyActivity();
      return true;
    }
    return false;
  }

  Future<bool> cancelBookingRequest(int bookingId, String reason) async {
    final ok = await _service.cancelBooking(
      bookingId,
      'USER_CANCELLED',
      reason,
    );
    if (ok) {
      await fetchMyActivity();
    }
    return ok;
  }

  // ─── MY LISTINGS ────────────────────────────────────────────

  /// Re-publishes an expired listing for another 72 hours.
  Future<bool> renewListing(int listingId, {required bool isLoad}) async {
    final ok = await _service.renewListing(listingId, isLoad: isLoad);
    if (ok) {
      if (isLoad) {
        _loadsStale = true;
      } else {
        _trucksStale = true;
      }
      await fetchMyActivity();
    }
    return ok;
  }
}
