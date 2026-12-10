import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A real, scannable QR code (ISO/IEC 18004), so the nurse at the gate and the
/// driver at the bus stop can scan the authorised person's code with the app's
/// scanner. No QR package is bundled, so this small encoder covers what the
/// pickup codes need: byte mode, error correction level M, versions 1 to 10
/// (up to 213 bytes). Based on the public algorithm used by Project Nayuki's
/// QR Code generator.
class QrMatrix {
  QrMatrix._(this.version, this.size, this._modules);

  final int version;
  final int size;
  final List<List<bool>> _modules;

  bool isDark(int x, int y) => _modules[y][x];

  // Error correction level M, versions 1..10.
  static const _eccPerBlock = [-1, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26];
  static const _numBlocks = [-1, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5];
  static const _formatBitsM = 0;

  /// Encodes [text] as UTF-8. Throws [ArgumentError] when it is too long.
  factory QrMatrix.encode(String text) {
    final data = utf8.encode(text);
    for (var ver = 1; ver <= 10; ver++) {
      final capacityBits = _numDataCodewords(ver) * 8;
      final countBits = ver < 10 ? 8 : 16;
      final used = 4 + countBits + data.length * 8;
      if (used <= capacityBits) return _build(ver, data, countBits, capacityBits);
    }
    throw ArgumentError('Text too long for a pickup QR code');
  }

  static QrMatrix _build(int ver, List<int> data, int countBits, int capacityBits) {
    // Bit stream: mode (byte = 0100), length, data, terminator, padding.
    final bits = <int>[];
    void append(int value, int len) {
      for (var i = len - 1; i >= 0; i--) {
        bits.add((value >> i) & 1);
      }
    }

    append(0x4, 4);
    append(data.length, countBits);
    for (final b in data) {
      append(b, 8);
    }
    append(0, math.min(4, capacityBits - bits.length));
    append(0, (8 - bits.length % 8) % 8);
    for (var pad = 0xEC; bits.length < capacityBits; pad ^= 0xEC ^ 0x11) {
      append(pad, 8);
    }
    final codewords = List<int>.filled(bits.length ~/ 8, 0);
    for (var i = 0; i < bits.length; i++) {
      codewords[i >> 3] |= bits[i] << (7 - (i & 7));
    }

    final size = ver * 4 + 17;
    final q = _Builder(ver, size);
    q.drawFunctionPatterns();
    q.drawCodewords(_addEccAndInterleave(ver, codewords));

    // Pick the mask with the lowest penalty.
    var bestMask = 0;
    var bestPenalty = 1 << 30;
    for (var mask = 0; mask < 8; mask++) {
      q.applyMask(mask);
      q.drawFormatBits(mask);
      final p = q.penalty();
      if (p < bestPenalty) {
        bestPenalty = p;
        bestMask = mask;
      }
      q.applyMask(mask); // undo (XOR)
    }
    q.applyMask(bestMask);
    q.drawFormatBits(bestMask);
    return QrMatrix._(ver, size, q.modules);
  }

  static int _numRawDataModules(int ver) {
    var result = (16 * ver + 128) * ver + 64;
    if (ver >= 2) {
      final numAlign = ver ~/ 7 + 2;
      result -= (25 * numAlign - 10) * numAlign - 55;
      if (ver >= 7) result -= 36;
    }
    return result;
  }

  static int _numDataCodewords(int ver) => _numRawDataModules(ver) ~/ 8 - _eccPerBlock[ver] * _numBlocks[ver];

