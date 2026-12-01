import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/core/models/family_structure.dart';
import 'package:myaaptha_mobile/core/models/network_models.dart';

Relationship row(int id, String type, {int? anchor, int? co}) => Relationship(
    id: id,
    type: type,
    person: Person(id: id, displayName: 'Person $id', accountStatus: 'MANAGED'),
    visibilityScope: 'RELATIVES',
    relativeToUserId: anchor,
    coParentUserId: co);
void main() {
  test('four siblings share confirmed parents and keep individual spouses', () {
    final graph = FamilyStructure([
      row(1, 'Father'),
      row(2, 'Mother'),
      row(3, 'Brother'),
      row(4, 'Sister'),
      row(5, 'Brother'),
      row(6, 'Wife', anchor: 3),
      row(7, 'Husband', anchor: 4),
      row(8, 'Wife', anchor: 5)
    ]);
    expect(graph.groups['1:2']!.children.toSet(), {-1, 3, 4, 5});
    expect(graph.partners[3], {6});
    expect(graph.children[-1], isNull);
  });
  test('two spouses keep separate children; unknown parent stays unassigned',
      () {
    final graph = FamilyStructure([
      row(1, 'Wife'),
      row(2, 'Wife'),
      row(3, 'Son', co: 1),
      row(4, 'Daughter', co: 2),
      row(5, 'Son')
    ]);
    expect(graph.groups['-1:1']!.children, [3]);
    expect(graph.groups['-1:2']!.children, [4]);
    expect(graph.groups['-1']!.children, [5]);
  });
  test('multiple parent roles never guess sibling parentage', () {
    final graph = FamilyStructure([
      row(1, 'Father'),
      row(2, 'Mother'),
      row(3, 'Mother'),
      row(4, 'Brother')
    ]);
    expect(graph.parents[4], isNull);
  });
  test('500 children are retained without duplicate membership', () {
    final graph = FamilyStructure([
      row(1, 'Wife'),
      for (var id = 2; id < 502; id++) row(id, 'Son', co: 1)
    ]);
    expect(graph.groups['-1:1']!.children.length, 500);
  });
}
