import 'dart:convert';
import 'dart:io';

import 'package:localsend_app/util/nas/webdav_client.dart';
import 'package:test/test.dart';

void main() {
  group('parseBaseUri', () {
    test('adds trailing slash', () {
      expect(WebDavClient.parseBaseUri(' https://nas.local:5006/dav ').toString(), 'https://nas.local:5006/dav/');
    });

    test('rejects non http urls', () {
      expect(() => WebDavClient.parseBaseUri('smb://nas.local/share'), throwsFormatException);
      expect(() => WebDavClient.parseBaseUri('nas.local'), throwsFormatException);
    });
  });

  group('splitFolder', () {
    test('splits on both slash types and drops empty segments', () {
      expect(WebDavClient.splitFolder('/OpenSend//inbox\\2026/'), ['OpenSend', 'inbox', '2026']);
    });

    test('rejects path traversal', () {
      expect(() => WebDavClient.splitFolder('OpenSend/../secret'), throwsFormatException);
    });
  });

  group('against a fake WebDAV server', () {
    late HttpServer server;
    late Map<String, List<int>> files;
    late Set<String> folders;
    late List<String> requests;
    const auth = 'Basic dXNlcjpwYXNz'; // user:pass

    setUp(() async {
      files = {};
      folders = {'/dav/'};
      requests = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        requests.add('${req.method} ${req.uri.path}');
        if (req.headers.value(HttpHeaders.authorizationHeader) != auth) {
          req.response.statusCode = 401;
        } else if (req.method == 'PROPFIND') {
          req.response.statusCode = folders.contains(req.uri.path) ? 207 : 404;
        } else if (req.method == 'MKCOL') {
          req.response.statusCode = folders.add(req.uri.path) ? 201 : 405;
        } else if (req.method == 'PUT') {
          files[req.uri.path] = await req.fold<List<int>>([], (a, b) => a..addAll(b));
          req.response.statusCode = 201;
        }
        await req.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    WebDavClient client(String password) => WebDavClient(
      baseUri: Uri.parse('http://127.0.0.1:${server.port}/dav/'),
      username: 'user',
      password: password,
    );

    test('testConnection accepts valid credentials', () async {
      await client('pass').testConnection();
    });

    test('testConnection rejects a plain web page (e.g. DSM on port 5001)', () async {
      final web = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      web.listen((req) async {
        req.response.statusCode = 200;
        req.response.write('<html>DSM login</html>');
        await req.response.close();
      });
      final c = WebDavClient(baseUri: Uri.parse('http://127.0.0.1:${web.port}/'), username: 'user', password: 'pass');
      await expectLater(c.testConnection(), throwsA(isA<WebDavException>()));
      await web.close(force: true);
    });

    test('testConnection reports wrong password', () async {
      await expectLater(client('wrong').testConnection(), throwsA(isA<WebDavException>()));
    });

    test('uploadFile creates folders and stores the content', () async {
      final dir = await Directory.systemTemp.createTemp('webdav_test');
      final file = File('${dir.path}/a.txt')..writeAsStringSync('xin chào');
      await client('pass').uploadFile(file: file, folder: ['OpenSend', '2026-11-21'], fileName: 'báo giá.txt');
      await dir.delete(recursive: true);

      expect(folders, containsAll(['/dav/OpenSend/', '/dav/OpenSend/2026-11-21/']));
      final key = '/dav/OpenSend/2026-11-21/${Uri.encodeComponent('báo giá.txt')}';
      expect(utf8.decode(files[Uri.decodeFull(key)] ?? files[key]!), 'xin chào');
    });
  });
}
