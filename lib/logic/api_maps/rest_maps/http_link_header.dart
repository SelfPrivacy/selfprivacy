import 'dart:io';

Uri? nextPageLink(final Iterable<String> headerValues) {
  Uri? next;
  for (final header in headerValues) {
    for (final value in _splitHeader(header, ',')) {
      final link = value.trim();
      if (link.isEmpty) {
        continue;
      }
      final end = link.indexOf('>');
      if (!link.startsWith('<') || end < 0) {
        throw const FormatException('Invalid Link target.');
      }
      final parameters = _parseParameters(link.substring(end + 1));
      final relations = parameters['rel'];
      if (relations == null || relations.trim().isEmpty) {
        throw const FormatException('Missing Link relation.');
      }
      if (!parameters.containsKey('anchor') &&
          relations.toLowerCase().split(' ').contains('next')) {
        next ??= Uri.parse(link.substring(1, end));
      }
    }
  }
  return next;
}

Map<String, String?> _parseParameters(final String tail) {
  final parameters = <String, String?>{};
  if (tail.trim().isEmpty) {
    return parameters;
  }
  if (!tail.trimLeft().startsWith(';')) {
    throw const FormatException('Invalid Link parameters.');
  }
  for (final value in _splitHeader(tail, ';').skip(1)) {
    if (value.trim().isEmpty) {
      throw const FormatException('Empty Link parameter.');
    }
    final HeaderValue parsed;
    try {
      parsed = HeaderValue.parse('link; $value');
    } on HttpException {
      throw const FormatException('Invalid Link parameter.');
    }
    if (parsed.parameters.length != 1) {
      throw const FormatException('Invalid Link parameter.');
    }
    final entry = parsed.parameters.entries.single;
    parameters.putIfAbsent(entry.key, () => entry.value);
  }
  return parameters;
}

Iterable<String> _splitHeader(
  final String value,
  final String separator,
) sync* {
  var start = 0;
  var inUri = false;
  var quoted = false;
  var escaped = false;
  for (var i = 0; i < value.length; i++) {
    final character = value[i];
    if (inUri) {
      if (character == '<') {
        throw const FormatException('Invalid Link target.');
      }
      if (character == '>') {
        inUri = false;
      }
    } else if (quoted) {
      if (escaped) {
        escaped = false;
      } else if (character == r'\') {
        escaped = true;
      } else if (character == '"') {
        quoted = false;
      }
    } else if (character == '<') {
      inUri = true;
    } else if (character == '>') {
      throw const FormatException('Invalid Link target.');
    } else if (character == '"') {
      quoted = true;
    } else if (character == separator) {
      yield value.substring(start, i);
      start = i + 1;
    }
  }
  if (inUri || quoted) {
    throw const FormatException('Unterminated Link value.');
  }
  yield value.substring(start);
}
