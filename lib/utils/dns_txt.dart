import 'dart:convert';

String encodeDnsTxt(final String text) {
  final bytes = utf8.encode(text);
  final parts = <String>[];
  for (var start = 0; start < bytes.length || start == 0; start += 255) {
    final end = start + 255 < bytes.length ? start + 255 : bytes.length;
    final part = StringBuffer('"');
    for (final byte in bytes.sublist(start, end)) {
      if (byte == 34 || byte == 92) {
        part.write('\\${String.fromCharCode(byte)}');
      } else if (byte >= 32 && byte <= 126) {
        part.writeCharCode(byte);
      } else {
        part.write('\\${byte.toString().padLeft(3, "0")}');
      }
    }
    parts.add('$part"');
  }
  return parts.join(' ');
}

String decodeDnsTxt(final String presentation) {
  if (!presentation.trimLeft().startsWith('"')) {
    return presentation;
  }
  final input = utf8.encode(presentation);
  final output = <int>[];
  var index = 0;
  while (index < input.length) {
    while (index < input.length && [9, 10, 13, 32].contains(input[index])) {
      index++;
    }
    if (index == input.length) {
      break;
    }
    if (input[index++] != 34) {
      throw const FormatException('Expected a quoted TXT string.');
    }
    var closed = false;
    while (index < input.length) {
      var byte = input[index++];
      if (byte == 34) {
        closed = true;
        break;
      }
      if (byte == 92) {
        if (index == input.length) {
          throw const FormatException('Incomplete TXT escape.');
        }
        byte = input[index++];
        if (byte >= 48 && byte <= 57) {
          if (index + 1 >= input.length ||
              input[index] < 48 ||
              input[index] > 57 ||
              input[index + 1] < 48 ||
              input[index + 1] > 57) {
            throw const FormatException('Invalid TXT numeric escape.');
          }
          byte =
              (byte - 48) * 100 +
              (input[index++] - 48) * 10 +
              input[index++] -
              48;
          if (byte > 255) {
            throw const FormatException('TXT escape exceeds one byte.');
          }
        }
      }
      output.add(byte);
    }
    if (!closed) {
      throw const FormatException('Unterminated TXT string.');
    }
  }
  return utf8.decode(output);
}
