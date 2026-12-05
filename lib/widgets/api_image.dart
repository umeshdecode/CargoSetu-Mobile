import 'dart:convert';
import 'dart:typed_data';

import 'package:cargo_setu/network/api_request.dart';
import 'package:cargo_setu/util/url_const.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

/// Shows an image from any of the sources the app gets back from the server:
///
/// * a CargoSetu API URL (company logo/seal/signature, profile photo): loaded
///   through [ApiRequest] so the login token is sent and refreshed; S3
///   presigned URLs are not needed on the device.
/// * any other http(s) URL: loaded directly.
/// * a base64 string or data URI.
///
/// Bytes from the API are kept in memory by URL. Server URLs carry `?v=<key>`,
/// so a replaced image has a new URL and is fetched again.
class ApiImage extends StatefulWidget {
  const ApiImage(
    this.source, {
    super.key,
    this.fit = BoxFit.cover,
    required this.fallback,
  });

  final String source;
  final BoxFit fit;
  final Widget fallback;

  static final Map<String, Uint8List> _cache = {};

  /// Forget cached bytes (e.g. after logout).
  static void clearCache() => _cache.clear();

  static bool isApiUrl(String source) => source.startsWith(Urls.baseUrl);

  @override
  State<ApiImage> createState() => _ApiImageState();
}

class _ApiImageState extends State<ApiImage> {
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant ApiImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) _prepare();
  }

  void _prepare() {
    _future = ApiImage.isApiUrl(widget.source) ? _load(widget.source) : null;
  }

  static Future<Uint8List?> _load(String url) async {
    final cached = ApiImage._cache[url];
    if (cached != null) return cached;
    try {
      final response = await ApiRequest().get<List<int>>(
        url: url,
        responseType: ResponseType.bytes,
      );
      final data = response.data;
      if (response.statusCode == 200 && data != null && data.isNotEmpty) {
        final bytes = Uint8List.fromList(data);
        ApiImage._cache[url] = bytes;
        return bytes;
      }
    } catch (e) {
      debugPrint('ApiImage: could not load $url: $e');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source.trim();
    if (source.isEmpty) return widget.fallback;

    if (_future != null) {
      return FutureBuilder<Uint8List?>(
        future: _future,
        builder: (context, snap) {
          final bytes = snap.data;
          if (bytes != null) {
            return Image.memory(bytes,
                fit: widget.fit,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => widget.fallback);
          }
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          return widget.fallback;
        },
      );
    }

    if (source.startsWith('http://') || source.startsWith('https://')) {
      return Image.network(source,
          fit: widget.fit, errorBuilder: (_, _, _) => widget.fallback);
    }

    try {
      final clean = source.contains(',') ? source.split(',').last : source;
      return Image.memory(base64Decode(clean),
          fit: widget.fit, errorBuilder: (_, _, _) => widget.fallback);
    } catch (_) {
      return widget.fallback;
    }
  }
}