  static List<int> _addEccAndInterleave(int ver, List<int> data) {
    final numBlocks = _numBlocks[ver];
    final blockEccLen = _eccPerBlock[ver];
    final rawCodewords = _numRawDataModules(ver) ~/ 8;
    final numShortBlocks = numBlocks - rawCodewords % numBlocks;
    final shortBlockLen = rawCodewords ~/ numBlocks;

    final divisor = reedSolomonDivisor(blockEccLen);
    final blocks = <List<int>>[];
    var k = 0;
    for (var i = 0; i < numBlocks; i++) {
      final datLen = shortBlockLen - blockEccLen + (i < numShortBlocks ? 0 : 1);
      final dat = data.sublist(k, k + datLen);
      k += datLen;
      final ecc = reedSolomonRemainder(dat, divisor);
      if (i < numShortBlocks) dat.add(0);
      blocks.add([...dat, ...ecc]);
    }

    final result = <int>[];
    for (var i = 0; i < blocks[0].length; i++) {
      for (var j = 0; j < blocks.length; j++) {
        if (i != shortBlockLen - blockEccLen || j >= numShortBlocks) result.add(blocks[j][i]);
      }
    }
    return result;
  }

  static int _mul(int x, int y) {
    var z = 0;
    for (var i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
    }
    return z & 0xFF;
  }

  @visibleForTesting
  static List<int> reedSolomonDivisor(int degree) {
    final result = List<int>.filled(degree, 0);
    result[degree - 1] = 1;
    var root = 1;
    for (var i = 0; i < degree; i++) {
      for (var j = 0; j < result.length; j++) {
        result[j] = _mul(result[j], root);
        if (j + 1 < result.length) result[j] ^= result[j + 1];
      }
      root = _mul(root, 0x02);
    }
    return result;
  }

  @visibleForTesting
  static List<int> reedSolomonRemainder(List<int> data, List<int> divisor) {
    final result = List<int>.filled(divisor.length, 0, growable: true);
    for (final b in data) {
      final factor = b ^ result.removeAt(0);
      result.add(0);
      for (var i = 0; i < result.length; i++) {
        result[i] ^= _mul(divisor[i], factor);
      }
    }
    return result;
  }
}

class _Builder {
  _Builder(this.version, this.size)
      : modules = List.generate(size, (_) => List<bool>.filled(size, false)),
        isFunction = List.generate(size, (_) => List<bool>.filled(size, false));

  final int version;
  final int size;
  final List<List<bool>> modules;
  final List<List<bool>> isFunction;

  void _set(int x, int y, bool dark) {
    modules[y][x] = dark;
    isFunction[y][x] = true;
  }

