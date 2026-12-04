import 'family_structure.dart';
import 'network_models.dart';

/// View-only kinship; a shared child does not assert that two parents married.
Map<int, String> familyPerspective(List<Relationship> rows,
    {int reference = -1, int? selfId, String? selfGender}) {
  final family = FamilyStructure(rows, selfId: selfId),
      links = <int, List<(int, String)>>{},
      gender = <int, String>{-1: (selfGender ?? '').toUpperCase()};
  void link(int a, int b, String step) {
    if (a != b && family.known.contains(a) && family.known.contains(b)) {
      (links[a] ??= []).add((b, step));
    }
  }

  for (final row in rows) {
    var g = (row.person.gender ?? '').toUpperCase();
    if (g.isEmpty || g == 'UNSPECIFIED') {
      final role = row.type.toLowerCase();
      g = ['father', 'brother', 'husband', 'son', 'grandfather'].contains(role)
          ? 'MALE'
          : ['mother', 'sister', 'wife', 'daughter', 'grandmother']
                  .contains(role)
              ? 'FEMALE'
              : '';
    }
    gender[row.person.id] = g;
  }
  for (final entry in family.parents.entries) {
    for (final parent in entry.value) {
      link(entry.key, parent, 'U');
      link(parent, entry.key, 'D');
    }
  }
  for (final entry in family.partners.entries) {
    for (final partner in entry.value) {
      link(
          entry.key,
          partner,
          family.explicitPairs
                  .contains(FamilyStructure.pairKey([entry.key, partner]))
              ? 'S'
              : 'C');
    }
  }
  for (final row in rows) {
    final anchor =
        row.relativeToUserId == null || row.relativeToUserId == selfId
            ? -1
            : row.relativeToUserId!;
    if (['grandfather', 'grandmother', 'grandparent']
        .contains(row.type.toLowerCase())) {
      link(anchor, row.person.id, 'UU');
      link(row.person.id, anchor, 'DD');
    }
    if (['grandson', 'granddaughter', 'grandchild']
        .contains(row.type.toLowerCase())) {
      link(anchor, row.person.id, 'DD');
      link(row.person.id, anchor, 'UU');
    }
    if (['brother', 'sister', 'sibling'].contains(row.type.toLowerCase())) {
      final a = row.relativeToUserId == null || row.relativeToUserId == selfId
          ? -1
          : row.relativeToUserId!;
      link(a, row.person.id, 'B');
      link(row.person.id, a, 'B');
    }
  }
  String choose(int id, String male, String female, String neutral) =>
      gender[id] == 'MALE'
          ? male
          : gender[id] == 'FEMALE'
              ? female
              : neutral;
  String label(int id, String path) {
    if (path.isEmpty) return id == -1 ? 'You' : 'Selected person';
    if (path == 'C') return 'Co-parent';
    if (path == 'U') return choose(id, 'Father', 'Mother', 'Parent');
    if (path == 'D') return choose(id, 'Son', 'Daughter', 'Child');
    if (path == 'S') return choose(id, 'Husband', 'Wife', 'Spouse');
    if (['B', 'UD'].contains(path)) {
      return choose(id, 'Brother', 'Sister', 'Sibling');
    }
    if (RegExp(r'^U{2,}$').hasMatch(path)) {
      return List.filled(path.length - 2, 'Great-').join() +
          choose(id, 'Grandfather', 'Grandmother', 'Grandparent');
    }
    if (RegExp(r'^D{2,}$').hasMatch(path)) {
      return List.filled(path.length - 2, 'Great-').join() +
          choose(id, 'Grandson', 'Granddaughter', 'Grandchild');
    }
    if (['UB', 'UUD'].contains(path)) {
      return choose(id, 'Uncle', 'Aunt', 'Parent’s sibling');
    }
    if (['BD', 'UDD'].contains(path)) {
      return choose(id, 'Nephew', 'Niece', 'Sibling’s child');
    }
    if (['UBD', 'UUDD'].contains(path)) return 'Cousin';
    if (path == 'SU') {
      return choose(id, 'Father-in-law', 'Mother-in-law', 'Parent-in-law');
    }
    if (path == 'DS') {
      return choose(id, 'Son-in-law', 'Daughter-in-law', 'Child’s spouse');
    }
    if (['BS', 'SB', 'UDS', 'SUD'].contains(path)) {
      return choose(id, 'Brother-in-law', 'Sister-in-law', 'Sibling-in-law');
    }
    if (path == 'US') return 'Parent’s spouse';
    if (path == 'SD') return 'Spouse’s child';
    if (path == 'DB') return 'Child’s sibling';
    if (path == 'CU') return 'Co-parent’s parent';
    if (path == 'CD') return 'Co-parent’s child';
    if (path == 'SUU') {
      return choose(
          id, 'Grandfather-in-law', 'Grandmother-in-law', 'Grandparent-in-law');
    }
    return 'Extended family';
  }

  final labels = <int, String>{},
      seen = <int>{reference},
      queue = <(int, String)>[(reference, '')];
  for (var i = 0; i < queue.length; i++) {
    final (id, path) = queue[i];
    labels[id] = label(id, path);
    for (final (next, step) in links[id] ?? <(int, String)>[]) {
      if (seen.add(next)) queue.add((next, path + step));
    }
  }
  for (final id in family.known) {
    labels.putIfAbsent(id, () => 'Connection');
  }
  return labels;
}
