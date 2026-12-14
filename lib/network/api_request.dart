import 'package:cargo_setu/l10n/language_service.dart';
import 'dart:convert';
import 'dart:developer';

import 'package:cargo_setu/routes/app_routes.dart';
import 'package:cargo_setu/services/session_service.dart';
import 'package:cargo_setu/util/constant.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart' hide FormData, MultipartFile, Response;
import 'package:get_storage/get_storage.dart';

/// Central API client with auto-auth and token refresh.
///
/// All authenticated requests automatically attach the Bearer token
/// from GetStorage. An expired token is refreshed once (single flight,
/// shared by every request that needs it) and the request replayed once.
/// If the refresh is refused (refresh window over, account disabled), the
/// session is cleared and the user is sent to the login screen.
class ApiRequest {
  static final ApiRequest _instance = ApiRequest._internal();
  factory ApiRequest() => _instance;

  late final Dio _dio;
  late final Dio _refreshDio;
  final GetStorage _storage = GetStorage();

  /// User-friendly error message formatter specifically for document and PDF generation/download operations.
  /// Prevents any internal technical details or stacktraces from being shown to users.
  static String formatDocumentErrorMessage(dynamic error, {String docTitle = 'Document'}) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return '$docTitle is taking longer than usual to generate. Document not generated yet, please try again after some time.';
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.connectionError:
          return 'Unable to reach server. Please check your internet connection and try again.'.tr;
        case DioExceptionType.badResponse:
          final extracted = _extractBackendMessage(error.response?.data);
          if (extracted != null) return extracted;
          return '$docTitle could not be generated. Please try again after some time.';
        case DioExceptionType.cancel:
          return '$docTitle request was cancelled.';
        default:
          return '$docTitle could not be generated. Please try again after some time.';
      }
    }
    return '$docTitle not generated. Please try again after some time.';
  }

  /// A backend message that is fit to show a user: not a stack trace, exception or bare HTTP reason.
  static String? _userFacing(String? msg) {
    if (msg == null) return null;
    final m = msg.trim();
    if (m.isEmpty || m.length > 200) return null;
    final lower = m.toLowerCase();
    const technical = ['exception', 'internal server error', 'bad request', 'not found', 'forbidden',
      'unauthorized', 'stacktrace', 'null', 'sql', 'jdbc', 'hibernate', 'spel', 'error:', ' at com.', 'failed to'];
    if (technical.any(lower.contains) && !lower.contains('please')) return null;
    if (m.startsWith('<') || m.startsWith('{') || m.startsWith('%PDF')) return null;
    return m;
  }

  static String? _extractBackendMessage(dynamic data) => _userFacing(_rawBackendMessage(data));

  static String? _rawBackendMessage(dynamic data) {
    // PDF downloads ask for bytes, so an error body arrives as bytes too.
    if (data is List<int>) {
      try {
        data = utf8.decode(data, allowMalformed: true);
      } catch (_) {
        return null;
      }
    }
    if (data is Map) {
      final msg = data['responseMessage'] ??
          data['responseMessege'] ??
          data['message'] ??
          data['error'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString().trim();
      }
    } else if (data is String && data.trim().isNotEmpty) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) {
            final msg = decoded['responseMessage'] ??
                decoded['responseMessege'] ??
                decoded['message'] ??
                decoded['error'];
            if (msg != null && msg.toString().trim().isNotEmpty) {
              return msg.toString().trim();
            }
          }
        } catch (_) {}
      }
      if (!trimmed.startsWith('<')) {
        return trimmed;
      }
    }
    return null;
  }

  /// Plain words for an HTTP status, never the bare code.
  static String friendlyStatusMessage(int? status) {
    if (status == null) return 'We could not understand the server reply. Please try again.'.tr;
    if (status == 401) return 'Your session has ended. Please log in again.'.tr;
    if (status == 403) return 'You do not have permission to do this. Ask your company admin.'.tr;
    if (status == 404) return 'We could not find this. It may have been deleted.'.tr;
    if (status == 409 || status == 422 || status == 400) return 'Some details need a fix. Please check and try again.'.tr;
    if (status == 413) return 'This file is too large. Please choose a smaller one.'.tr;
    if (status == 429) return 'Too many requests right now. Please wait a moment and try again.'.tr;
    if (status >= 500) return 'Something went wrong on our side. Please try again in a minute.'.tr;
    return 'Something went wrong. Please try again.'.tr;
  }

  /// User-friendly error message formatter that prevents raw stacktraces from being shown to users.
  static String formatErrorMessage(dynamic error, {String defaultMessage = 'Something went wrong, please try again later.'}) {
    if (isSessionEnded(error)) return 'Your session has ended. Please log in again.'.tr;
    if (error is DioException) {
      final extracted = _extractBackendMessage(error.response?.data);
      if (extracted != null) {
        return extracted;
      }

      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          return 'Connection timed out. Please check your internet connection.'.tr;
        case DioExceptionType.sendTimeout:
          return 'Request timed out while sending data. Please try again.'.tr;
        case DioExceptionType.receiveTimeout:
          return 'Server took longer than expected to respond. Please try again after some time.'.tr;
        case DioExceptionType.badResponse:
          return friendlyStatusMessage(error.response?.statusCode);
        case DioExceptionType.connectionError:
          return 'Unable to reach the server. Please check your network connection.'.tr;
        case DioExceptionType.cancel:
          return 'Request was cancelled.'.tr;
        default:
          final innerError = error.error;
          if (innerError is FormatException) {
            if (innerError.source is String) {
              final src = (innerError.source as String).trim();
              if (src.isNotEmpty && !src.startsWith('<')) {
                return src;
              }
            }
            final lines = innerError.toString().split('\n');
            if (lines.length >= 2) {
              final candidate = lines[1].trim();
              if (candidate.isNotEmpty && !candidate.startsWith('^') && !candidate.startsWith('<')) {
                return candidate;
              }
            }
          }
          final msg = error.message;
          if (msg != null &&
              msg.isNotEmpty &&
              !msg.contains('DioException') &&
              !msg.contains('RequestOptions') &&
              !msg.contains('Exception') &&
              !msg.contains('timed out')) {
            return msg;
          }
          return defaultMessage.tr;
      }
    }
    if (error is FormatException && error.source is String) {
      final src = (error.source as String).trim();
      if (src.isNotEmpty && !src.startsWith('<')) {
        return src;
      }
    }
    if (error is String && error.isNotEmpty && !error.contains('Exception')) {
      return error;
    }
    return defaultMessage.tr;
  }

  ApiRequest._internal() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 90),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json, text/plain, */*",
        },
      ),
    );

    // Dedicated clean Dio instance for token refresh to avoid interceptor recursion
    _refreshDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json, text/plain, */*",
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _onRequest,
        onError: _onError,
      ),
    );
  }

  /// The one refresh in flight. Every request that finds the token expired while a
  /// refresh is running waits on this instead of starting its own (single flight).
  Future<String?>? _refreshInFlight;

  /// Set while the redirect to login is pending, so a burst of failing requests navigates once.
  bool _loggingOut = false;

  static const _retriedKey = '_cs_retried_after_refresh';

  /// Attach Bearer token to all non-public requests.
  ///
  /// If the stored token is already expired (or about to be), refresh it first so the
  /// request does not go out only to fail. With no session at all, an authenticated call
  /// is dropped here instead of hitting the server and failing in the background.
  Future<void> _onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!options.path.startsWith('http://') && !options.path.startsWith('https://')) {
      options.path = 'http://${options.path}';
    }
    final url = options.uri.toString();
    // The server answers option labels and messages in this language.
    options.headers['Accept-Language'] = LanguageService.headerValueFrom(_storage.read(LanguageService.storageKey));
    final isPublicEndpoint = _isPublicUrl(url);
    if (isPublicEndpoint || options.headers.containsKey('Authorization')) {
      handler.next(options);
      return;
    }

    String? token = _storage.read(Constant.token)?.toString();
    if (token == null || token.isEmpty) {
      if (_isLogoutUrl(url)) {
        handler.next(options);
        return;
      }
      handler.reject(_sessionEndedError(options));
      return;
    }

    if (expiresWithin(token, const Duration(seconds: 30)) && !_isLogoutUrl(url)) {
      token = await _refreshSingleFlight();
      if (token == null) {
        handler.reject(_sessionEndedError(options));
        return;
      }
    }

    options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  bool _isLogoutUrl(String url) => url.contains('/auth/logout');

  /// Tests only: answer every request (API and refresh) from [adapter].
  @visibleForTesting
  set testAdapter(HttpClientAdapter adapter) {
    _dio.httpClientAdapter = adapter;
    _refreshDio.httpClientAdapter = adapter;
  }

  /// True when the JWT's `exp` claim is within [margin] of now (or unreadable as a JWT).
  @visibleForTesting
  static bool expiresWithin(String token, Duration margin) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return false;
      final expiry = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
      return DateTime.now().add(margin).isAfter(expiry);
    } catch (_) {
      return false;
    }
  }

  /// A quiet error for a request that cannot run because the session has ended. The app is
  /// already on its way to the login screen, so screens should not show it as a failure.
  DioException _sessionEndedError(RequestOptions options) => DioException(
        requestOptions: options,
        type: DioExceptionType.cancel,
        error: const SessionExpiredException(),
        message: 'Your session has ended. Please log in again.'.tr,
      );

  /// True when [error] only means "the session ended and the app is going to login".
  static bool isSessionEnded(Object? error) =>
      error is DioException && error.error is SessionExpiredException;

  /// A 403 whose body is one of our own GenericDataDTO responses is a business-rule refusal
  /// ("you cannot bid on your own listing"), not an expired session. Refreshing the token and
  /// retrying would fail the same way.
  static bool _isBusinessRefusal(DioException err) {
    if (err.response?.statusCode != 403) return false;
    final data = err.response?.data;
    if (data is! Map) return false;
    return data.containsKey('responseMessege') || data['errorCode'] == 'ACCESS_DENIED';
  }

  /// Does this error mean the access token is no longer accepted?
  ///
  /// The backend answers an expired token with 401. Older backends answered 403 with no
  /// body of ours, so a 403 that is not a permission/business refusal counts too.
  static bool _isAuthFailure(DioException err) {
    final status = err.response?.statusCode;
    if (status == 401) return true;
    if (status == 403) return !_isBusinessRefusal(err);
    return false;
  }

  /// On an expired token: refresh once (shared by every failing request), replay the
  /// request once with the new token, and if the refresh is refused, end the session and
  /// go to login. Never loops: a replayed request that fails again is passed to the caller.
  Future<void> _onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final opts = err.requestOptions;
    final url = opts.uri.toString();
    if (!_isAuthFailure(err) ||
        _isPublicUrl(url) ||
        _isLogoutUrl(url) ||
        opts.extra[_retriedKey] == true) {
      handler.next(err);
      return;
    }

    final failedToken = _bearerOf(opts);
    final currentToken = _storage.read(Constant.token)?.toString();
    String? newToken;
    if (currentToken != null && currentToken.isNotEmpty && currentToken != failedToken) {
      // Another request already refreshed while this one was in flight.
      newToken = currentToken;
    } else {
      newToken = await _refreshSingleFlight();
    }

    if (newToken == null) {
      handler.next(_storage.read(Constant.token) == null ? _sessionEndedError(opts) : err);
      return;
    }

    try {
      opts.headers['Authorization'] = 'Bearer $newToken';
      opts.extra[_retriedKey] = true;
      final retryResponse = await _dio.fetch(opts);
      handler.resolve(retryResponse);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  static String? _bearerOf(RequestOptions opts) {
    final h = opts.headers['Authorization']?.toString();
    if (h == null || !h.startsWith('Bearer ')) return null;
    return h.substring(7);
  }

  /// Runs at most one refresh at a time; concurrent callers share its result.
  /// Returns the new access token, or null if there is none (session then ended, or the
  /// server could not be reached).
  Future<String?> _refreshSingleFlight() {
    final running = _refreshInFlight;
    if (running != null) return running;
    final future = _doRefresh().then((data) => data?['accessToken']?.toString());
    _refreshInFlight = future;
    future.whenComplete(() => _refreshInFlight = null);
    return future;
  }

  /// Calls the refresh endpoint. On success stores and returns the token response map.
  /// If the server refuses (any 4xx, or a reply that is not a token), the refresh token
  /// is no longer valid: the session is cleared and the user sent to login. A network
  /// error or 5xx leaves the session alone, so being offline does not log anyone out.
  Future<Map<String, dynamic>?> _doRefresh() async {
    final oldToken = _storage.read(Constant.token)?.toString();
    if (oldToken == null || oldToken.isEmpty) {
      _forceLogout();
      return null;
    }

    Response<String> response;
    try {
      response = await _refreshDio.get<String>(
        Urls.refreshToken,
        options: Options(
          headers: {'Authorization': 'Bearer $oldToken'},
          // Read the body as text and judge it ourselves: a plain-text error body used to
          // throw FormatException here, which hid the 401 and left the user stuck.
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      log('⚠️ Token refresh could not reach the server: ${e.type}');
      return null;
    }

    final status = response.statusCode ?? 0;
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(response.data ?? '');
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}

    final newToken = data?['accessToken']?.toString();
    if (status == 200 && newToken != null && newToken.isNotEmpty) {
      _storage.write(Constant.token, newToken);
      log('🔄 Token refreshed');
      return data;
    }

    if (status >= 500) {
      log('⚠️ Token refresh failed with server error $status; keeping session');
      return null;
    }

    log('❌ Token refresh refused (status $status); ending session');
    _forceLogout();
    return null;
  }

  /// Direct token refresh method callable from services / controllers.
  /// Returns the new token response map, or null if refresh failed.
  Future<Map<String, dynamic>?> refreshToken() async {
    final running = _refreshInFlight;
    if (running != null) {
      await running;
    }
    return _doRefresh();
  }

  /// Force logout: delegate to SessionService.clearSession() — the single
  /// source of truth for ending a session — then redirect to login.
  ///
  /// This used to clear storage directly here instead of going through
  /// SessionService, which meant a token-expiry logout never unregistered
  /// the device's push token. Routing through clearSession() closes that gap.
  void _forceLogout() {
    log('🔒 Session expired — forcing logout');

    if (Get.isRegistered<SessionService>()) {
      Get.find<SessionService>().clearSession();
    } else {
      _storage.remove(Constant.token);
      _storage.remove(Constant.userSession);
      _storage.remove(Constant.staffInfo);
      _storage.remove(Constant.companyStatus);
      _storage.remove(Constant.companyData);
      _storage.remove(Constant.refreshTokenKey);
      _storage.remove(Constant.userRoles);
      _storage.remove(Constant.userPermissions);
      _storage.remove(Constant.staffId);
      _storage.remove(Constant.userName);
      _storage.remove(Constant.userEmail);
    }

    // Navigate to login and show message once, however many requests failed together.
    // Ask for a frame too: when the app is idle no frame may be pending and the redirect
    // would wait until the next touch.
    if (_loggingOut) return;
    _loggingOut = true;
    WidgetsBinding.instance.scheduleFrame();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loggingOut = false;
      if (Get.currentRoute != AppRoutes.login) {
        Get.offAllNamed(AppRoutes.login);
        Get.snackbar(
          'Session Expired'.tr,
          'Your session has expired. Please login again.'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: const Color(0xFF1E293B),
          colorText: const Color(0xFFFFFFFF),
          duration: const Duration(seconds: 4),
          margin: const EdgeInsets.all(12),
          borderRadius: 12,
          icon: const Icon(Icons.lock_outline, color: Colors.white),
        );
      }
    });
  }

  /// Check if URL is a public (non-auth) endpoint.
  bool _isPublicUrl(String url) {
    const publicPaths = [
      '/auth/login',
      '/auth/user/register',
      '/auth/otp/send',
      '/auth/otp/verify',
      '/auth/google',
      '/auth/check-user',
      '/auth/mobile/available',
      '/refreshtoken',
      '/api/v2/cargosetu/options/COUNTRY_DIAL_CODE',
      '/api/v2/cargosetu/options/APP_LANGUAGE',
    ];
    return publicPaths.any((path) => url.contains(path));
  }

  // ─── HTTP METHODS ─────────────────────────────────────────

  /// POST request with JSON body.
  Future<Response> post({
    required String url,
    dynamic data,
    Map<String, dynamic>? queryParams,
    Map<String, dynamic>? headers,
    String? token,
    ResponseType? responseType,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) async {
    return _dio.post(
      url,
      data: data,
      queryParameters: queryParams,
      options: _buildOptions(
        token: token,
        headers: headers,
        responseType: responseType,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
  }

  /// GET request.
  Future<Response<T>> get<T>({
    required String url,
    Map<String, dynamic>? queryParams,
    Map<String, dynamic>? headers,
    String? token,
    ResponseType? responseType,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) async {
    return _dio.get<T>(
      url,
      queryParameters: queryParams,
      options: _buildOptions(
        token: token,
        headers: headers,
        responseType: responseType,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
  }

  /// PUT request with JSON body.
  Future<Response> put({
    required String url,
    dynamic data,
    Map<String, dynamic>? queryParams,
    Map<String, dynamic>? headers,
    String? token,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) async {
    return _dio.put(
      url,
      data: data,
      queryParameters: queryParams,
      options: _buildOptions(
        token: token,
        headers: headers,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
  }

  /// DELETE request.
  Future<Response> delete({
    required String url,
    dynamic data,
    Map<String, dynamic>? queryParams,
    Map<String, dynamic>? headers,
    String? token,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) async {
    return _dio.delete(
      url,
      data: data,
      queryParameters: queryParams,
      options: _buildOptions(
        token: token,
        headers: headers,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
  }

  /// POST request with multipart/form-data (for file uploads).
  Future<Response> postMultipart({
    required String url,
    required FormData data,
    Map<String, dynamic>? headers,
    String? token,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) async {
    return _dio.post(
      url,
      data: data,
      options: _buildOptions(
        token: token,
        contentType: 'multipart/form-data',
        headers: headers,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
  }

  /// PUT request with multipart/form-data (for file uploads).
  Future<Response> putMultipart({
    required String url,
    required FormData data,
    Map<String, dynamic>? headers,
    String? token,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) async {
    return _dio.put(
      url,
      data: data,
      options: _buildOptions(
        token: token,
        contentType: 'multipart/form-data',
        headers: headers,
        receiveTimeout: receiveTimeout,
        sendTimeout: sendTimeout,
      ),
    );
  }

  /// Build Options merging token, custom headers, content type, and response type.
  Options? _buildOptions({
    String? token,
    String? contentType,
    Map<String, dynamic>? headers,
    ResponseType? responseType,
    Duration? receiveTimeout,
    Duration? sendTimeout,
  }) {
    final mergedHeaders = <String, dynamic>{
      if (token != null) 'Authorization': 'Bearer $token',
      ...?headers,
    };

    if (mergedHeaders.isEmpty &&
        contentType == null &&
        responseType == null &&
        receiveTimeout == null &&
        sendTimeout == null) {
      return null;
    }

    return Options(
      headers: mergedHeaders.isNotEmpty ? mergedHeaders : null,
      contentType: contentType,
      responseType: responseType,
      receiveTimeout: receiveTimeout,
      sendTimeout: sendTimeout,
    );
  }
}

/// The error carried by requests dropped because the session ended.
class SessionExpiredException implements Exception {
  const SessionExpiredException();
  @override
  String toString() => 'Your session has ended. Please log in again.';
}
