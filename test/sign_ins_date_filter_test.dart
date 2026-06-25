import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/models/field_sign_in.dart';

void main() {
  group('baserow788WorkDateCell', () {
    test('encodes local calendar day as UTC midnight ISO', () {
      final cell = baserow788WorkDateCell('2026-06-16');
      expect(cell, startsWith('2026-06-16T'));
      expect(cell.endsWith('Z'), isTrue);
    });
  });
}
