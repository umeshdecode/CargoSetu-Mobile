import 'dart:convert';
import 'dart:typed_data';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/constant.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';

String _jwt(Duration fromNow) {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final exp = DateTime.now().add(fromNow).millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'HS256'})}.${b64({'sub': '1', 'exp': exp})}.sig';
}

/// Fake server: counts refresh calls and answers API calls by the token they carry.
class _FakeServer implements HttpClientAdapter {
  int refreshCalls = 0;
  int apiCalls = 0;
  String validToken = 'new-token';
  int refreshStatus = 200;
  String? refreshBody;

  ResponseBody _json(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: ['application/json']});

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (o.path.contains('/refreshtoken')) {
      refreshCalls++;
      if (refreshBody != null) {
        return ResponseBody.fromString(refreshBody!, refreshStatus,
            headers: {Headers.contentTypeHeader: ['application/json']});
      }
      return refreshStatus == 200
          ? _json(200, {'accessToken': validToken})
          : _json(refreshStatus, {'errorCode': 'REFRESH_FAILED'});
    }
    apiCalls++;
    final auth = o.headers['Authorization']?.toString();
    if (auth == 'Bearer $validToken') return _json(200, {'ok': true});
    return _json(401, {'errorCode': 'TOKEN_EXPIRED'});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeServer server;
  late GetStorage storage;

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (call) async => '/tmp/gs_refresh');
    await GetStorage.init();
    storage = GetStorage();
  });

  setUp(() {
    server = _FakeServer();
    ApiRequest().testAdapter = server;
    storage.write(Constant.token, 'old-token');
  });

  test('reads JWT expiry', () {
    expect(ApiRequest.expiresWithin(_jwt(const Duration(minutes: -1)), Duration.zero), isTrue);
    expect(ApiRequest.expiresWithin(_jwt(const Duration(hours: 1)), const Duration(seconds: 30)), isFalse);
    expect(ApiRequest.expiresWithin('not-a-jwt', Duration.zero), isFalse);
  });

  test('parallel 401s share one refresh and each request is replayed once', () async {
    final results = await Future.wait([
      for (var i = 0; i < 5; i++) ApiRequest().get(url: 'http://api.test/customers/$i'),
    ]);
    expect(results.every((r) => r.statusCode == 200), isTrue);
    expect(server.refreshCalls, 1);
    expect(storage.read(Constant.token), 'new-token');
  });

  test('refused refresh ends the session without loops', () async {
    server.refreshStatus = 401;
    await expectLater(ApiRequest().get(url: 'http://api.test/customers'), throwsA(isA<DioException>()));
    expect(server.refreshCalls, 1);
    expect(storage.read(Constant.token), isNull);

    // With no session, further calls never reach the server.
    final before = server.apiCalls;
    Object? err;
    try {
      await ApiRequest().get(url: 'http://api.test/customers');
    } catch (e) {
      err = e;
    }
    expect(ApiRequest.isSessionEnded(err), isTrue);
    expect(server.apiCalls, before);
  });

  test('plain-text refresh error no longer crashes; it logs out', () async {
    server.refreshStatus = 401;
    server.refreshBody = 'Invalid Refresh Request';
    await expectLater(ApiRequest().get(url: 'http://api.test/customers'), throwsA(isA<DioException>()));
    expect(storage.read(Constant.token), isNull);
  });

  test('server down during refresh keeps the session', () async {
    server.refreshStatus = 503;
    await expectLater(ApiRequest().get(url: 'http://api.test/customers'), throwsA(isA<DioException>()));
    expect(storage.read(Constant.token), 'old-token');
  });

  test('403 permission refusal does not refresh', () async {
    server.validToken = 'old-token';
    final adapter = _Forbidden();
    ApiRequest().testAdapter = adapter;
    await expectLater(ApiRequest().get(url: 'http://api.test/admin'), throwsA(isA<DioException>()));
    expect(adapter.refreshCalls, 0);
    expect(storage.read(Constant.token), 'old-token');
  });
}

class _Forbidden implements HttpClientAdapter {
  int refreshCalls = 0;
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    if (o.path.contains('/refreshtoken')) refreshCalls++;
    return ResponseBody.fromString(jsonEncode({'errorCode': 'ACCESS_DENIED'}), 403,
        headers: {Headers.contentTypeHeader: ['application/json']});
  }

  @override
  void close({bool force = false}) {}
}
