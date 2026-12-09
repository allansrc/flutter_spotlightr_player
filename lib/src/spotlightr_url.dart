final _videoId = RegExp(r'^[A-Za-z0-9+/=_-]{4,}$');

/// The embed address of a Spotlightr watch link, or `null` for any other link.
///
/// Accepts `https://<account>.spotlightr.com/watch/<id>` (and the bare
/// `spotlightr.com` host). The query string is kept.
Uri? spotlightrEmbedUriFrom(Uri url) {
  final host = url.host.toLowerCase();
  if (host != 'spotlightr.com' && !host.endsWith('.spotlightr.com')) {
    return null;
  }
  final segments = url.pathSegments;
  if (segments.length < 2 || segments.first != 'watch') return null;
  final id = segments[1];
  if (!_videoId.hasMatch(id)) return null;
  return Uri(
    scheme: 'https',
    host: url.host,
    path: '/watch/$id',
    query: url.query.isEmpty ? null : url.query,
  );
}
