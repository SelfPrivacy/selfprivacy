import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

class DnsReply {
  const DnsReply(this.body, {this.status = 200, this.headers = const {}});

  final Object? body;
  final int status;
  final Map<String, List<String>> headers;
}

class ScriptedDnsTransport {
  ScriptedDnsTransport(this.reply);

  final Future<DnsReply> Function(RequestOptions request) reply;
  final List<RequestOptions> requests = [];

  Dio call(final BaseOptions options) =>
      Dio(options)..httpClientAdapter = _ScriptedAdapter(this);
}

class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.transport);
  final ScriptedDnsTransport transport;

  @override
  Future<ResponseBody> fetch(
    final RequestOptions options,
    final Stream<Uint8List>? requestStream,
    final Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    transport.requests.add(options);
    final response = await transport.reply(options);
    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...response.headers,
      },
    );
  }

  @override
  void close({final bool force = false}) {}
}
