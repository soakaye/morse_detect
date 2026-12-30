import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morse_detect/constants/audio_constants.dart';
import 'package:morse_detect/constants/ui_strings.dart';

import 'test_constants.dart';

/// AST visitor enforcing zero non-obvious magic numbers and non-trivial inline
/// string literals outside `lib/constants/`, while permitting obvious values
/// such as small integers, unit doubles, and short punctuation/separators.
class _MagicLiteralVisitor extends RecursiveAstVisitor<void> {
  _MagicLiteralVisitor({
    required this.filePath,
    required this.lineInfo,
  });

  static const Set<int> _allowedIntegers = <int>{
    -1,
    0,
    1,
    2,
    3,
    4,
    8,
    10,
    16,
    100,
  };
  static const List<double> _allowedDoubles = <double>[
    -1.0,
    0.0,
    0.5,
    1.0,
    2.0,
    3.0,
    100.0,
  ];
  static final RegExp _alphanumericRegex = RegExp(r'[A-Za-z0-9]');

  final String filePath;
  final List<String> violations = <String>[];
  final dynamic lineInfo;

  static bool _isAllowedShortString(String value) {
    return value.length <= 2 && !_alphanumericRegex.hasMatch(value);
  }

  @override
  void visitImportDirective(ImportDirective node) {
    // Package/file URIs in import directives are language syntax, not magic literals.
  }

  @override
  void visitExportDirective(ExportDirective node) {
    // Export URIs are language syntax.
  }

  @override
  void visitPartDirective(PartDirective node) {
    // Part URIs are language syntax.
  }

  @override
  void visitPartOfDirective(PartOfDirective node) {
    // Part-of URIs are language syntax.
  }

  @override
  void visitIntegerLiteral(IntegerLiteral node) {
    if (!_allowedIntegers.contains(node.value)) {
      _recordViolation(node.offset, node.toSource());
    }
    super.visitIntegerLiteral(node);
  }

  @override
  void visitDoubleLiteral(DoubleLiteral node) {
    if (!_allowedDoubles.contains(node.value)) {
      _recordViolation(node.offset, node.toSource());
    }
    super.visitDoubleLiteral(node);
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    if (!_isAllowedShortString(node.value)) {
      _recordViolation(node.offset, node.toSource());
    }
    super.visitSimpleStringLiteral(node);
  }

  @override
  void visitInterpolationString(InterpolationString node) {
    if (!_isAllowedShortString(node.value)) {
      _recordViolation(node.offset, node.toSource());
    }
    super.visitInterpolationString(node);
  }

  void _recordViolation(int offset, String source) {
    final int line = (lineInfo.getLocation(offset).lineNumber as int);
    violations.add(
      '$filePath${UiStrings.colonSpace}$line${UiStrings.space}$source',
    );
  }
}

/// AST visitor measuring line spans of top-level functions and class methods
/// to catch overly long functions and `build()` methods.
class _FunctionLengthVisitor extends RecursiveAstVisitor<void> {
  _FunctionLengthVisitor({
    required this.filePath,
    required this.lineInfo,
    required this.ownerContext,
  });

  final String filePath;
  final dynamic lineInfo;
  final String ownerContext;
  final Map<String, int> oversized = <String, int>{};

