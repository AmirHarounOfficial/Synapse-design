import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';

void main() {
  test('lucide icons compile', () => expect(LucideIcons.home, isA<IconData>()));
}
