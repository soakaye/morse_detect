import 'dart:math' as math;

/// Shared mathematical and numeric constants to avoid inline magic numbers.
abstract final class MathConstants {
  /// Integer constants.
  static const int intMinusOne = -1;
  static const int intOne = 1;
  static const int intTwo = 2;
  static const int intThree = 3;
  static const int intFour = 4;
  static const int intFive = 5;
  static const int intSix = 6;
  static const int intSeven = 7;
  static const int intEight = 8;
  static const int intTen = 10;
  static const int intTwelve = 12;
  static const int intSixteen = 16;
  static const int intTwentyFour = 24;
  static const int intThirtyTwo = 32;
  static const int intByteMask = 0xFF;
  static const int intBitShift8 = 8;
  static const int intBitShift16 = 16;
  static const int intBitShift24 = 24;
  static const int intMaxByte = 255;

  /// Floating-point constants.
  static const double doubleMinusOne = -1.0;
  static const double doubleQuarter = 0.25;
  static const double doubleHalf = 0.5;
  static const double doubleOne = 1.0;
  static const double doubleTwo = 2.0;
  static const double doubleThree = 3.0;
  static const double doubleFour = 4.0;
  static const double doubleSeven = 7.0;
  static const double doubleTen = 10.0;
  static const double doubleOneHundred = 100.0;
  static const double doubleOneThousand = 1000.0;

  /// Angular and logarithmic constants.
  static const double twoPi = math.pi * doubleTwo;
  static const double halfPi = math.pi * doubleHalf;
  static const double logBase10Scale = 10.0;
  static const double logEpsilon = 1e-12;
  static const double normEpsilon = 1e-9;

  /// Time conversion constants.
  static const double millisecondsPerSecond = 1000.0;
  static const int microsecondsPerMillisecond = 1000;
  static const int millisecondsPerSecondInt = 1000;

  /// Decimal formatting precision counts.
  static const int decimalsZero = 0;
  static const int decimalsOne = 1;
  static const int decimalsTwo = 2;
  static const int decimalsThree = 3;
}
