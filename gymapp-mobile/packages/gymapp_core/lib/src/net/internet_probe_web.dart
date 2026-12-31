import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _pages = ['https://www.gstatic.com/generate_204', 'https://cp.cloudflare.com/generate_204'];

const _patience = Duration(seconds: 4);

/// Whether the internet answers. A browser does not let this page read another site's answer
/// ("no-cors"), but an answer that comes and one that does not are told apart.
Future<bool> internetIsThere({List<String> pages = _pages, Duration patience = _patience}) =>
    Stream.fromFutures([for (final page in pages) _answers(page, patience)]).contains(true);

Future<bool> _answers(String page, Duration patience) async {
  try {
    await web.window.fetch(page.toJS, web.RequestInit(mode: 'no-cors', cache: 'no-store')).toDart.timeout(patience);
    return true;
  } catch (_) {
    return false;
  }
}
