import 'dart:developer';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:get/get.dart' show Trans;

/// Location suggestion item for city, state, country autocomplete with coordinates.
class LocationSuggestion {
  final String name;
  final String city;
  final String state;
  final String country;
  final String? postcode;

  /// Photon place type: city, state, country, locality, district, street, house…
  final String? type;

  /// Area / neighbourhood / suburb when Photon returns one.
  final String? locality;
  final double? latitude;
  final double? longitude;
  final String? _customDisplayName;

  const LocationSuggestion({
    String? name,
    required this.city,
    required this.state,
    required this.country,
    this.postcode,
    this.type,
    this.locality,
    this.latitude,
    this.longitude,
    String? displayName,
  }) : name = name ?? city,
       _customDisplayName = displayName;

  String get canonicalCity =>
      city.trim().isNotEmpty ? city.trim() : name.trim();

  String get displayName {
    if (_customDisplayName != null && _customDisplayName.trim().isNotEmpty) {
      return _customDisplayName;
    }
    final parts = <String>[];
    if (city.isNotEmpty) {
      parts.add(city);
    } else if (name.isNotEmpty) {
      parts.add(name);
    }
    if (state.isNotEmpty) parts.add(state);
    if (country.isNotEmpty) parts.add(country);
    return parts.join(', ');
  }

  String get cityStateDisplay {
    final c = canonicalCity;
    if (state.trim().isNotEmpty &&
        c.toLowerCase() != state.trim().toLowerCase()) {
      return '$c, ${state.trim()}';
    }
    return c;
  }

  factory LocationSuggestion.fromJson(Map<String, dynamic> json) {
    final p = json['properties'] as Map<String, dynamic>? ?? {};
    final geom = json['geometry'] as Map<String, dynamic>?;
    final coords = geom?['coordinates'] as List?;

    double? lon;
    double? lat;
    if (coords != null && coords.length >= 2) {
      lon = (coords[0] as num?)?.toDouble();
      lat = (coords[1] as num?)?.toDouble();
    }

    final name = p['name']?.toString() ?? '';
    final city =
        p['city']?.toString() ??
        p['town']?.toString() ??
        p['village']?.toString() ??
        p['county']?.toString() ??
        name;
    final state = p['state']?.toString() ?? p['region']?.toString() ?? '';
    final country = p['country']?.toString() ?? 'India';
    final postcode = p['postcode']?.toString();
    final type = p['type']?.toString();
    final locality = p['locality']?.toString() ??
        p['district']?.toString() ??
        p['suburb']?.toString();

    final fallback = (lat == null || lon == null)
        ? LocationService.resolveCityCoordinates(city.isNotEmpty ? city : name)
        : null;

    return LocationSuggestion(
      name: name,
      city: city,
      state: state,
      country: country,
      postcode: postcode,
      type: type,
      locality: locality,
      latitude: lat ?? fallback?.$1,
      longitude: lon ?? fallback?.$2,
    );
  }
}

