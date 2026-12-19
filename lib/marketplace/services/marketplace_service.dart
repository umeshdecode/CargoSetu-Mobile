import 'dart:developer';
import 'package:dio/dio.dart' show Response;
import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/util/constant.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:get/get.dart' hide Response;
import 'package:get_storage/get_storage.dart';
import '../models/load_post_model.dart';
import '../models/truck_post_model.dart';
import '../models/marketplace_offer_model.dart';
import '../models/price_breakup_model.dart';
import '../models/marketplace_booking_model.dart';
import '../models/marketplace_trip_model.dart';
import '../models/marketplace_payment_model.dart';
import '../models/marketplace_chat_model.dart';
import '../models/dispute_rating_model.dart';
import '../models/marketplace_enums.dart';
import '../tracking/trip_tracking_model.dart';

class MarketplaceService {
  final ApiRequest? _injectedApi;
  late final ApiRequest _api = _injectedApi ?? ApiRequest();

  MarketplaceService({ApiRequest? api}) : _injectedApi = api;

  /// User-facing message from the most recent failed call (backend `responseMessege`
  /// when available). Cleared by every successful call.
  String? lastError;

  /// Message the backend returned with the most recent successful call, if any.
  String? lastMessage;

  /// A call succeeded only if the HTTP status is 2xx AND the body's `responseCode`
  /// (when present) is 2xx. Older endpoints reported failures inside a 200 body.
  bool _isOk(Response response) {
    final status = response.statusCode ?? 0;
    final body = response.data;
    final bodyCode = body is Map ? (body['responseCode'] as num?)?.toInt() : null;
    final ok = status >= 200 && status < 300 &&
        (bodyCode == null || (bodyCode >= 200 && bodyCode < 300));
    lastError = ok ? null : (_messageFromBody(body) ?? 'Request failed (@status)'.trParams({'status': '$status'}));
    lastMessage = ok ? _messageFromBody(body) : null;
    return ok;
  }

  static String? _messageFromBody(dynamic body) {
    if (body is Map) {
      final msg = body['responseMessege'] ?? body['responseMessage'] ?? body['message'];
      if (msg != null && msg.toString().trim().isNotEmpty) return msg.toString().trim();
    }
    return null;
  }

  void _recordError(Object e, String operation) {
    lastError = ApiRequest.formatErrorMessage(e);
    log('❌ $operation error: $e');
  }

  int? _resolveCurrentStaffId(int? explicitStaffId) {
    if (explicitStaffId != null && explicitStaffId > 0) return explicitStaffId;
    try {
      if (Get.isRegistered<SessionService>()) {
        final id = Get.find<SessionService>().currentStaffId.value;
        if (id > 0) return id;
      }
      final stored = GetStorage().read(Constant.staffId);
      if (stored is int && stored > 0) return stored;
      if (stored != null) {
        final parsed = int.tryParse(stored.toString());
        if (parsed != null && parsed > 0) return parsed;
      }
    } catch (_) {}
    return null;
  }

  // ─── LOADS ──────────────────────────────────────────────────

