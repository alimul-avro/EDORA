/// First letters of the first and last word, used by avatar placeholders.
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
}

/// Trims, collapses whitespace and strips control characters from free text.
String cleanText(String? raw) {
  if (raw == null) return '';
  return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Searches case-insensitively treating the query as a single substring.
bool matchesQuery(String haystack, String query) {
  if (query.trim().isEmpty) return true;
  return haystack.toLowerCase().contains(query.trim().toLowerCase());
}
