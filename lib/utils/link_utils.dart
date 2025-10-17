String? normalizeExternalUrl(String? raw) {
  if (raw == null) return null;
  var url = raw.trim();
  if (url.isEmpty) return null;
  // If starts with //example.com/path, prefix https:
  if (url.startsWith('//')) url = 'https:$url';
  // If missing scheme, add https:// by default
  final hasScheme = url.startsWith('http://') || url.startsWith('https://');
  if (!hasScheme) url = 'https://$url';
  // Prefer https
  url = url.replaceFirst(RegExp(r'^http://', caseSensitive: false), 'https://');
  // Remove spaces accidentally encoded
  url = url.replaceAll(' ', '');
  return url;
}

String? extractDomain(String? url) {
  try {
    final u = normalizeExternalUrl(url);
    if (u == null) return null;
    final uri = Uri.parse(u);
    return uri.host.isEmpty ? null : uri.host;
  } catch (_) {
    return null;
  }
}

String? youtubeThumbnailFromUrl(String? url) {
  final u = normalizeExternalUrl(url);
  if (u == null) return null;
  final uri = Uri.tryParse(u);
  if (uri == null) return null;
  // Handle youtu.be/VIDEOID and youtube.com/watch?v=VIDEOID
  String? id;
  if (uri.host.contains('youtu.be')) {
    id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
  } else if (uri.host.contains('youtube.com')) {
    id = uri.queryParameters['v'];
  }
  if (id == null || id.isEmpty) return null;
  // Prefer sddefault: decent quality and widely available
  return 'https://img.youtube.com/vi/$id/sddefault.jpg';
}

bool isYouTubeUrl(String? url) {
  final u = normalizeExternalUrl(url);
  if (u == null) return false;
  final host = Uri.tryParse(u)?.host.toLowerCase() ?? '';
  return host.contains('youtube.com') || host.contains('youtu.be');
}

String? faviconFromUrl(String? url) {
  final domain = extractDomain(url);
  if (domain == null) return null;
  return 'https://www.google.com/s2/favicons?domain=$domain&sz=128';
}

bool isPlaceholderImageUrl(String? url) {
  final u = normalizeExternalUrl(url);
  if (u == null) return false;
  final host = Uri.tryParse(u)?.host.toLowerCase() ?? '';
  if (host.contains('placehold.co') || host.contains('placeholder')) {
    return true;
  }
  final path = Uri.tryParse(u)?.path.toLowerCase() ?? '';
  return path.contains('placeholder');
}

bool isLikelyImageUrl(String? url) {
  final u = url?.toLowerCase() ?? '';
  return u.endsWith('.png') ||
      u.endsWith('.jpg') ||
      u.endsWith('.jpeg') ||
      u.endsWith('.gif') ||
      u.endsWith('.webp');
}

bool isValidExternalLink(String? url) {
  final u = normalizeExternalUrl(url);
  if (u == null) return false;
  if (isPlaceholderImageUrl(u)) return false;
  if (isLikelyImageUrl(u)) return false;
  return true;
}
