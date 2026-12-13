import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'server_status.dart';

/// Der Server hat nicht geantwortet, oder er ist gerade als nicht
/// erreichbar markiert. Aufrufer fallen dann auf den lokalen Cache zurück.
class ServerUnreachableException implements Exception {
  final Object cause;

  ServerUnreachableException(this.cause);

  @override
  String toString() => 'Server nicht erreichbar';
}

/// Alle Aufrufe an den eigenen Server laufen hierüber (#35):
///
/// - Timeout, statt bei gedrosseltem Netz oder totem Server minutenlang
///   zu warten
/// - meldet Erfolg und Fehlschlag an [ServerStatus]
/// - während der Pause nach einem Fehlschlag wird gar nicht erst gesendet
///
/// Nicht für fremde Dienste (ISBN-Suche, Cover-Hoster) – deren Ausfall sagt
/// nichts über den eigenen Server.
class ApiClient {
  ApiClient._();

  static const Duration timeout = Duration(seconds: 8);

  static Future<http.Response> get(Uri url, {Map<String, String>? headers}) =>
      _send(() => http.get(url, headers: headers));

  static Future<http.Response> post(Uri url,
          {Map<String, String>? headers, Object? body}) =>
      _send(() => http.post(url, headers: headers, body: body));

  static Future<http.Response> put(Uri url,
          {Map<String, String>? headers, Object? body}) =>
      _send(() => http.put(url, headers: headers, body: body));

  static Future<http.Response> delete(Uri url,
          {Map<String, String>? headers, Object? body}) =>
      _send(() => http.delete(url, headers: headers, body: body));

  static Future<http.Response> _send(
      Future<http.Response> Function() request) async {
    final status = ServerStatus.instance;
    if (!status.shouldTry) {
      throw ServerUnreachableException('Pause nach Fehlschlag');
    }

    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException catch (e) {
      status.reportFailure();
      throw ServerUnreachableException(e);
    } on IOException catch (e) {
      // SocketException, HandshakeException, …
      status.reportFailure();
      throw ServerUnreachableException(e);
    } on http.ClientException catch (e) {
      status.reportFailure();
      throw ServerUnreachableException(e);
    }

    // Reverse Proxy (Caddy) erreichbar, die API dahinter nicht
    if (response.statusCode >= 502 && response.statusCode <= 504) {
      status.reportFailure();
      throw ServerUnreachableException('HTTP ${response.statusCode}');
    }

    status.reportSuccess();
    return response;
  }
}
