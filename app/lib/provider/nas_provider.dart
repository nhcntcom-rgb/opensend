import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/util/nas/webdav_client.dart';
import 'package:logging/logging.dart';
import 'package:refena_flutter/refena_flutter.dart';

final _logger = Logger('NasService');

const _passwordKey = 'nas_webdav_password';

/// Wait times before retrying a failed upload, e.g. when the NAS is waking up from sleep.
const _retryDelays = [Duration(seconds: 5), Duration(seconds: 30)];

/// Settings for copying received files to a NAS over WebDAV.
class NasConfig {
  final bool enabled;
  final String url;
  final String username;
  final String folder;
  final bool allowSelfSigned;

  const NasConfig({
    this.enabled = false,
    this.url = '',
    this.username = '',
    this.folder = 'OpenSend',
    this.allowSelfSigned = false,
  });

  factory NasConfig.fromJson(Map<String, dynamic> json) => NasConfig(
    enabled: json['enabled'] as bool? ?? false,
    url: json['url'] as String? ?? '',
    username: json['username'] as String? ?? '',
    folder: json['folder'] as String? ?? 'OpenSend',
    allowSelfSigned: json['allowSelfSigned'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'url': url,
    'username': username,
    'folder': folder,
    'allowSelfSigned': allowSelfSigned,
  };
}

class NasState {
  final NasConfig config;

  /// Result of the last upload, shown on the NAS settings page.
  final String? lastResult;
  final bool lastResultIsError;

  const NasState({required this.config, this.lastResult, this.lastResultIsError = false});
}

final nasProvider = NotifierProvider<NasService, NasState>((ref) {
  return NasService(ref.read(persistenceProvider));
});

class NasService extends Notifier<NasState> {
  final PersistenceService _persistence;
  // macOS: the data protection keychain needs the keychain-access-groups entitlement and a provisioning profile,
  // which Developer ID builds outside the App Store do not have (error -34018). The login keychain works everywhere.
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  /// Uploads run one after another so a burst of received files does not open many connections to the NAS.
  Future<void> _queue = Future.value();

  NasService(this._persistence);

  @override
  NasState init() {
    final raw = _persistence.getNasConfigJson();
    NasConfig config = const NasConfig();
    if (raw != null) {
      try {
        config = NasConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        _logger.warning('Invalid NAS config, using defaults', e);
      }
    }
    return NasState(config: config);
  }

  Future<String> readPassword() async => await _secureStorage.read(key: _passwordKey) ?? '';

  Future<void> save(NasConfig config, String password) async {
    await _persistence.setNasConfigJson(jsonEncode(config.toJson()));
    await _secureStorage.write(key: _passwordKey, value: password);
    state = NasState(config: config, lastResult: state.lastResult, lastResultIsError: state.lastResultIsError);
  }

  /// Throws [FormatException] or [WebDavException] with a readable message on failure.
  Future<void> testConnection(NasConfig config, String password) async {
    final client = WebDavClient(
      baseUri: WebDavClient.parseBaseUri(config.url),
      username: config.username,
      password: password,
      allowSelfSigned: config.allowSelfSigned,
    );
    try {
      await client.testConnection();
      await client.ensureFolder(WebDavClient.splitFolder(config.folder));
    } finally {
      client.close();
    }
  }

  /// Queues a received file for upload to `<folder>/<yyyy-MM-dd>/<fileName>`.
  /// Does nothing when the NAS is disabled or the file is not a plain path (e.g. Android SAF or gallery).
  void enqueueUpload({required String? path, required String fileName, required DateTime receivedAt}) {
    final config = state.config;
    if (!config.enabled || path == null || !canUpload(path)) {
      return;
    }
    _queue = _queue.then((_) => _upload(config, path, fileName, receivedAt));
  }

  /// Only plain file paths can be read back; Android SAF (`content://`) and gallery saves have no path.
  static bool canUpload(String? path) => path != null && !path.startsWith('content://');

  Future<void> _upload(NasConfig config, String path, String fileName, DateTime receivedAt) async {
    for (var attempt = 0; ; attempt++) {
      final error = await _uploadOnce(config, path, fileName, receivedAt);
      if (error == null) {
        _logger.info('Uploaded $fileName to NAS');
        state = NasState(config: state.config, lastResult: fileName);
        return;
      }
      // Wrong settings or a missing file will not fix themselves, only retry network errors.
      final retryable = error is! FormatException && !(error is WebDavException && error.message.contains('HTTP 40'));
      if (!retryable || attempt >= _retryDelays.length) {
        _logger.warning('NAS upload of $fileName failed', error);
        state = NasState(config: state.config, lastResult: '$fileName: $error', lastResultIsError: true);
        return;
      }
      _logger.info('NAS upload of $fileName failed, retrying: $error');
      await Future<void>.delayed(_retryDelays[attempt]);
    }
  }

  /// Returns null on success, otherwise the error.
  Future<Object?> _uploadOnce(NasConfig config, String path, String fileName, DateTime receivedAt) async {
    WebDavClient? client;
    try {
      final file = File(path);
      if (!file.existsSync()) {
        throw FormatException('File not found: $fileName');
      }
      // The sender may send folders ("dir/sub/file.txt"), keep that structure on the NAS.
      final nameSegments = WebDavClient.splitFolder(fileName);
      final local = receivedAt.toLocal();
      final day = '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
      client = WebDavClient(
        baseUri: WebDavClient.parseBaseUri(config.url),
        username: config.username,
        password: await readPassword(),
        allowSelfSigned: config.allowSelfSigned,
      );
      await client.uploadFile(
        file: file,
        folder: [...WebDavClient.splitFolder(config.folder), day, ...nameSegments.sublist(0, nameSegments.length - 1)],
        fileName: nameSegments.last,
      );
      return null;
    } catch (e) {
      return e;
    } finally {
      client?.close();
    }
  }
}
