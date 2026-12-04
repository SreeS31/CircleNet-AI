import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/core/models/family_perspective.dart';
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
  test('wife and child perspectives preserve recorded family connections', () {
    final rows = [
      row(2, 'Father'),
      row(3, 'Mother'),
      row(4, 'Brother'),
      row(5, 'Sister'),
      row(6, 'Wife'),
      row(7, 'Son', co: 6),
      row(8, 'Daughter', anchor: 4)
    ];
    final wife = familyPerspective(rows, reference: 6, selfGender: 'MALE');
    expect(wife[-1], 'Husband');
    expect(wife[2], 'Father-in-law');
    expect(wife[3], 'Mother-in-law');
    expect(wife[4], 'Brother-in-law');
    expect(wife[7], 'Son');
    final child = familyPerspective(rows, reference: 7, selfGender: 'MALE');
    expect(child[-1], 'Father');
    expect(child[6], 'Mother');
    expect(child[2], 'Grandfather');
    expect(child[4], 'Uncle');
    expect(child[8], 'Cousin');
    expect(familyPerspective(rows, reference: 2)[3], 'Co-parent');
    expect(FamilyStructure(rows).explicitPairs.contains('2:3'), false);
    expect(rows.first.type, 'Father');
  });
  test('multiple spouses do not reassign unknown or other-spouse children', () {
    final rows = [
      row(2, 'Wife'),
      row(3, 'Wife'),
      row(4, 'Son', co: 2),
      row(5, 'Daughter', co: 3),
      row(6, 'Son')
    ];
    final labels = familyPerspective(rows, reference: 2);
    expect(labels[4], 'Son');
    expect(labels[5], 'Spouse’s child');
    expect(labels[6], 'Spouse’s child');
    expect(FamilyStructure(rows).parents[6], {-1});
  });
  test('large trees, cycles, unknown genders and saved grandparents are safe',
      () {
    final rows = [
      row(2, 'Parent'),
      row(3, 'Friend'),
      row(4, 'Grandfather'),
      row(5, 'Son', anchor: 6),
      row(6, 'Son', anchor: 5)
    ];
    final labels = familyPerspective(rows);
    expect(labels[2], 'Parent');
    expect(labels[3], 'Connection');
    expect(labels[4], 'Grandfather');
    expect(labels.length, 6);
    final many = List.generate(
        600, (i) => row(i + 2, 'Son', anchor: i < 10 ? null : (i ~/ 10) + 2));
    expect(familyPerspective(many, reference: 333).length, 601);
  });
}
