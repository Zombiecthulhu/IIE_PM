import 'package:flutter_test/flutter_test.dart';

import 'package:iie_pm/models/project.dart';

import 'test_helpers.dart';

void main() {
  group('Project.compareByJobNumberThenName', () {
    test('numeric runs are compared as numbers', () {
      final list = [
        mkProject(id: 1, projectNumber: '21-100', name: 'A'),
        mkProject(id: 2, projectNumber: '21-99', name: 'B'),
        mkProject(id: 3, projectNumber: '21-50', name: 'C'),
      ]..sort(Project.compareByJobNumberThenName);
      expect(list.map((p) => p.projectNumber).toList(),
          equals(['21-50', '21-99', '21-100']));
    });

    test('alpha prefixes group together and sort after pure-numeric', () {
      final list = [
        mkProject(id: 1, projectNumber: 'BCI-5005', name: 'A'),
        mkProject(id: 2, projectNumber: '25-125', name: 'B'),
        mkProject(id: 3, projectNumber: 'BCI-21', name: 'C'),
      ]..sort(Project.compareByJobNumberThenName);
      expect(list.first.projectNumber, '25-125');
      // BCI-21 should come before BCI-5005
      expect(list[1].projectNumber, 'BCI-21');
      expect(list[2].projectNumber, 'BCI-5005');
    });

    test('blank job numbers sort to the end, then by name', () {
      final list = [
        mkProject(id: 1, projectNumber: '', name: 'Zeta'),
        mkProject(id: 2, projectNumber: 'BCI-1', name: 'B'),
        mkProject(id: 3, projectNumber: '', name: 'Alpha'),
      ]..sort(Project.compareByJobNumberThenName);
      expect(list[0].projectNumber, 'BCI-1');
      // both blanks come last, sorted A→Z by name
      expect(list[1].name, 'Alpha');
      expect(list[2].name, 'Zeta');
    });
  });
}
