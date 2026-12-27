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
  });
}