  void drawFunctionPatterns() {
    for (var i = 0; i < size; i++) {
      _set(6, i, i % 2 == 0);
      _set(i, 6, i % 2 == 0);
    }
    _finder(3, 3);
    _finder(size - 4, 3);
    _finder(3, size - 4);

    final align = _alignmentPositions();
    final n = align.length;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        if ((i == 0 && j == 0) || (i == 0 && j == n - 1) || (i == n - 1 && j == 0)) continue;
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            _set(align[i] + dx, align[j] + dy, math.max(dx.abs(), dy.abs()) != 1);
          }
        }
      }
    }
    drawFormatBits(0);
    _drawVersion();
  }

  void _finder(int x, int y) {
    for (var dy = -4; dy <= 4; dy++) {
      for (var dx = -4; dx <= 4; dx++) {
        final dist = math.max(dx.abs(), dy.abs());
        final xx = x + dx, yy = y + dy;
        if (xx >= 0 && xx < size && yy >= 0 && yy < size) _set(xx, yy, dist != 2 && dist != 4);
      }
    }
  }

  List<int> _alignmentPositions() {
    if (version == 1) return const [];
    final numAlign = version ~/ 7 + 2;
    final step = (version * 8 + numAlign * 3 + 5) ~/ (numAlign * 4 - 4) * 2;
    final result = <int>[6];
    for (var pos = size - 7; result.length < numAlign; pos -= step) {
      result.insert(1, pos);
    }
    return result;
  }

  void drawFormatBits(int mask) {
    final data = QrMatrix._formatBitsM << 3 | mask;
    var rem = data;
    for (var i = 0; i < 10; i++) {
      rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    }
    final bits = (data << 10 | rem) ^ 0x5412;
    bool bit(int i) => ((bits >> i) & 1) != 0;

    for (var i = 0; i <= 5; i++) {
      _set(8, i, bit(i));
    }
    _set(8, 7, bit(6));
    _set(8, 8, bit(7));
    _set(7, 8, bit(8));
    for (var i = 9; i < 15; i++) {
      _set(14 - i, 8, bit(i));
    }
    for (var i = 0; i < 8; i++) {
      _set(size - 1 - i, 8, bit(i));
    }
    for (var i = 8; i < 15; i++) {
      _set(8, size - 15 + i, bit(i));
    }
    _set(8, size - 8, true);
  }

  void _drawVersion() {
    if (version < 7) return;
    var rem = version;
    for (var i = 0; i < 12; i++) {
      rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
    }
    final bits = version << 12 | rem;
    for (var i = 0; i < 18; i++) {
      final dark = ((bits >> i) & 1) != 0;
      final a = size - 11 + i % 3, b = i ~/ 3;
      _set(a, b, dark);
      _set(b, a, dark);
    }
  }

  void drawCodewords(List<int> data) {
    var i = 0;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < size; vert++) {
        for (var j = 0; j < 2; j++) {
          final x = right - j;
          final upward = ((right + 1) & 2) == 0;
          final y = upward ? size - 1 - vert : vert;
          if (!isFunction[y][x] && i < data.length * 8) {
            modules[y][x] = ((data[i >> 3] >> (7 - (i & 7))) & 1) != 0;
            i++;
          }
        }
      }
    }
  }

  void applyMask(int mask) {
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (isFunction[y][x]) continue;
        final invert = switch (mask) {
          0 => (x + y) % 2 == 0,
          1 => y % 2 == 0,
          2 => x % 3 == 0,
          3 => (x + y) % 3 == 0,
          4 => (x ~/ 3 + y ~/ 2) % 2 == 0,
          5 => x * y % 2 + x * y % 3 == 0,
          6 => (x * y % 2 + x * y % 3) % 2 == 0,
          _ => ((x + y) % 2 + x * y % 3) % 2 == 0,
        };
        if (invert) modules[y][x] = !modules[y][x];
      }
    }
  }

  /// Simplified penalty (runs, 2x2 blocks, dark balance); any mask is valid,
  /// this only helps scanners.
  int penalty() {
    var result = 0;
    for (var a = 0; a < size; a++) {
      var runRow = 1, runCol = 1;
      for (var b = 1; b < size; b++) {
        if (modules[a][b] == modules[a][b - 1]) {
          runRow++;
          if (runRow == 5) result += 3;
          if (runRow > 5) result++;
        } else {
          runRow = 1;
        }
        if (modules[b][a] == modules[b - 1][a]) {
          runCol++;
          if (runCol == 5) result += 3;
          if (runCol > 5) result++;
        } else {
          runCol = 1;
        }
      }
    }
    var dark = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (modules[y][x]) dark++;
        if (x + 1 < size && y + 1 < size) {
          final c = modules[y][x];
          if (c == modules[y][x + 1] && c == modules[y + 1][x] && c == modules[y + 1][x + 1]) result += 3;
        }
      }
    }
    final total = size * size;
    final k = (((dark * 20 - total * 10).abs() + total - 1) ~/ total) - 1;
    return result + math.max(0, k) * 10;
  }
}

/// Paints a [QrMatrix] with a 4-module quiet zone on white.
class QrCodeView extends StatelessWidget {
  const QrCodeView({super.key, required this.data, this.size = 220});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    QrMatrix? matrix;
    try {
      matrix = QrMatrix.encode(data);
    } catch (_) {
      matrix = null;
    }
    if (matrix == null) {
      return SizedBox(width: size, height: size, child: const Center(child: Icon(Icons.error_outline)));
    }
    return Semantics(
      label: 'QR code',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _QrPainter(matrix)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.matrix);

  final QrMatrix matrix;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 4;
    final cells = matrix.size + quiet * 2;
    final cell = size.width / cells;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final dark = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (var y = 0; y < matrix.size; y++) {
      for (var x = 0; x < matrix.size; x++) {
        if (matrix.isDark(x, y)) {
          canvas.drawRect(
            Rect.fromLTWH((x + quiet) * cell, (y + quiet) * cell, cell + 0.5, cell + 0.5),
            dark,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.matrix != matrix;
}
