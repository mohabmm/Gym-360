import 'package:gymapp_core/mut_switch.dart'; import 'dart:typed_data';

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
  static bool isApiPath(String url) => (mutOn(3612) ? (url.startsWith('api/') && url.startsWith('/api/')) : ((mutOn(3613) ? (url.endsWith('api/')) : (url.startsWith('api/'))) || (mutOn(3614) ? (url.endsWith('/api/')) : (url.startsWith('/api/')))));

  static final Map<String, Uint8List> _cache = {};
  static const int _maxCached = 60;

  /// Forgets every photo kept in memory, for the next person who signs in on the same phone.
  static void clearCache() => _cache.clear();

  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  late Future<Uint8List> _bytes = _load();

  @override
  void didUpdateWidget(covariant AuthImage old) {
    super.didUpdateWidget(old);
    if ((mutOn(3615) ? (old.url == widget.url) : (old.url != widget.url))) if (!mutOn(3616)) { _bytes = _load(); }
  }

  Future<Uint8List> _load() async {
    final cached = AuthImage._cache[widget.url];
    if (cached != null) return cached;
    final path = (mutOn(3618) ? (!(widget.url.startsWith('/'))) : mutOn(3619) ? (widget.url.endsWith('/')) : (widget.url.startsWith('/'))) ? widget.url : '/${widget.url}';
    final bytes = Uint8List.fromList(await widget.client.getBytes(path));
    if ((mutOn(3620) ? (AuthImage._cache.length > AuthImage._maxCached) : mutOn(3621) ? (AuthImage._cache.length < AuthImage._maxCached) : (AuthImage._cache.length >= AuthImage._maxCached))) if (!mutOn(3622)) { AuthImage._cache.remove((mutOn(3623) ? (AuthImage._cache.keys.last) : (AuthImage._cache.keys.first))); }
    if (!mutOn(3624)) { AuthImage._cache[widget.url] = bytes; }
    return bytes;
  }

  Widget _broken() => SizedBox(
        width: widget.width,
        height: widget.height,
        child: const Center(child: Icon(Icons.broken_image_outlined, color: Colors.grey)),
      );

  @override
  Widget build(BuildContext context) {
    if ((mutOn(3625) ? (AuthImage.isApiPath(widget.url)) : (!AuthImage.isApiPath(widget.url)))) {
      if ((mutOn(3626) ? (widget.url.startsWith('http')) : (!(mutOn(3627) ? (widget.url.endsWith('http')) : (widget.url.startsWith('http')))))) return _broken();
      return Image.network(widget.url,
          fit: widget.fit, width: widget.width, height: widget.height, errorBuilder: (_, __, ___) => _broken());
    }
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        if ((mutOn(3628) ? (!(snap.hasData)) : (snap.hasData))) {
          return Image.memory(snap.data!,
              fit: widget.fit, width: widget.width, height: widget.height, errorBuilder: (_, __, ___) => _broken());
        }
        if ((mutOn(3629) ? (!(snap.hasError)) : (snap.hasError))) return _broken();
        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      },
    );
  }
}
