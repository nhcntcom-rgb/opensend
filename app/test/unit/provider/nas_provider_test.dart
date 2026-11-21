import 'package:localsend_app/provider/nas_provider.dart';
import 'package:test/test.dart';

void main() {
  group('NasService.canUpload', () {
    test('accepts plain file paths', () {
      expect(NasService.canUpload('/storage/emulated/0/Download/a.pdf'), isTrue);
      expect(NasService.canUpload(r'C:\Users\a\Downloads\a.pdf'), isTrue);
    });

    test('rejects missing paths and Android SAF uris', () {
      expect(NasService.canUpload(null), isFalse);
      expect(NasService.canUpload('content://com.android.externalstorage.documents/tree/primary'), isFalse);
    });
  });

  group('NasConfig', () {
    test('json round trip keeps every field and never stores a password', () {
      const config = NasConfig(enabled: true, url: 'https://nas:5006', username: 'u', folder: 'home/OpenSend', allowSelfSigned: true);
      final json = config.toJson();
      expect(json.containsKey('password'), isFalse);
      final back = NasConfig.fromJson(json);
      expect(back.toJson(), json);
    });

    test('defaults for missing fields', () {
      final config = NasConfig.fromJson({});
      expect(config.enabled, isFalse);
      expect(config.folder, 'OpenSend');
    });
  });
}
