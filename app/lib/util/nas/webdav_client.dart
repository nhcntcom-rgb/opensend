import 'dart:convert';
import 'dart:io';

/// Minimal WebDAV client used to copy received files to a NAS.
///
/// WebDAV is supported by Synology (WebDAV Server package), QNAP, TrueNAS, Asustor, WD and Nextcloud,
/// so a single protocol covers most NAS brands without vendor specific APIs.
class WebDavClient {
  final Uri baseUri;
  final String username;
  final String password;

  /// Accept self-signed certificates, but only for [baseUri]'s host.
  /// Most NAS devices ship with a self-signed certificate.
  final bool allowSelfSigned;

  final HttpClient _client;

  WebDavClient({
    required this.baseUri,
    required this.username,
    required this.password,
    this.allowSelfSigned = false,
    Duration connectionTimeout = const Duration(seconds: 10),
  }) : _client = HttpClient()..connectionTimeout = connectionTimeout {
    if (allowSelfSigned) {
      _client.badCertificateCallback = (cert, host, port) => host == baseUri.host;
    }
  }

  /// Parses and validates a user supplied server address.
  /// Throws [FormatException] if it is not an http(s) URL with a host.
  static Uri parseBaseUri(String input) {
    var text = input.trim();
    if (!text.endsWith('/')) {
      text = '$text/';
    }
    final uri = Uri.parse(text);
    if ((uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
      throw const FormatException('URL must start with https:// or http://');
    }
    return uri;
  }

  /// Splits a remote folder like "/OpenSend/inbox" into safe path segments.
  /// Rejects "." and ".." to prevent leaving the configured folder.
  static List<String> splitFolder(String folder) {
    final segments = folder.split(RegExp(r'[/\\]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (segments.any((s) => s == '.' || s == '..')) {
      throw const FormatException('Folder must not contain "." or ".."');
    }
    return segments;
  }

  Uri _resolve(List<String> segments, {bool isDirectory = false}) {
    final basePath = baseUri.pathSegments.where((s) => s.isNotEmpty);
    final path = [...basePath, ...segments].map(Uri.encodeComponent).join('/');
    return baseUri.replace(path: '/$path${isDirectory ? '/' : ''}');
  }

  String get _authHeader => 'Basic ${base64Encode(utf8.encode('$username:$password'))}';

  Future<HttpClientResponse> _send(String method, Uri uri, {Map<String, String> headers = const {}, Stream<List<int>>? body, int? length}) async {
    final request = await _client.openUrl(method, uri);
    request.headers.set(HttpHeaders.authorizationHeader, _authHeader);
    headers.forEach(request.headers.set);
    if (body != null) {
      if (length != null) {
        request.contentLength = length;
      }
      await request.addStream(body);
    }
    return request.close();
  }

  Future<int> _status(String method, Uri uri, {Map<String, String> headers = const {}}) async {
    final response = await _send(method, uri, headers: headers);
    await response.drain<void>();
    return response.statusCode;
  }

  /// Checks that the server is reachable and the credentials are accepted.
  Future<void> testConnection() async {
    final status = await _status('PROPFIND', _resolve(const [], isDirectory: true), headers: {'Depth': '0'});
    if (status == 401 || status == 403) {
      throw WebDavException('Wrong username or password (HTTP $status)');
    }
    // Only a WebDAV server answers PROPFIND with 207 Multi-Status; a web page (e.g. the Synology DSM login on
    // port 5001) answers 200 and must not count as connected.
    if (status != 207) {
      throw WebDavException('Server is not a WebDAV share (HTTP $status). On Synology use the WebDAV port (5006), not DSM (5001)');
    }
  }

  /// Creates every missing folder of [segments], like `mkdir -p`.
  Future<void> ensureFolder(List<String> segments) async {
    for (var i = 1; i <= segments.length; i++) {
      final status = await _status('MKCOL', _resolve(segments.sublist(0, i), isDirectory: true));
      // 201 = created, 405 = already exists, 301 = some servers redirect existing folders
      if (status != 201 && status != 405 && status != 301) {
        throw WebDavException('Cannot create folder ${segments.sublist(0, i).join('/')} (HTTP $status)');
      }
    }
    if (segments.isNotEmpty) {
      final check = await _status('PROPFIND', _resolve(segments, isDirectory: true), headers: {'Depth': '0'});
      if (check != 207) {
        throw WebDavException('Folder ${segments.join('/')} is not available (HTTP $check)');
      }
    }
  }

  /// Uploads a local file to [folder]/[fileName], creating the folder if needed.
  Future<void> uploadFile({required File file, required List<String> folder, required String fileName}) async {
    await ensureFolder(folder);
    final length = await file.length();
    final response = await _send(
      'PUT',
      _resolve([...folder, fileName]),
      headers: {HttpHeaders.contentTypeHeader: 'application/octet-stream'},
      body: file.openRead(),
      length: length,
    );
    await response.drain<void>();
    if (response.statusCode != 201 && response.statusCode != 204 && response.statusCode != 200) {
      throw WebDavException('Upload of $fileName failed (HTTP ${response.statusCode})');
    }
  }

  void close() => _client.close(force: true);
}

class WebDavException implements Exception {
  final String message;

  const WebDavException(this.message);

  @override
  String toString() => message;
}
