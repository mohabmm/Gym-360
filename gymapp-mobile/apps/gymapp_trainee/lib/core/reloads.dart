/// Keeps a pull-to-refresh spinner up until every reload has finished. A reload that fails is
/// shown by the screen's own error state, so it is not thrown here.
Future<void> awaitReloads(Iterable<Future<Object?>> reloads) =>
    Future.wait([for (final reload in reloads) reload.then<void>((_) {}, onError: (_) {})]);
