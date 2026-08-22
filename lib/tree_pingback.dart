import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart';
import 'package:xml_rpc/client.dart';

class PingbackResult {
  final String message;
  // null if successful, -1 for non-conformant response (e.g. something other than a 200, invalid xml, etc)
  final int? faultCode;

  @override
  String toString() {
    if (faultCode == null) return "success: $message";
    if (faultCode == -1) {
      return "invalid xml-rpc response, error below\n$message";
    }
    return 'fault $faultCode ($message)';
  }

  new(this.message, this.faultCode);
}

Future<String?> discoverServer(String targetURIString) async {
  Uri targetURI = Uri.parse(targetURIString);
  HttpClient client = HttpClient();
  HttpClientResponse response;
  try {
    HttpClientRequest request = await client
        .get(
          targetURI.host,
          80,
          targetURI.path + (targetURI.query == '' ? '' : '?${targetURI.query}'),
        )
        .timeout(Duration(seconds: 5));
    response = await request.close().timeout(Duration(seconds: 5));
  } on SocketException {
    return null;
  } on HttpException {
    return null;
  } on HandshakeException {
    return null;
  } on TimeoutException {
    return null;
  }
  if (response.headers['X-Pingback']?.isNotEmpty ?? false) {
    return response.headers['X-Pingback']!.first;
  }
  return RegExp('<link rel="pingback" href="([^"]+)" ?/?>')
      .firstMatch(
        await response
            .map((e) => utf8.decode(e, allowMalformed: true))
            .join(''),
      )
      ?.group(1)!
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&');
}

Future<List<String>> extractReferences(String sourceURIString) async {
  Uri sourceURI = Uri.parse(sourceURIString);
  HttpClient client = HttpClient();
  HttpClientRequest request = await client.get(
    sourceURI.host,
    80,
    sourceURI.path + (sourceURI.query == '' ? '' : '?${sourceURI.query}'),
  );
  HttpClientResponse response = await request.close();
  return RegExp('<a href="(http[^"]+)"')
      .allMatches(
        await response
            .map((e) => utf8.decode(e, allowMalformed: true))
            .join(''),
      )
      .map((e) {
        return e
            .group(1)!
            .replaceAll('&lt;', '<')
            .replaceAll('&gt;', '>')
            .replaceAll('&quot;', '"')
            .replaceAll('&amp;', '&');
      })
      .toList();
}

// null if site not pingback-enabled
Future<PingbackResult?> ping(String sourceURI, String targetURI) async {
  String? serverURIString = await discoverServer(targetURI);
  if (serverURIString == null) return null;
  var serverURI = Uri.parse(serverURIString);
  return call(
        serverURI,
        'pingback.ping',
        [sourceURI, targetURI],
        httpPost: (url, {body, encoding, headers}) async {
          // call() uses package:http's post, which adds a "; charset=utf-8" to the end, which ln.hixie.ch does not like
          // so here we use dart:io's native http client instead
          HttpClient client = HttpClient();
          HttpClientRequest request = await client.post(
            url.host,
            80,
            url.path + (url.query == '' ? '' : '?${url.query}'),
          );
          for (MapEntry<String, String> header in headers!.entries) {
            request.headers.add(header.key, header.value);
          }
          request.headers.add('Content-Length', body.toString().length);
          request.write(body);
          HttpClientResponse response = await request.close();
          Map<String, String> responseHeaders = {};
          response.headers.forEach(
            (name, value) => responseHeaders[name] = value.first,
          );
          return Response(
            await response.map((e) => utf8.decode(e)).join(''),
            response.statusCode,
            headers: responseHeaders,
          );
        },
      )
      .then((value) {
        return PingbackResult(value, null);
      })
      .onError<Fault>((Fault error, StackTrace stackTrace) {
        return PingbackResult(error.text, error.code);
      })
      .onError<Response>((Response error, StackTrace stackTrace) {
        return PingbackResult(
          'got status code ${error.statusCode} (headers/body below)\n${error.headers}\n\n${error.body}',
          -1,
        );
      })
      .onError((error, StackTrace stackTrace) {
        return PingbackResult(error.toString(), -1);
      });
}