  Future<List<LoadPostModel>> searchLoads({
    String? originCity,
    String? destinationCity,
    String? cargoType,
    DateTime? pickupDate,
    DateTime? pickupFrom,
    DateTime? pickupTo,
    double? minWeight,
    double? maxWeight,
    String? requiredTruckType,
    String? truckType,
    int? page,
    int? size,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (originCity != null && originCity.trim().isNotEmpty) {
        query['originCity'] = originCity.trim();
      }
      if (destinationCity != null && destinationCity.trim().isNotEmpty) {
        query['destinationCity'] = destinationCity.trim();
      }
      if (cargoType != null && cargoType.isNotEmpty) {
        query['cargoType'] = cargoType;
      }
      if (pickupDate != null) {
        query['pickupDate'] = pickupDate.toIso8601String();
      }
      if (pickupFrom != null) {
        query['pickupFrom'] = pickupFrom.toIso8601String();
      }
      if (pickupTo != null) query['pickupTo'] = pickupTo.toIso8601String();
      if (minWeight != null) query['minWeight'] = minWeight;
      if (maxWeight != null) query['maxWeight'] = maxWeight;
      final effectiveTruckType = requiredTruckType ?? truckType;
      if (effectiveTruckType != null && effectiveTruckType.isNotEmpty) {
        query['requiredTruckType'] = effectiveTruckType;
      }
      if (page != null) query['page'] = page;
      if (size != null) query['size'] = size;

      final response = await _api.get(
        url: Urls.marketplaceLoads,
        queryParams: query.isNotEmpty ? query : null,
      );

      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => LoadPostModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'searchLoads');
      return [];
    }
  }

  Future<List<LoadPostModel>> getMyLoads({
    String? status,
    int? page,
    int? size,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (status != null && status.trim().isNotEmpty) {
        query['status'] = status.trim();
      }
      if (page != null) query['page'] = page;
      if (size != null) query['size'] = size;

      final response = await _api.get(
        url: Urls.marketplaceMyLoads,
        queryParams: query.isNotEmpty ? query : null,
      );

      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => LoadPostModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getMyLoads');
      return [];
    }
  }

  Future<LoadPostModel?> getLoadDetails(int id) async {
    try {
      final response = await _api.get(url: Urls.marketplaceLoadById(id));
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return LoadPostModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'getLoadDetails');
      return null;
    }
  }

  Future<bool> createLoadPost(LoadPostModel model) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceLoads,
        data: model.toJson(),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'createLoadPost');
      return false;
    }
  }

  Future<bool> publishLoad(int id) async {
    try {
      final response = await _api.post(url: Urls.marketplaceLoadPublish(id));
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'publishLoad');
      return false;
    }
  }

  Future<bool> closeLoad(int id) async {
    try {
      final response = await _api.post(url: Urls.marketplaceLoadClose(id));
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'closeLoad');
      return false;
    }
  }

  // ─── TRUCKS ─────────────────────────────────────────────────

  Future<List<TruckPostModel>> searchTrucks({
    String? currentCity,
    String? routeTo,
    String? originCity,
    String? destinationCity,
    double? originLat,
    double? originLng,
    double? destinationLat,
    double? destinationLng,
    double? radiusKm,
    String? truckType,
    String? bodyType,
    double? minCapacity,
    int? page,
    int? size,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (currentCity != null && currentCity.trim().isNotEmpty) {
        query['currentCity'] = currentCity.trim();
      }
      if (routeTo != null && routeTo.trim().isNotEmpty) {
        query['routeTo'] = routeTo.trim();
      }
      if (originCity != null && originCity.trim().isNotEmpty) {
        query['originCity'] = originCity.trim();
      }
      if (destinationCity != null && destinationCity.trim().isNotEmpty) {
        query['destinationCity'] = destinationCity.trim();
      }
      if (originLat != null) query['originLat'] = originLat;
      if (originLng != null) query['originLng'] = originLng;
      if (destinationLat != null) query['destinationLat'] = destinationLat;
      if (destinationLng != null) query['destinationLng'] = destinationLng;
      final hasRouteFilter =
          (currentCity != null && currentCity.trim().isNotEmpty) ||
          (originCity != null && originCity.trim().isNotEmpty) ||
          (routeTo != null && routeTo.trim().isNotEmpty) ||
          (destinationCity != null && destinationCity.trim().isNotEmpty) ||
          originLat != null ||
          destinationLat != null;
      if (radiusKm != null) {
        query['radiusKm'] = radiusKm;
      } else if (hasRouteFilter) {
        query['radiusKm'] = 200.0;
      }
      if (truckType != null && truckType.isNotEmpty) {
        query['truckType'] = truckType;
      }
      if (bodyType != null && bodyType.isNotEmpty) {
        query['bodyType'] = bodyType;
      }
      if (minCapacity != null) query['minCapacity'] = minCapacity;
      if (page != null) query['page'] = page;
      if (size != null) query['size'] = size;

      final response = await _api.get(
        url: Urls.marketplaceTrucks,
        queryParams: query.isNotEmpty ? query : null,
      );

      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => TruckPostModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'searchTrucks');
      return [];
    }
  }

  Future<List<TruckPostModel>> getMyTrucks({
    String? status,
    int? page,
    int? size,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (status != null && status.trim().isNotEmpty) {
        query['status'] = status.trim();
      }
      if (page != null) query['page'] = page;
      if (size != null) query['size'] = size;

      final response = await _api.get(
        url: Urls.marketplaceMyTrucks,
        queryParams: query.isNotEmpty ? query : null,
      );

      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => TruckPostModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getMyTrucks');
      return [];
    }
  }

  Future<TruckPostModel?> getTruckDetails(int id) async {
    try {
      final response = await _api.get(url: Urls.marketplaceTruckById(id));
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return TruckPostModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'getTruckDetails');
      return null;
    }
  }

  Future<bool> createTruckPost(TruckPostModel model) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceTrucks,
        data: model.toJson(),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'createTruckPost');
      return false;
    }
  }

  Future<bool> publishTruck(int id) async {
    try {
      final response = await _api.post(url: Urls.marketplaceTruckPublish(id));
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'publishTruck');
      return false;
    }
  }

  Future<bool> closeTruck(int id) async {
    try {
      final response = await _api.post(url: Urls.marketplaceTruckClose(id));
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'closeTruck');
      return false;
    }
  }

  // ─── OFFERS & NEGOTIATION ───────────────────────────────────

  Future<List<MarketplaceOfferModel>> getMyOffers() async {
    try {
      final response = await _api.get(url: Urls.marketplaceMyOffers);
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => MarketplaceOfferModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getMyOffers');
      return [];
    }
  }

  Future<List<MarketplaceOfferModel>> getOffersForListing(int listingId) async {
    try {
      final response = await _api.get(
        url: Urls.marketplaceOffersForListing(listingId),
      );
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => MarketplaceOfferModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getOffersForListing');
      return [];
    }
  }

  /// Payment breakup of [amount] (or the listing's asking rate when [amount] is null), with the
  /// listing's bid limits and instant-book flag when [listingId] is given. Null on failure.
  Future<PriceBreakupModel?> getPriceBreakup({
    double? amount,
    int? listingId,
    String? paymentTerms,
    int? advancePercentage,
  }) async {
    try {
      final response = await _api.get(url: Urls.marketplacePriceBreakup, queryParams: {
        if (amount != null) 'amount': amount.round(),
        if (listingId != null) 'listingId': listingId,
        if (paymentTerms != null) 'paymentTerms': paymentTerms,
        if (advancePercentage != null) 'advancePercentage': advancePercentage,
      });
      final data = (response.data as Map?)?['data'];
      if (!_isOk(response) || data is! Map) return null;
      return PriceBreakupModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      _recordError(e, 'getPriceBreakup');
      return null;
    }
  }

  /// Sends an offer and returns the saved offer (with bookingId and instantBooked when it met the
  /// asking rate and booked the listing at once), or null on failure (see [lastError]).
  Future<MarketplaceOfferModel?> placeOffer(MarketplaceOfferModel offer) async {
    final listingId = offer.listingId;
    if (listingId == null || listingId <= 0) {
      lastError = 'This post could not be found.'.tr;
      return null;
    }
    try {
      final response = await _api.post(
        url: Urls.marketplaceOffersForListing(listingId),
        data: offer.toJson(),
      );
      if (!_isOk(response)) return null;
      final data = (response.data as Map?)?['data'];
      if (data is Map) return MarketplaceOfferModel.fromJson(Map<String, dynamic>.from(data));
      return offer;
    } catch (e) {
      _recordError(e, 'placeOffer');
      return null;
    }
  }

  Future<bool> submitOffer(MarketplaceOfferModel offer) async {
    final listingId = offer.listingId;
    if (listingId == null || listingId <= 0) {
      log('❌ submitOffer error: valid listingId is required');
      return false;
    }
    try {
      final response = await _api.post(
        url: Urls.marketplaceOffersForListing(listingId),
        data: offer.toJson(),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'submitOffer');
      return false;
    }
  }

  Future<bool> acceptOffer(int offerId) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceOfferAccept(offerId),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'acceptOffer');
      return false;
    }
  }

  Future<bool> rejectOffer(int offerId) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceOfferReject(offerId),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'rejectOffer');
      return false;
    }
  }

  Future<bool> counterOffer(
    int offerId,
    Object counterOfferOrAmount, {
    PaymentTermType? paymentTerms,
    String? remarks,
  }) async {
    try {
      Map<String, dynamic> payload;
      if (counterOfferOrAmount is MarketplaceOfferModel) {
        payload = counterOfferOrAmount.toJson();
      } else {
        final amt = (counterOfferOrAmount as num).toDouble();
        payload = {
          'amount': amt,
          if (paymentTerms != null) 'paymentTerms': paymentTerms.name,
          if (remarks != null && remarks.isNotEmpty) 'message': remarks,
        };
      }
      final response = await _api.post(
        url: Urls.marketplaceOfferCounter(offerId),
        data: payload,
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'counterOffer');
      return false;
    }
  }

  // ─── BOOKINGS ───────────────────────────────────────────────

  Future<List<MarketplaceBookingModel>> getMyBookings({
    String? role,
    String? status,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (role != null) query['role'] = role;
      if (status != null) query['status'] = status;

      final response = await _api.get(
        url: Urls.marketplaceBookings,
        queryParams: query.isNotEmpty ? query : null,
      );

      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => MarketplaceBookingModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getMyBookings');
      return [];
    }
  }

  Future<MarketplaceBookingModel?> getBookingDetails(int bookingId) async {
    try {
      final response = await _api.get(
        url: Urls.marketplaceBookingById(bookingId),
      );
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return MarketplaceBookingModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'getBookingDetails');
      return null;
    }
  }

  Future<bool> createBooking(MarketplaceBookingModel booking) async {
    try {
      final url = booking.listingId != null
          ? Urls.marketplaceBookListing(booking.listingId!)
          : Urls.marketplaceBookings;
      final response = await _api.post(url: url, data: booking.toJson());
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'createBooking');
      return false;
    }
  }

  Future<MarketplaceBookingModel?> acceptBooking(
    int bookingId, {
    int? vehicleId,
    int? driverId,
  }) async {
    try {
      final body = <String, dynamic>{
        if (vehicleId != null) 'vehicleId': vehicleId,
        if (driverId != null) 'driverId': driverId,
      };
      final response = await _api.post(
        url: Urls.marketplaceBookingAccept(bookingId),
        data: body.isNotEmpty ? body : null,
      );
      if (_isOk(response)) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic> && data.containsKey('id')) {
          return MarketplaceBookingModel.fromJson(data);
        }
        return MarketplaceBookingModel(
          id: bookingId,
          agreedFreight: 0,
          status: BookingStatus.CONFIRMED,
        );
      }
      return null;
    } catch (e) {
      _recordError(e, 'acceptBooking');
      return null;
    }
  }

  Future<MarketplaceBookingModel?> rejectBooking(
    int bookingId, {
    String? reason,
  }) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceBookingReject(bookingId),
        data: {
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
      if (_isOk(response)) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic> && data.containsKey('id')) {
          return MarketplaceBookingModel.fromJson(data);
        }
        return MarketplaceBookingModel(
          id: bookingId,
          agreedFreight: 0,
          status: BookingStatus.REJECTED,
          rejectionReason: reason,
        );
      }
      return null;
    } catch (e) {
      _recordError(e, 'rejectBooking');
      return null;
    }
  }

  Future<MarketplaceBookingModel?> counterBooking(
    int bookingId, {
    required double counterFreight,
    PaymentTermType? paymentTerms,
    int? advancePercentage,
    String? remarks,
  }) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceBookingCounter(bookingId),
        data: {
          // Backend field is `proposedFreight` (it also accepts `counterFreight` as an alias).
          'proposedFreight': counterFreight,
          if (paymentTerms != null) 'paymentTerms': paymentTerms.name,
          if (advancePercentage != null) 'advancePercentage': advancePercentage,
          if (remarks != null && remarks.trim().isNotEmpty)
            'remarks': remarks.trim(),
        },
      );
      if (_isOk(response)) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic> && data.containsKey('id')) {
          return MarketplaceBookingModel.fromJson(data);
        }
        return MarketplaceBookingModel(
          id: bookingId,
          agreedFreight: counterFreight,
          counterFreight: counterFreight,
          status: BookingStatus.COUNTERED,
          remarks: remarks,
        );
      }
      return null;
    } catch (e) {
      _recordError(e, 'counterBooking');
      return null;
    }
  }

  Future<bool> cancelBooking(
    int bookingId,
    String reasonCode,
    String reasonText,
  ) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceBookingCancel(bookingId),
        data: {'reasonCode': reasonCode, 'reasonText': reasonText},
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'cancelBooking');
      return false;
    }
  }

  // ─── TRIPS ──────────────────────────────────────────────────

  Future<MarketplaceTripModel?> getTrip(int tripId) async {
    try {
      final response = await _api.get(url: Urls.marketplaceTripById(tripId));
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return MarketplaceTripModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'getTrip');
      return null;
    }
  }

  Future<List<MarketplaceTripModel>> getActiveTrips() async {
    try {
      final response = await _api.get(url: Urls.marketplaceActiveTrips);
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => MarketplaceTripModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getActiveTrips');
      return [];
    }
  }

  Future<List<TripEventModel>> getTripTimeline(int tripId) async {
    try {
      final response = await _api.get(
        url: Urls.marketplaceTripTimeline(tripId),
      );
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => TripEventModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getTripTimeline');
      return [];
    }
  }

  // ─── M2: trip tracking ───

  /// Six steps, truck location, driver and vehicle of a booking's trip; null when there is no trip yet.
  Future<TripTrackingModel?> getTracking(int bookingId) async {
    try {
      final response = await _api.get(url: Urls.marketplaceBookingTracking(bookingId));
      final data = (response.data as Map?)?['data'];
      if (!_isOk(response) || data is! Map) return null;
      return TripTrackingModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      _recordError(e, 'getTracking');
      return null;
    }
  }

  /// Driver login: marketplace trips assigned to me that are not finished.
  Future<List<TripTrackingModel>> getDriverMarketplaceTrips() async {
    try {
      final response = await _api.get(url: Urls.driverMarketplaceTrips);
      final list = (response.data as Map?)?['dataList'];
      if (!_isOk(response) || list is! List) return [];
      return list.whereType<Map>().map((e) => TripTrackingModel.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (e) {
      _recordError(e, 'getDriverMarketplaceTrips');
      return [];
    }
  }

  /// Driver login: marks the next step (REACHED_LOADING, LOADING_COMPLETED, IN_TRANSIT, REACHED_UNLOADING, DELIVERED).
  Future<TripTrackingModel?> markDriverStep(int tripId, String step, {double? lat, double? lng}) async {
    try {
      final response = await _api.post(
        url: Urls.driverMarketplaceTripStep(tripId),
        data: {'step': step, if (lat != null) 'lat': lat, if (lng != null) 'lng': lng},
      );
      final data = (response.data as Map?)?['data'];
      if (!_isOk(response)) return null;
      return data is Map ? TripTrackingModel.fromJson(Map<String, dynamic>.from(data)) : const TripTrackingModel();
    } catch (e) {
      _recordError(e, 'markDriverStep');
      return null;
    }
  }

  /// Driver login: sends points the phone collected. Returns false in `track` when the trip no longer
  /// needs tracking, or null when sending failed (keep the points and try again later).
  Future<({bool track, int step})?> sendDriverLocations(int tripId, List<TrackPoint> points) async {
    try {
      final response = await _api.post(
        url: Urls.driverMarketplaceTripLocations(tripId),
        data: {'points': points.map((p) => p.toJson()).toList()},
      );
      if (!_isOk(response)) return null;
      final data = (response.data as Map?)?['data'];
      final map = data is Map ? data : const {};
      return (track: map['track'] != false, step: (map['step'] as num?)?.toInt() ?? 0);
    } catch (e) {
      _recordError(e, 'sendDriverLocations');
      return null;
    }
  }

  Future<bool> addTripEvent(int tripId, TripEventModel event) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceTripEvents(tripId),
        data: event.toJson(),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'addTripEvent');
      return false;
    }
  }

  Future<bool> updateLocation(
    int tripId,
    double lat,
    double lng, {
    String? source,
  }) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceTripLocation(tripId),
        data: {'lat': lat, 'lng': lng, 'source': ?source},
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'updateLocation');
      return false;
    }
  }

  Future<TripLocationModel?> getLatestLocation(int tripId) async {
    try {
      final response = await _api.get(url: Urls.marketplaceTripLocation(tripId));
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return TripLocationModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'getLatestLocation');
      return null;
    }
  }

  // ─── WALLET & PAYMENTS ──────────────────────────────────────

  Future<WalletStatementModel?> getWalletStatement() async {
    try {
      final response = await _api.get(url: Urls.marketplaceWalletStatement);
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return WalletStatementModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'getWalletStatement');
      return null;
    }
  }

  // ─── CHAT & MESSAGES ────────────────────────────────────────

  Future<List<ChatConversationModel>> getConversations() async {
    try {
      final response = await _api.get(url: Urls.marketplaceConversations);
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => ChatConversationModel.fromJson(e))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getConversations');
      return [];
    }
  }

  Future<List<ChatMessageModel>> getMessages(
    int conversationId, {
    int? currentStaffId,
  }) async {
    try {
      final staffId = _resolveCurrentStaffId(currentStaffId);
      final response = await _api.get(
        url: Urls.marketplaceMessages(conversationId),
      );
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        dynamic rawList = body is Map
            ? (body['dataList'] ?? body['data'])
            : body;
        if (rawList is List) {
          return rawList
              .whereType<Map<String, dynamic>>()
              .map((e) => ChatMessageModel.fromJson(e, currentStaffId: staffId))
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getMessages');
      return [];
    }
  }

  Future<ChatConversationModel?> startConversation({
    int? listingId,
    int? bookingId,
    required int participantCompanyId,
    int? participantStaffId,
    String? initialMessage,
  }) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceConversations,
        data: {
          'listingId': ?listingId,
          'bookingId': ?bookingId,
          'participantCompanyId': participantCompanyId,
          if (participantStaffId != null && participantStaffId > 0)
            'participantStaffId': participantStaffId,
          if (initialMessage != null && initialMessage.trim().isNotEmpty)
            'initialMessage': initialMessage.trim(),
        },
      );
      if (_isOk(response) &&
          response.data != null) {
        final body = response.data;
        final data = body is Map ? (body['data'] ?? body) : body;
        if (data is Map<String, dynamic>) {
          return ChatConversationModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      _recordError(e, 'startConversation');
      return null;
    }
  }

  Future<bool> sendMessage(int conversationId, String message) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceMessages(conversationId),
        data: {'message': message, 'messageType': 'TEXT'},
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'sendMessage');
      return false;
    }
  }

  Future<bool> markMessagesAsRead(int conversationId) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceConversationRead(conversationId),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'markMessagesAsRead');
      return false;
    }
  }

  // ─── DISPUTES & RATINGS ─────────────────────────────────────

  Future<bool> raiseDispute(DisputeModel dispute) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceDisputes,
        data: dispute.toJson(),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'raiseDispute');
      return false;
    }
  }

  Future<bool> submitRating(RatingReviewModel rating) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceRatings,
        data: rating.toJson(),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'submitRating');
      return false;
    }
  }

  // ─── PAGED FEEDS (throw on failure so the UI can show an error state) ──────

  MarketplacePage<T> _parsePage<T>(
    Response response,
    T Function(Map<String, dynamic>) fromJson,
    int requestedPage,
    int requestedSize,
  ) {
    if (!_isOk(response)) {
      throw MarketplaceException(lastError ?? 'Could not load listings'.tr);
    }
    final body = response.data;
    final raw = body is Map ? (body['dataList'] ?? body['data']) : body;
    final items = raw is List
        ? raw.whereType<Map<String, dynamic>>().map(fromJson).toList()
        : <T>[];
    final totalPages = body is Map ? (body['totalPages'] as num?)?.toInt() : null;
    final currentPage =
        body is Map ? (body['currentPageNumber'] as num?)?.toInt() ?? requestedPage : requestedPage;
    final hasMore = totalPages != null
        ? currentPage + 1 < totalPages
        : items.length >= requestedSize;
    return MarketplacePage<T>(items: items, page: currentPage, hasMore: hasMore);
  }

  Future<MarketplacePage<LoadPostModel>> searchLoadsPage({
    String? originCity,
    String? destinationCity,
    double? originLat,
    double? originLng,
    double? radiusKm,
    String? cargoType,
    String? sortBy,
    String? sortDir,
    int page = 0,
    int size = 20,
    List<String> bodyTypes = const [],
    List<String> lengthCodes = const [],
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'size': size,
      if (bodyTypes.isNotEmpty) 'bodyTypes': bodyTypes.join(','),
      if (lengthCodes.isNotEmpty) 'lengthCodes': lengthCodes.join(','),
      if (originCity != null && originCity.trim().isNotEmpty) 'originCity': originCity.trim(),
      if (destinationCity != null && destinationCity.trim().isNotEmpty)
        'destinationCity': destinationCity.trim(),
      if (originLat != null && originLng != null) ...{
        'originLat': originLat,
        'originLng': originLng,
        'radiusKm': radiusKm ?? 200.0,
      },
      if (cargoType != null && cargoType.isNotEmpty) 'cargoType': cargoType,
      if (sortBy != null) 'sortBy': sortBy,
      if (sortDir != null) 'sortDir': sortDir,
    };
    try {
      final response = await _api.get(url: Urls.marketplaceLoads, queryParams: query);
      return _parsePage(response, LoadPostModel.fromJson, page, size);
    } on MarketplaceException {
      rethrow;
    } catch (e) {
      _recordError(e, 'searchLoadsPage');
      throw MarketplaceException(lastError ?? 'Could not load loads'.tr);
    }
  }

  Future<MarketplacePage<TruckPostModel>> searchTrucksPage({
    String? currentCity,
    String? routeTo,
    double? originLat,
    double? originLng,
    double? destinationLat,
    double? destinationLng,
    double? radiusKm,
    String? sortBy,
    String? sortDir,
    int page = 0,
    int size = 20,
  }) async {
    final hasRoute = (currentCity?.trim().isNotEmpty ?? false) ||
        (routeTo?.trim().isNotEmpty ?? false) ||
        originLat != null ||
        destinationLat != null;
    final query = <String, dynamic>{
      'page': page,
      'size': size,
      if (currentCity != null && currentCity.trim().isNotEmpty) 'currentCity': currentCity.trim(),
      if (routeTo != null && routeTo.trim().isNotEmpty) 'routeTo': routeTo.trim(),
      if (originLat != null) 'originLat': originLat,
      if (originLng != null) 'originLng': originLng,
      if (destinationLat != null) 'destinationLat': destinationLat,
      if (destinationLng != null) 'destinationLng': destinationLng,
      if (hasRoute) 'radiusKm': radiusKm ?? 200.0,
      if (sortBy != null) 'sortBy': sortBy,
      if (sortDir != null) 'sortDir': sortDir,
    };
    try {
      final response = await _api.get(url: Urls.marketplaceTrucks, queryParams: query);
      return _parsePage(response, TruckPostModel.fromJson, page, size);
    } on MarketplaceException {
      rethrow;
    } catch (e) {
      _recordError(e, 'searchTrucksPage');
      throw MarketplaceException(lastError ?? 'Could not load trucks'.tr);
    }
  }

  // ─── NEGOTIATION ───────────────────────────────────────────

  /// Every offer received on my own listings, in one request.
  Future<List<MarketplaceOfferModel>> getIncomingOffers() async {
    try {
      final response = await _api.get(url: Urls.marketplaceIncomingOffers);
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final raw = body is Map ? (body['dataList'] ?? body['data']) : body;
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(MarketplaceOfferModel.fromJson)
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getIncomingOffers');
      return [];
    }
  }

  /// Full negotiation history (bid + counters), oldest first.
  Future<List<MarketplaceOfferModel>> getOfferThread(int offerId) async {
    try {
      final response = await _api.get(url: Urls.marketplaceOfferThread(offerId));
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final raw = body is Map ? (body['dataList'] ?? body['data']) : body;
        if (raw is List) {
          return raw
              .whereType<Map<String, dynamic>>()
              .map(MarketplaceOfferModel.fromJson)
              .toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getOfferThread');
      return [];
    }
  }

  /// Accepts an offer. Returns the booking id the backend created, or null on failure.
  Future<int?> acceptOfferForBooking(int offerId) async {
    try {
      final response = await _api.post(url: Urls.marketplaceOfferAccept(offerId));
      if (!_isOk(response)) return null;
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      return data is Map ? (data['bookingId'] as num?)?.toInt() ?? -1 : -1;
    } catch (e) {
      _recordError(e, 'acceptOfferForBooking');
      return null;
    }
  }

  /// Transporter assigns their vehicle and driver to a booking (this also starts the trip).
  Future<MarketplaceBookingModel?> assignVehicleDriver(
    int bookingId, {
    required int vehicleId,
    required int driverId,
  }) async {
    try {
      final response = await _api.post(
        url: Urls.marketplaceBookingAssign(bookingId),
        data: {'vehicleId': vehicleId, 'driverId': driverId},
      );
      if (!_isOk(response)) return null;
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      return data is Map<String, dynamic> ? MarketplaceBookingModel.fromJson(data) : null;
    } catch (e) {
      _recordError(e, 'assignVehicleDriver');
      return null;
    }
  }

  /// Updates my load post (keyed by its listing id).
  Future<bool> updateLoadPost(int listingId, LoadPostModel load) async {
    try {
      final response = await _api.put(url: Urls.marketplaceLoadById(listingId), data: load.toJson());
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'updateLoadPost');
      return false;
    }
  }

  /// Updates my truck availability post (keyed by its listing id).
  Future<bool> updateTruckPost(int listingId, TruckPostModel truck) async {
    try {
      final response = await _api.put(url: Urls.marketplaceTruckById(listingId), data: truck.toJson());
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'updateTruckPost');
      return false;
    }
  }

  // ─── LISTING LIFECYCLE ─────────────────────────────────────

  /// Re-publishes an expired listing (or extends an active one) for another 72 hours.
  Future<bool> renewListing(int listingId, {required bool isLoad}) async {
    try {
      final response = await _api.post(
        url: isLoad ? Urls.marketplaceLoadRenew(listingId) : Urls.marketplaceTruckRenew(listingId),
      );
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'renewListing');
      return false;
    }
  }

  // ─── SAVED SEARCHES / ALERTS ───────────────────────────────

  Future<List<SavedSearchModel>> getSavedSearches() async {
    try {
      final response = await _api.get(url: Urls.marketplaceAlerts);
      if (_isOk(response) && response.data != null) {
        final body = response.data;
        final raw = body is Map ? (body['dataList'] ?? body['data']) : body;
        if (raw is List) {
          return raw.whereType<Map<String, dynamic>>().map(SavedSearchModel.fromJson).toList();
        }
      }
      return [];
    } catch (e) {
      _recordError(e, 'getSavedSearches');
      return [];
    }
  }

  Future<bool> saveSearch(SavedSearchModel search) async {
    try {
      final response = await _api.post(url: Urls.marketplaceAlerts, data: search.toJson());
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'saveSearch');
      return false;
    }
  }

  Future<bool> deleteSavedSearch(int id) async {
    try {
      final response = await _api.delete(url: Urls.marketplaceAlertById(id));
      return _isOk(response);
    } catch (e) {
      _recordError(e, 'deleteSavedSearch');
      return false;
    }
  }
}