/// Service to query location autocomplete API (Photon/OpenStreetMap) and compute route distances.
class LocationService {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 6),
      // Public map services ask apps to identify themselves; anonymous clients get blocked.
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'CargoSetu/1.0 (+https://github.com/umeshdecode/CargoSetu-Mobile)',
      },
    ),
  );

  static final Map<String, List<LocationSuggestion>> _searchCache = {};

  /// The HTTP client, exposed so tests can plug in a fake adapter.
  @visibleForTesting
  static Dio get httpClient => _dio;

  @visibleForTesting
  static void clearCache() => _searchCache.clear();

  static const Map<String, (double, double, String)> _knownIndianCities = {
    'mumbai': (19.0760, 72.8777, 'Maharashtra'),
    'navi mumbai': (19.0330, 73.0297, 'Maharashtra'),
    'thane': (19.2183, 72.9781, 'Maharashtra'),
    'bhiwandi': (19.2813, 73.0483, 'Maharashtra'),
    'pune': (18.5204, 73.8567, 'Maharashtra'),
    'nagpur': (21.1458, 79.0882, 'Maharashtra'),
    'nashik': (19.9975, 73.7898, 'Maharashtra'),
    'aurangabad': (19.8762, 75.3433, 'Maharashtra'),
    'solapur': (17.6599, 75.9064, 'Maharashtra'),
    'kolhapur': (16.7050, 74.2433, 'Maharashtra'),
    'delhi': (28.6139, 77.2090, 'Delhi'),
    'new delhi': (28.6139, 77.2090, 'Delhi'),
    'gurgaon': (28.4595, 77.0266, 'Haryana'),
    'gurugram': (28.4595, 77.0266, 'Haryana'),
    'noida': (28.5355, 77.3910, 'Uttar Pradesh'),
    'faridabad': (28.4089, 77.3178, 'Haryana'),
    'ghaziabad': (28.6692, 77.4538, 'Uttar Pradesh'),
    'ahmedabad': (23.0225, 72.5714, 'Gujarat'),
    'surat': (21.1702, 72.8311, 'Gujarat'),
    'vadodara': (22.3072, 73.1812, 'Gujarat'),
    'rajkot': (22.3039, 70.8022, 'Gujarat'),
    'vapi': (20.3893, 72.9106, 'Gujarat'),
    'bharuch': (21.7051, 72.9959, 'Gujarat'),
    'gandhidham': (23.0753, 70.1337, 'Gujarat'),
    'mundra': (22.8394, 69.7213, 'Gujarat'),
    'bengaluru': (12.9716, 77.5946, 'Karnataka'),
    'bangalore': (12.9716, 77.5946, 'Karnataka'),
    'mysuru': (12.2958, 76.6394, 'Karnataka'),
    'hubballi': (15.3647, 75.1240, 'Karnataka'),
    'mangaluru': (12.9141, 74.8560, 'Karnataka'),
    'hyderabad': (17.3850, 78.4867, 'Telangana'),
    'warangal': (17.9689, 79.5941, 'Telangana'),
    'chennai': (13.0827, 80.2707, 'Tamil Nadu'),
    'coimbatore': (11.0168, 76.9558, 'Tamil Nadu'),
    'madurai': (9.9252, 78.1198, 'Tamil Nadu'),
    'salem': (11.6643, 78.1460, 'Tamil Nadu'),
    'hosur': (12.7409, 77.8253, 'Tamil Nadu'),
    'kolkata': (22.5726, 88.3639, 'West Bengal'),
    'howrah': (22.5958, 88.2636, 'West Bengal'),
    'siliguri': (26.7271, 88.3953, 'West Bengal'),
    'jaipur': (26.9124, 75.7873, 'Rajasthan'),
    'udaipur': (24.5854, 73.7125, 'Rajasthan'),
    'jodhpur': (26.2389, 73.0243, 'Rajasthan'),
    'kota': (25.2138, 75.8648, 'Rajasthan'),
    'ajmer': (26.4499, 74.6399, 'Rajasthan'),
    'indore': (22.7196, 75.8577, 'Madhya Pradesh'),
    'bhopal': (23.2599, 77.4126, 'Madhya Pradesh'),
    'gwalior': (26.2183, 78.1828, 'Madhya Pradesh'),
    'jabalpur': (23.1815, 79.9864, 'Madhya Pradesh'),
    'lucknow': (26.8467, 80.9462, 'Uttar Pradesh'),
    'kanpur': (26.4499, 80.3319, 'Uttar Pradesh'),
    'agra': (27.1767, 78.0081, 'Uttar Pradesh'),
    'varanasi': (25.3176, 82.9739, 'Uttar Pradesh'),
    'prayagraj': (25.4358, 81.8463, 'Uttar Pradesh'),
    'meerut': (28.9845, 77.7064, 'Uttar Pradesh'),
    'chandigarh': (30.7333, 76.7794, 'Chandigarh'),
    'ludhiana': (30.9010, 75.8573, 'Punjab'),
    'amritsar': (31.6340, 74.8723, 'Punjab'),
    'jalandhar': (31.3260, 75.5762, 'Punjab'),
    'ambala': (30.3782, 76.7767, 'Haryana'),
    'panipat': (29.3909, 76.9635, 'Haryana'),
    'karnal': (29.6857, 76.9905, 'Haryana'),
    'hisar': (29.1492, 75.7217, 'Haryana'),
    'rohtak': (28.8955, 76.6066, 'Haryana'),
    'patna': (25.5941, 85.1376, 'Bihar'),
    'ranchi': (23.3441, 85.3096, 'Jharkhand'),
    'jamshedpur': (22.8046, 86.2029, 'Jharkhand'),
    'bhubaneswar': (20.2961, 85.8245, 'Odisha'),
    'cuttack': (20.4625, 85.8830, 'Odisha'),
    'raipur': (21.2514, 81.6296, 'Chhattisgarh'),
    'bilaspur': (22.0797, 82.1409, 'Chhattisgarh'),
    'visakhapatnam': (17.6868, 83.2185, 'Andhra Pradesh'),
    'vijayawada': (16.5062, 80.6480, 'Andhra Pradesh'),
    'guntur': (16.3067, 80.4365, 'Andhra Pradesh'),
    'nellore': (14.4426, 79.9865, 'Andhra Pradesh'),
    'tirupati': (13.6288, 79.4192, 'Andhra Pradesh'),
    'kochi': (9.9312, 76.2673, 'Kerala'),
    'thiruvananthapuram': (8.5241, 76.9366, 'Kerala'),
    'kozhikode': (11.2588, 75.7804, 'Kerala'),
    'guwahati': (26.1445, 91.7362, 'Assam'),
    'dehradun': (30.3165, 78.0322, 'Uttarakhand'),
    'haridwar': (29.9457, 78.1642, 'Uttarakhand'),
    'rudrapur': (28.9875, 79.4141, 'Uttarakhand'),
    'jammu': (32.7266, 74.8570, 'Jammu and Kashmir'),
    'srinagar': (34.0837, 74.7973, 'Jammu and Kashmir'),
    'goa': (15.2993, 74.1240, 'Goa'),
    'panaji': (15.4909, 73.8278, 'Goa'),
  };

  /// Resolve known city coordinates (lat, lng) if available.
  static (double, double)? resolveCityCoordinates(String? city) {
    if (city == null || city.trim().isEmpty) return null;
    final clean = city.trim().toLowerCase().split(',').first.trim();
    final exact = _knownIndianCities[clean];
    if (exact != null) return (exact.$1, exact.$2);
    for (final entry in _knownIndianCities.entries) {
      if (clean.contains(entry.key) || entry.key.contains(clean)) {
        return (entry.value.$1, entry.value.$2);
      }
    }
    return null;
  }

  /// Alias for [resolveCityCoordinates].
  static (double, double)? lookupCityCoordinates(String? city) =>
      resolveCityCoordinates(city);

  /// Offline fallback suggestions from built-in Indian cities.
  static List<LocationSuggestion> fallbackSuggestions(String query) {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return [];
    final results = <LocationSuggestion>[];
    for (final entry in _knownIndianCities.entries) {
      if (entry.key.contains(q) || entry.value.$3.toLowerCase().contains(q)) {
        final displayCity = entry.key
            .split(' ')
            .map(
              (w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}',
            )
            .join(' ');
        results.add(
          LocationSuggestion(
            name: displayCity,
            city: displayCity,
            state: entry.value.$3,
            country: 'India',
            latitude: entry.value.$1,
            longitude: entry.value.$2,
          ),
        );
        if (results.length >= 8) break;
      }
    }
    return results;
  }

  static final Map<String, String?> _reverseCache = {};

  /// A readable place for a point ("Pithampur, Dhar, Madhya Pradesh"), from Photon reverse geocoding.
  /// Cached to about 100 m. Null when it can't be found.
  static Future<String?> reverseAddress(double lat, double lng) async {
    final key = '${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}';
    if (_reverseCache.containsKey(key)) return _reverseCache[key];
    try {
      final response = await _dio.get(
        'https://photon.komoot.io/reverse',
        queryParameters: {'lat': lat, 'lon': lng, 'limit': 1},
      );
      final features = (response.data is Map ? response.data['features'] : null) as List? ?? [];
      String? text;
      if (features.isNotEmpty) {
        final p = (features.first as Map)['properties'] as Map? ?? {};
        final parts = <String>[];
        for (final k in ['name', 'locality', 'district', 'city', 'county', 'state']) {
          final v = p[k]?.toString();
          if (v != null && v.isNotEmpty && !parts.contains(v)) parts.add(v);
        }
        text = parts.take(4).join(', ');
        if (text.isEmpty) text = null;
      }
      _reverseCache[key] = text;
      return text;
    } catch (e) {
      log('⚠️ Reverse geocoding error: $e');
      return null;
    }
  }

  /// Search locations/cities matching [query] with in-memory caching and fallback.
  static Future<List<LocationSuggestion>> searchLocations(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    final cacheKey = trimmed.toLowerCase();
    if (_searchCache.containsKey(cacheKey)) {
      return _searchCache[cacheKey]!;
    }

    try {
      final response = await _dio.get(
        'https://photon.komoot.io/api/',
        queryParameters: {'q': trimmed, 'limit': 8},
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        final features = data['features'] as List? ?? [];

        final parsed = features
            .map((f) => LocationSuggestion.fromJson(f as Map<String, dynamic>))
            .where(
              (item) =>
                  item.city.isNotEmpty ||
                  item.name.isNotEmpty ||
                  item.state.isNotEmpty,
            )
            .toList();

        if (parsed.isNotEmpty) {
          _searchCache[cacheKey] = parsed;
          return parsed;
        }
      }
      final fallback = fallbackSuggestions(trimmed);
      if (fallback.isNotEmpty) {
        _searchCache[cacheKey] = fallback;
      }
      return fallback;
    } catch (e) {
      log('⚠️ Location autocomplete error: $e');
      return fallbackSuggestions(trimmed);
    }
  }

  /// Searches one kind of place (city, state, country or area) on the same Photon API.
  /// [near] narrows area searches to a city, e.g. "Malviya Nagar" near "Jaipur".
  static Future<List<LocationSuggestion>> searchPlaces(
    String query, {
    PlaceKind kind = PlaceKind.city,
    String? near,
  }) async {
    lastSearchFailed = false;
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];
    final nearCity = (near ?? '').trim();
    final cacheKey = '${kind.name}:${trimmed.toLowerCase()}|${nearCity.toLowerCase()}';
    final cached = _searchCache[cacheKey];
    if (cached != null) return cached;

    // A 6-digit Indian PIN code: India Post lists every post office (locality) under it.
    if (kind == PlaceKind.area && RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      final byPin = await _indiaPostSearch('pincode/$trimmed');
      if (byPin != null) {
        final out = _dedupe(byPin, kind);
        if (out.isNotEmpty) _searchCache[cacheKey] = out;
        return out;
      }
      lastSearchFailed = true;
      return const [];
    }

    final photon = await _photonSearch(trimmed, kind, nearCity);
    var parsed = photon ?? <LocationSuggestion>[];

    if (kind == PlaceKind.area) {
      // Put places in the chosen city first.
      if (nearCity.isNotEmpty) parsed = _nearFirst(parsed, nearCity);
      // OpenStreetMap misses many Indian colonies and sectors; India Post post-office
      // names fill the gap.
      if (parsed.length < 3 && trimmed.length >= 3) {
        final post = await _indiaPostSearch('postoffice/${Uri.encodeComponent(trimmed)}');
        if (post != null) {
          final local = nearCity.isEmpty ? post : _nearFirst(post, nearCity);
          parsed = [...parsed, ...local];
        } else if (photon == null) {
          lastSearchFailed = true;
        }
      }
    } else if (photon == null) {
      lastSearchFailed = kind != PlaceKind.city;
    }

    parsed = _dedupe(parsed, kind);
    if (parsed.isEmpty && kind == PlaceKind.city) parsed = fallbackSuggestions(trimmed);
    if (!lastSearchFailed && parsed.isNotEmpty) _searchCache[cacheKey] = parsed;
    return parsed;
  }

  /// True when the last [searchPlaces] call could not reach any place service, so the
  /// field can say "could not search" instead of "no match".
  static bool lastSearchFailed = false;

  /// Photon (OpenStreetMap) search; null when the request failed.
  static Future<List<LocationSuggestion>?> _photonSearch(String q, PlaceKind kind, String nearCity) async {
    final bias = kind == PlaceKind.area && nearCity.isNotEmpty ? resolveCityCoordinates(nearCity) : null;
    // Without coordinates for the city, add its name to the text so results stay local.
    final text = (kind == PlaceKind.area && nearCity.isNotEmpty && bias == null) ? '$q, $nearCity' : q;
    try {
      final response = await _dio.get(
        'https://photon.komoot.io/api/',
        queryParameters: {
          'q': text,
          'limit': 15,
          'lang': 'en',
          'layer': kind.layers,
          if (bias != null) ...{'lat': bias.$1, 'lon': bias.$2, 'zoom': 11},
        },
        // Photon wants repeated "layer=a&layer=b". The "layer[]=" form is rejected
        // with HTTP 400 ("unknown query parameter"), which made every search empty.
        options: Options(listFormat: ListFormat.multi),
      );
      final features = (response.data?['features'] as List?) ?? const [];
      var parsed = features
          .map((f) => LocationSuggestion.fromJson(f as Map<String, dynamic>))
          .toList();
      final typed = parsed.where((p) => p.type == null || kind.layers.contains(p.type)).toList();
      if (typed.isNotEmpty) parsed = typed;
      return parsed;
    } catch (e) {
      log('Photon search error ($kind): $e');
      return null;
    }
  }

  /// India Post directory (api.postalpincode.in), path `pincode/PIN` or
  /// `postoffice/NAME`. Null when the request failed.
  static Future<List<LocationSuggestion>?> _indiaPostSearch(String path) async {
    try {
      final response = await _dio.get('https://api.postalpincode.in/$path');
      final data = response.data;
      final first = data is List && data.isNotEmpty ? data.first : null;
      final offices = first is Map ? first['PostOffice'] : null;
      if (offices is! List) return const [];
      return offices.whereType<Map>().map((o) {
        final name = (o['Name'] ?? '').toString().trim();
        final district = (o['District'] ?? '').toString().trim();
        final block = (o['Block'] ?? '').toString().trim();
        final city = district.isNotEmpty ? district : block;
        final coords = resolveCityCoordinates(city);
        return LocationSuggestion(
          name: name,
          city: city,
          state: (o['State'] ?? '').toString().trim(),
          country: (o['Country'] ?? 'India').toString().trim(),
          postcode: (o['Pincode'] ?? '').toString().trim(),
          type: 'locality',
          locality: block.isNotEmpty && block != 'NA' && block != city ? block : null,
          latitude: coords?.$1,
          longitude: coords?.$2,
        );
      }).where((s) => s.name.isNotEmpty).toList();
    } catch (e) {
      log('India Post search error: $e');
      return null;
    }
  }

  /// Moves places whose city, district or state mentions [nearCity] to the front.
  static List<LocationSuggestion> _nearFirst(List<LocationSuggestion> items, String nearCity) {
    final c = nearCity.toLowerCase().split(',').first.trim();
    bool isNear(LocationSuggestion s) => [s.city, s.locality ?? '', s.name]
        .any((v) => v.toLowerCase().contains(c) || (v.isNotEmpty && c.contains(v.toLowerCase())));
    return [...items.where(isNear), ...items.where((s) => !isNear(s))];
  }

  static List<LocationSuggestion> _dedupe(List<LocationSuggestion> items, PlaceKind kind) {
    final seen = <String>{};
    final out = <LocationSuggestion>[];
    for (final i in items) {
      final city = kind == PlaceKind.area ? i.city.toLowerCase() : '';
      final key = '${kind.titleOf(i).toLowerCase()}|$city|${i.state.toLowerCase()}|${i.country.toLowerCase()}';
      if (kind.titleOf(i).isEmpty || !seen.add(key)) continue;
      out.add(i);
      if (out.length >= (kind == PlaceKind.area ? 10 : 8)) break;
    }
    return out;
  }

  /// Compute straight-line Haversine distance in kilometres between two points.
  static double? calculateDistanceKm(
    double? lat1,
    double? lng1,
    double? lat2,
    double? lng2,
  ) {
    if (lat1 == null || lng1 == null || lat2 == null || lng2 == null) {
      return null;
    }
    const double earthRadiusKm = 6371.0088;
    final dLat = _toRadians(lat2 - lat1);
    final dLng = _toRadians(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(math.max(0.0, 1.0 - a)));
    return ((earthRadiusKm * c) * 10).round() / 10.0;
  }

  /// Estimate distance in km using explicit coordinates or fallback city lookup.
  static double? estimateCityDistanceKm({
    double? originLat,
    double? originLng,
    String? originCity,
    double? destLat,
    double? destLng,
    String? destCity,
  }) {
    double? oLat = originLat;
    double? oLng = originLng;
    if (oLat == null || oLng == null) {
      final resolved = resolveCityCoordinates(originCity);
      if (resolved != null) {
        oLat = resolved.$1;
        oLng = resolved.$2;
      }
    }

    double? dLat = destLat;
    double? dLng = destLng;
    if (dLat == null || dLng == null) {
      final resolved = resolveCityCoordinates(destCity);
      if (resolved != null) {
        dLat = resolved.$1;
        dLng = resolved.$2;
      }
    }

    return calculateDistanceKm(oLat, oLng, dLat, dLng);
  }

  /// Format distance in km for user-facing display.
  static String formatDistanceKm(double km, {bool includeMethodLabel = false}) {
    final rounded = km.round();
    if (includeMethodLabel) {
      return 'Approx. @rounded km (straight-line distance)'.trParams({'rounded': '$rounded'});
    }
    return 'Approx. @rounded km'.trParams({'rounded': '$rounded'});
  }

  static double _toRadians(double deg) => deg * (math.pi / 180.0);
}

