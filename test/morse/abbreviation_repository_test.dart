import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/models/morse_language.dart';
import 'package:morse_detect/services/morse/abbreviation_repository.dart';

import '../test_constants.dart';

void main() {
  group('AbbreviationRepository', () {
    test('supports add, update, delete, persistence, JSON export/import, and reset',
        () async {
      final Map<String, String> memoryStore = <String, String>{};
      final AbbreviationRepository repo = AbbreviationRepository(
        reader: (String key) async => memoryStore[key],
        writer: (String key, String value) async {
          memoryStore[key] = value;
        },
      );

      final int initialCount = repo.entries.length;
      expect(initialCount, greaterThan(50));

      final added = await repo.addEntry(
        language: MorseLanguage.english,
        code: TestConstants.customCode,
        expansion: TestConstants.customExpansion,
        aliases: const <String>[TestConstants.customAlias],
      );
      expect(repo.entries.length, initialCount + 1);

      await repo.updateEntry(
        added.copyWith(expansion: TestConstants.customUpdatedExpansion),
      );
      final updatedMatch = repo.entries.firstWhere((e) => e.id == added.id);
      expect(updatedMatch.expansion, TestConstants.customUpdatedExpansion);

      // Verify persistence reloads the updated entry cleanly.
      final AbbreviationRepository reloaded = AbbreviationRepository(
        reader: (String key) async => memoryStore[key],
        writer: (String key, String value) async {
          memoryStore[key] = value;
        },
      );
      await reloaded.load();
      expect(
        reloaded.entries.any(
          (e) => e.expansion == TestConstants.customUpdatedExpansion,
        ),
        isTrue,
      );

      final String exported = reloaded.exportJson();
      await reloaded.deleteEntry(added.id);
      expect(reloaded.entries.length, initialCount);

      final int importedCount = await reloaded.importJson(exported);
      expect(importedCount, initialCount + 1);

      await reloaded.resetToDefaults();
      expect(reloaded.entries.length, initialCount);
    });

    test('throws FormatException on malformed JSON import', () async {
      final AbbreviationRepository repo = AbbreviationRepository(
        reader: (_) async => null,
        writer: (_, _) async {},
      );
      await expectLater(
        repo.importJson(TestConstants.malformedJson),
        throwsFormatException,
      );
    });
  });
}