/// One page of a marketplace feed.
class MarketplacePage<T> {
  final List<T> items;
  final int page;
  final bool hasMore;

  const MarketplacePage({required this.items, required this.page, required this.hasMore});
}

/// Thrown by the paged feed methods so callers can show the backend's message.
class MarketplaceException implements Exception {
  final String message;
  MarketplaceException(this.message);

  @override
  String toString() => message;
}

/// A saved marketplace search that also acts as a "notify me" alert.
class SavedSearchModel {
  final int? id;

  /// LOAD = alert me about new loads; TRUCK = alert me about new trucks.
  final String searchType;
  final String? originCity;
  final String? destinationCity;
  final CargoType? cargoType;
  final double? minCapacity;
  final double? maxPrice;

  const SavedSearchModel({
    this.id,
    required this.searchType,
    this.originCity,
    this.destinationCity,
    this.cargoType,
    this.minCapacity,
    this.maxPrice,
  });

  factory SavedSearchModel.fromJson(Map<String, dynamic> json) => SavedSearchModel(
        id: (json['id'] as num?)?.toInt(),
        searchType: json['searchType']?.toString() ?? 'LOAD',
        originCity: json['originCity']?.toString(),
        destinationCity: json['destinationCity']?.toString(),
        cargoType: json['cargoType'] != null ? CargoType.fromString(json['cargoType'].toString()) : null,
        minCapacity: (json['minCapacity'] as num?)?.toDouble(),
        maxPrice: (json['maxPrice'] as num?)?.toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'searchType': searchType,
        if (originCity != null && originCity!.isNotEmpty) 'originCity': originCity,
        if (destinationCity != null && destinationCity!.isNotEmpty) 'destinationCity': destinationCity,
        if (cargoType != null) 'cargoType': cargoType!.name,
        if (minCapacity != null) 'minCapacity': minCapacity,
        if (maxPrice != null) 'maxPrice': maxPrice,
      };

  String get label {
    final route = '${originCity ?? 'Anywhere'} → ${destinationCity ?? 'Anywhere'}';
    return searchType == 'TRUCK' ? 'Trucks: @route'.trParams({'route': '$route'}) : 'Loads: @route'.trParams({'route': '$route'});
  }
}
