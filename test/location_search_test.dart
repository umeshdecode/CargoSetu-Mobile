import 'dart:convert';
import 'dart:typed_data';

import 'package:cargo_setu/services/location_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers like Photon / India Post and records the requested URLs.
class _FakeAdapter implements HttpClientAdapter {
  final requests = <Uri>[];
  Object Function(Uri uri) respond;
  _FakeAdapter(this.respond);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? _, Future<void>? _) async {
    final uri = options.uri;
    requests.add(uri);
    // Photon rejects unknown parameters such as "layer[]".
    if (uri.host == 'photon.komoot.io' && uri.queryParametersAll.keys.any((k) => k.contains('['))) {
      return ResponseBody.fromString('{"message":"unknown query parameter"}', 400,
          headers: {Headers.contentTypeHeader: ['application/json']});
    }
    final body = respond(uri);
    if (body is Exception) throw body;
    return ResponseBody.fromString(jsonEncode(body), 200,
        headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _photonPlace(String name, String city, String state, {String type = 'locality'}) => {
      'type': 'Feature',
      'geometry': {'type': 'Point', 'coordinates': [77.2, 28.5]},
      'properties': {'name': name, 'city': city, 'state': state, 'country': 'India', 'type': type},
    };

void main() {
  late _FakeAdapter adapter;

  setUp(() {
    LocationService.clearCache();
  });

  void use(Object Function(Uri) respond) {
    adapter = _FakeAdapter(respond);
    LocationService.httpClient.httpClientAdapter = adapter;
  }

  test('area search sends repeated layer params and returns Photon areas, chosen city first', () async {
    use((uri) => {
          'features': [
            _photonPlace('Malviya Nagar', 'Delhi', 'Delhi'),
            _photonPlace('Malviya Nagar', 'Jaipur', 'Rajasthan'),
            _photonPlace('Malviya Nagar Road', 'Jaipur', 'Rajasthan', type: 'street'),
          ],
        });
    final res = await LocationService.searchPlaces('Malviya', kind: PlaceKind.area, near: 'Jaipur');
    final photon = adapter.requests.first;
    expect(photon.queryParametersAll['layer'], containsAll(['locality', 'district']));
    expect(photon.queryParameters.containsKey('layer[]'), isFalse);
    expect(photon.queryParameters['lat'], isNotNull, reason: 'biased to the known city');
    expect(res.first.city, 'Jaipur');
    expect(res.map((r) => r.city), contains('Delhi'));
    expect(LocationService.lastSearchFailed, isFalse);
  });

  test('a PIN code lists its post offices from India Post', () async {
    use((uri) => [
          {
            'Status': 'Success',
            'PostOffice': [
              {'Name': 'Andheri East', 'District': 'Mumbai', 'State': 'Maharashtra', 'Country': 'India', 'Pincode': '400069'},
              {'Name': 'Chakala MIDC', 'District': 'Mumbai', 'State': 'Maharashtra', 'Country': 'India', 'Pincode': '400069'},
            ],
          }
        ]);
    final res = await LocationService.searchPlaces('400069', kind: PlaceKind.area);
    expect(adapter.requests.single.toString(), 'https://api.postalpincode.in/pincode/400069');
    expect(res.map((r) => r.name), ['Andheri East', 'Chakala MIDC']);
    expect(res.first.postcode, '400069');
  });

  test('when OpenStreetMap has nothing, India Post names fill in', () async {
    use((uri) => uri.host == 'photon.komoot.io'
        ? {'features': []}
        : [
            {
              'Status': 'Success',
              'PostOffice': [
                {'Name': 'Sector 15 Noida', 'District': 'Gautam Buddha Nagar', 'State': 'Uttar Pradesh', 'Pincode': '201301'},
              ],
            }
          ]);
    final res = await LocationService.searchPlaces('Sector 15', kind: PlaceKind.area, near: 'Noida');
    expect(res.single.name, 'Sector 15 Noida');
  });

  test('network failure is reported as failed, not as no match', () async {
    use((uri) => DioException(requestOptions: RequestOptions(path: uri.toString())));
    final res = await LocationService.searchPlaces('Anything', kind: PlaceKind.area);
    expect(res, isEmpty);
    expect(LocationService.lastSearchFailed, isTrue);
  });
}
