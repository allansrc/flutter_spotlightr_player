/// `m:ss`, or `h:mm:ss` from one hour on.
String formatSpotlightrTime(Duration value) {
  final total = value.isNegative ? 0 : value.inSeconds;
  final hours = total ~/ 3600;
  final minutes = total % 3600 ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
  }
  return '$minutes:$seconds';
}

/// `1.5x`, `0.75x`, `2x`.
String formatSpotlightrRate(double rate) {
  final text = rate.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '${text}x';
}

/// At most [max] characters, ending in an ellipsis when cut.
String shortenSpotlightrTitle(String title, {int max = 12}) {
  final characters = title.runes.toList();
  if (characters.length <= max) return title;
  return '${String.fromCharCodes(characters.take(max)).trimRight()}…';
}
