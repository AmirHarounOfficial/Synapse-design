import 'package:flutter_test/flutter_test.dart';
import 'package:schookeep/core/utils/validators.dart';
import 'package:schookeep/data/models/auth_user.dart';
import 'package:schookeep/data/models/medication.dart';

void main() {
  group('Jordan phone numbers', () {
    test('mobiles 077 / 078 / 079 pass in local and international form', () {
      expect(Validators.isValidJordanMobile('0791234567'), isTrue);
      expect(Validators.isValidJordanMobile('+962 78 123 4567'), isTrue);
      expect(Validators.isValidJordanMobile('00962771234567'), isTrue);
    });

    test('other numbers fail', () {
      expect(Validators.isValidJordanMobile('0761234567'), isFalse);
      expect(Validators.isValidJordanMobile('+966501234567'), isFalse);
      expect(Validators.isValidJordanMobile('12345'), isFalse);
    });

    test('landlines count as phones but not as mobiles', () {
      expect(Validators.isValidJordanPhone('06 555 0100'), isTrue);
      expect(Validators.isValidJordanMobile('065550100'), isFalse);
    });

    test('normalises to the form the server checks', () {
      expect(Validators.normalizeJordanMobile('+962 79 123 4567'), '0791234567');
      expect(Validators.normalizeJordanMobile('00962791234567'), '0791234567');
    });
  });

  test('national number is 10 digits', () {
    expect(Validators.isValidNationalId('9901234567'), isTrue);
    expect(Validators.isValidNationalId('99012345'), isFalse);
  });

  group('roles', () {
    test('each of the three roles has its own home and area', () {
      AuthUser user(String role) => AuthUser(id: 1, name: 'x', email: 'x@y.jo', role: role);
      expect(user('nurse').homeRoute, '/nurse/dashboard');
      expect(user('parent').routePrefix, '/parent');
      expect(user('bus_driver').routePrefix, '/bus');
      expect(user('principal').homeRoute, '/login');
    });
  });

  group('medication hand-off', () {
    test('a pending medication waits for the parent, then the nurse', () {
      final m = Medication.fromJson({'id': 1, 'student_id': 2, 'name': 'Salbutamol', 'status': 'pending', 'awaiting': 'parent'});
      expect(m.awaitsParent, isTrue);
      expect(m.canBeGiven, isFalse);
      final n = Medication.fromJson({'id': 1, 'student_id': 2, 'name': 'Salbutamol', 'status': 'pending', 'awaiting': 'nurse', 'parent_authorized_at': '2026-12-10T08:00:00Z', 'prescription_document_id': 5});
      expect(n.awaitsNurse, isTrue);
      expect(n.parentAuthorized && n.hasPrescription, isTrue);
    });
  });
}