/// What a location search looks for. [layers] are Photon layer names.
enum PlaceKind {
  city(['city', 'county', 'district']),
  state(['state']),
  country(['country']),
  area(['locality', 'district', 'street', 'house', 'other']);

  final List<String> layers;
  const PlaceKind(this.layers);

  /// The text put in the field when a suggestion is picked.
  String titleOf(LocationSuggestion s) {
    switch (this) {
      case PlaceKind.city:
        return s.canonicalCity;
      case PlaceKind.state:
        return s.state.isNotEmpty ? s.state : s.name;
      case PlaceKind.country:
        return s.name.isNotEmpty ? s.name : s.country;
      case PlaceKind.area:
        return s.name.isNotEmpty ? s.name : (s.locality ?? '');
    }
  }

  /// Second line under a suggestion.
  String subtitleOf(LocationSuggestion s) {
    final parts = <String>[];
    switch (this) {
      case PlaceKind.city:
        if (s.state.isNotEmpty) parts.add(s.state);
        if (s.country.isNotEmpty) parts.add(s.country);
      case PlaceKind.state:
        if (s.country.isNotEmpty) parts.add(s.country);
      case PlaceKind.country:
        break;
      case PlaceKind.area:
        if ((s.locality ?? '').isNotEmpty && s.locality != s.name) parts.add(s.locality!);
        if (s.city.isNotEmpty && s.city != s.name) parts.add(s.city);
        if (s.state.isNotEmpty) parts.add(s.state);
        if ((s.postcode ?? '').isNotEmpty) parts.add(s.postcode!);
    }
    return parts.join(', ');
  }
}
