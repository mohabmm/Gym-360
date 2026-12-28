import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../network/api_client.dart';

/// An image the API serves only to signed-in users (progress photos, success stories).
/// [url] may be an API path ("api/v1/progress/photos/{id}/file") — loaded through [client] with
/// the auth header — or a full http(s) URL from older records. Loaded bytes are kept in memory.
class AuthImage extends StatefulWidget {
  final ApiClient client;
  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;

  const AuthImage({super.key, required this.client, required this.url, this.fit = BoxFit.cover, this.width, this.height});

  /// API paths are loaded with the token; everything else is a plain network image.
  static bool isApiPath(String url) => url.startsWith('api/') || url.startsWith('/api/');

  static final Map<String, Uint8List> _cache = {};
  static const int _maxCached = 60;

  /// Forgets every photo kept in memory, for the next person who signs in on the same phone.
  static void clearCache() => _cache.clear();

  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  late Future<Uint8List> _bytes = _load();
  bool _failed = false;

  @override
  void didUpdateWidget(covariant AuthImage old) {
    super.didUpdateWidget(old);
    // The screen was loaded again: a photo that failed is worth another try.
    final reload = old.url != widget.url || _failed;
    if (reload && AuthImage.isApiPath(widget.url)) _bytes = _load();
  }

  Future<Uint8List> _load() async {
    _failed = false;
    final url = widget.url;
    final cached = AuthImage._cache[url];
    if (cached != null) return cached;
    try {
      final bytes = Uint8List.fromList(await widget.client.getBytes(url.startsWith('/') ? url : '/$url'));
      if (AuthImage._cache.length >= AuthImage._maxCached) AuthImage._cache.remove(AuthImage._cache.keys.first);
      return AuthImage._cache[url] = bytes;
    } catch (_) {
      if (url == widget.url) _failed = true;
      rethrow;
    }
  }

  Widget _broken() => SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Center(child: Icon(Icons.broken_image_outlined, color: Colors.grey)),
      );

  @override
  Widget build(BuildContext context) {
    if (!AuthImage.isApiPath(widget.url)) {
      if (!widget.url.startsWith('http')) return _broken();
      return Image.network(widget.url,
          fit: widget.fit, width: widget.width, height: widget.height, errorBuilder: (_, __, ___) => _broken());
    }
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        if (snap.hasData) {
          return Image.memory(snap.data!,
              fit: widget.fit, width: widget.width, height: widget.height, errorBuilder: (_, __, ___) => _broken());
        }
        if (snap.hasError) return _broken();
        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      },
    );
  }
}
