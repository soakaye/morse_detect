import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/translation_language.dart';
import 'package:morse_detect/models/translation_models.dart';
import 'package:morse_detect/services/translation/translation_settings_repository.dart';

void main() {
  group('TranslationSettingsRepository', () {
    test('defaults to off and preview mode', () async {
      final Map<String, String> store = <String, String>{};
      final TranslationSettingsRepository repo = TranslationSettingsRepository(
        reader: (String k) async => store[k],
        writer: (String k, String v) async {
          store[k] = v;
        },
      );

      await repo.load();
      expect(repo.settings.userLanguage, TranslationLanguage.off);
      expect(repo.settings.autoSendTranslatedTx, isFalse);
    });

    test('persists and reloads user language and auto-send toggle', () async {
      final Map<String, String> store = <String, String>{};
      final TranslationSettingsRepository repo1 = TranslationSettingsRepository(
        reader: (String k) async => store[k],
        writer: (String k, String v) async {
          store[k] = v;
        },
      );

      await repo1.save(
        const TranslationSettings(
          userLanguage: TranslationLanguage.japanese,
          autoSendTranslatedTx: true,
        ),
      );

      final TranslationSettingsRepository repo2 = TranslationSettingsRepository(
        reader: (String k) async => store[k],
        writer: (String k, String v) async {
          store[k] = v;
        },
      );
      await repo2.load();
      expect(repo2.settings.userLanguage, TranslationLanguage.japanese);
      expect(repo2.settings.autoSendTranslatedTx, isTrue);
    });

    test('recovers defaults when stored JSON is malformed', () async {
      final TranslationSettingsRepository repo = TranslationSettingsRepository(
        reader: (String _) async => '{broken json',
        writer: (String _, String _) async {},
      );

      await repo.load();
      expect(repo.settings.userLanguage, TranslationLanguage.off);
      expect(repo.settings.autoSendTranslatedTx, isFalse);
    });
  });
}