  void _checkBody(String symbol, AstNode node) {
    final int startLine = lineInfo.getLocation(node.offset).lineNumber as int;
    final int endLine = lineInfo.getLocation(node.end).lineNumber as int;
    final int span = endLine - startLine + 1;
    if (span > TestConstants.maxFunctionLines) {
      oversized['$filePath::$symbol'] = span;
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _checkBody(node.name.lexeme, node);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final _FunctionLengthVisitor inner = _FunctionLengthVisitor(
      filePath: filePath,
      lineInfo: lineInfo,
      ownerContext: node.namePart.typeName.lexeme,
    );
    node.visitChildren(inner);
    oversized.addAll(inner.oversized);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final String prefix = ownerContext.isEmpty ? '' : '$ownerContext.';
    _checkBody('$prefix${node.name.lexeme}', node);
    super.visitMethodDeclaration(node);
  }
}

/// Temporary baseline for pre-existing files over [TestConstants.maxFileLines].
/// Entries may only shrink or be removed as files are decomposed.
const Map<String, int> _legacyFileLineBaselines = <String, int>{
  'lib/ui/controllers/analyze_controller.dart': 665,
  'lib/ui/widgets/transmit_tab.dart': 653,
  'lib/ui/controllers/conversation_controller.dart': 593,
  'lib/services/analysis_pipeline.dart': 569,
  'lib/ui/widgets/signal_charts_panel.dart': 554,
  'lib/ui/widgets/abbreviations_tab.dart': 540,
  'lib/services/morse/pulse_extractor.dart': 536,
  'lib/ui/widgets/morse_result_card.dart': 523,
  'lib/ui/widgets/advanced_params_panel.dart': 502,
};

/// Temporary baseline for pre-existing functions/methods over
/// [TestConstants.maxFunctionLines]. Entries may only shrink or be removed.
const Map<String, int> _legacyFunctionLineBaselines = <String, int>{
  'lib/services/analysis_pipeline.dart::AnalysisPipeline._verifyPulsesPitchAndHarmonics': 236,
  'lib/services/analysis_pipeline.dart::AnalysisPipeline.runSync': 90,
  'lib/services/audio/wav_codec.dart::WavCodec.decodeBytes': 126,
  'lib/services/audio/wav_codec.dart::WavCodec.encodeMonoPcm16': 92,
  'lib/services/dsp/spectrogram_builder.dart::SpectrogramBuilder.compute': 114,
  'lib/services/morse/abbreviation_service.dart::AbbreviationService._expandJapanese': 81,
  'lib/services/morse/morse_encoder.dart::MorseEncoder.encode': 143,
  'lib/services/morse/pulse_extractor.dart::PulseExtractor._estimateAdaptiveTiming': 116,
  'lib/services/morse/pulse_extractor.dart::PulseExtractor.classify': 108,
  'lib/services/morse/pulse_extractor.dart::PulseExtractor.extractRawPulses': 95,
  'lib/services/translation/conversation_translation_service.dart::ConversationTranslationService.translateForTransmit': 95,
  'lib/services/translation/romaji_to_katakana.dart::RomajiToKatakana.convert': 98,
  'lib/ui/controllers/conversation_controller.dart::ConversationController.decodeIncomingBuffer': 89,
  'lib/ui/theme/app_theme.dart::AppTheme._buildTheme': 81,
  'lib/ui/widgets/abbreviations_tab.dart::_AbbreviationsTabState._openEditorDialog': 136,
  'lib/ui/widgets/abbreviations_tab.dart::_AbbreviationsTabState.build': 250,
  'lib/ui/widgets/advanced_params_panel.dart::AdvancedParamsPanel.build': 396,
  'lib/ui/widgets/envelope_painter.dart::EnvelopePainter.paint': 143,
  'lib/ui/widgets/input_source_panel.dart::InputSourcePanel.build': 186,
  'lib/ui/widgets/morse_result_card.dart::_MorseResultCardState.build': 217,
  'lib/ui/widgets/pulse_timing_table.dart::PulseTimingTable.build': 97,
  'lib/ui/widgets/signal_charts_panel.dart::_SignalChartsPanelState._buildInteractiveCanvas': 110,
  'lib/ui/widgets/signal_charts_panel.dart::_SignalChartsPanelState.build': 105,
  'lib/ui/widgets/spectrogram_painter.dart::SpectrogramPainter.paint': 117,
  'lib/ui/widgets/transmit_tab.dart::_TransmitTabState._buildInputCard': 239,
  'lib/ui/widgets/transmit_tab.dart::_TransmitTabState._buildPreviewAndLampCard': 127,
  'lib/ui/widgets/waveform_painter.dart::WaveformPainter.paint': 130,
};

void main() {
  group('Project coding standards verification', () {
    test('enforces zero non-obvious magic numbers and literals in lib/', () {
      final Directory libDir = Directory(TestConstants.libDirName);
      final List<String> allViolations = <String>[];

      for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith(TestConstants.dartExtension)) {
          continue;
        }
        final String normalizedPath = entity.path.replaceAll(
          AudioConstants.windowsSeparator,
          AudioConstants.pathSeparator,
        );
        const String constantsSegment =
            '${AudioConstants.pathSeparator}${TestConstants.constantsDirSegment}${AudioConstants.pathSeparator}';
        if (normalizedPath.contains(constantsSegment)) {
          continue;
        }

        final String content = entity.readAsStringSync();
        final parsed = parseString(content: content, path: normalizedPath);
        final _MagicLiteralVisitor visitor = _MagicLiteralVisitor(
          filePath: normalizedPath,
          lineInfo: parsed.lineInfo,
        );
        parsed.unit.visitChildren(visitor);
        allViolations.addAll(visitor.violations);
      }

      expect(allViolations, isEmpty);
    });

    test('enforces English-only source files and documentation (except Wabun and JA strings)',
        () {
      final RegExp cjkPattern = RegExp(TestConstants.cjkRegexPattern);
      final List<String> violations = <String>[];

      final Directory libDir = Directory(TestConstants.libDirName);
      for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith(TestConstants.dartExtension)) {
          continue;
        }
        if (entity.path.endsWith(TestConstants.morseTablesFileName) ||
            entity.path.endsWith(TestConstants.abbreviationDefaultsFileName) ||
            entity.path.endsWith(TestConstants.uiStringsJaFileName)) {
          continue;
        }
        final String content = entity.readAsStringSync();
        if (cjkPattern.hasMatch(content)) {
          violations.add(entity.path);
        }
      }

      final File readme = File(TestConstants.readmeFileName);
      if (readme.existsSync()) {
        if (cjkPattern.hasMatch(readme.readAsStringSync())) {
          violations.add(readme.path);
        }
      }

      expect(violations, isEmpty);
    });

    test(
        'enforces modular file lengths (<= ${TestConstants.maxFileLines} lines outside lib/constants/ and shrinking legacy baseline)',
        () {
      final Directory libDir = Directory(TestConstants.libDirName);
      final List<String> violations = <String>[];

      for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith(TestConstants.dartExtension)) {
          continue;
        }
        final String normalizedPath = entity.path.replaceAll(
          AudioConstants.windowsSeparator,
          AudioConstants.pathSeparator,
        );
        const String constantsSegment =
            '${AudioConstants.pathSeparator}${TestConstants.constantsDirSegment}${AudioConstants.pathSeparator}';
        if (normalizedPath.contains(constantsSegment)) {
          continue;
        }
        final int lineCount = entity.readAsLinesSync().length;
        final int allowed = _legacyFileLineBaselines[normalizedPath] ??
            TestConstants.maxFileLines;
        if (lineCount > allowed) {
          violations.add('$normalizedPath: $lineCount lines (limit: $allowed)');
        }
      }

      expect(violations, isEmpty);
    });

    test(
        'enforces modular function lengths (<= ${TestConstants.maxFunctionLines} lines outside lib/constants/ and shrinking legacy baseline)',
        () {
      final Directory libDir = Directory(TestConstants.libDirName);
      final List<String> violations = <String>[];

      for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith(TestConstants.dartExtension)) {
          continue;
        }
        final String normalizedPath = entity.path.replaceAll(
          AudioConstants.windowsSeparator,
          AudioConstants.pathSeparator,
        );
        const String constantsSegment =
            '${AudioConstants.pathSeparator}${TestConstants.constantsDirSegment}${AudioConstants.pathSeparator}';
        if (normalizedPath.contains(constantsSegment)) {
          continue;
        }
        final String content = entity.readAsStringSync();
        final parsed = parseString(content: content, path: normalizedPath);
        final _FunctionLengthVisitor visitor = _FunctionLengthVisitor(
          filePath: normalizedPath,
          lineInfo: parsed.lineInfo,
          ownerContext: '',
        );
        parsed.unit.visitChildren(visitor);
        visitor.oversized.forEach((String key, int span) {
          final int allowed = _legacyFunctionLineBaselines[key] ??
              TestConstants.maxFunctionLines;
          if (span > allowed) {
            violations.add('$key: $span lines (limit: $allowed)');
          }
        });
      }

      expect(violations, isEmpty);
    });
  });
}
