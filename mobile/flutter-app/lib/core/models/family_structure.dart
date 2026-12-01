import 'network_models.dart';

/// Only recorded parent pairs are shared with siblings. Null co-parent links
/// never select one spouse arbitrarily.
class FamilyStructure {
  FamilyStructure(List<Relationship> rows, {int? selfId}) {
    int normalize(int? id) => id == null || id == selfId ? -1 : id;
    void link(Map<int, Set<int>> map, int a, int b) {
      if (a != b) (map[a] ??= {}).add(b);
    }

    void pair(int a, int b) {
      link(partners, a, b);
      link(partners, b, a);
    }

    final roles = <int, List<String>>{};
    final confirmed = <int>{};
    final siblings = <(int, int)>[];
    for (final row in rows) {
      final a = normalize(row.relativeToUserId),
          b = row.person.id,
          t = row.type.toLowerCase();
      if (const ['wife', 'husband', 'spouse'].contains(t)) {
        pair(a, b);
        explicitPairs.add(pairKey([a, b]));
      } else if (const [
        'son',
        'daughter',
        'child',
        'father',
        'mother',
        'parent'
      ].contains(t)) {
        final child = const ['father', 'mother', 'parent'].contains(t) ? a : b;
        final parent = child == a ? b : a;
        link(parents, child, parent);
        if (child == a) (roles[child] ??= []).add(t);
        if (row.coParentUserId != null) {
          link(parents, child, normalize(row.coParentUserId));
          confirmed.add(child);
        }
      } else if (const ['brother', 'sister', 'sibling'].contains(t)) {
        siblings.add((a, b));
      }
    }
    for (final entry in roles.entries) {
      if (entry.value.length == 2 &&
          entry.value.contains('father') &&
          entry.value.contains('mother')) { confirmed.add(entry.key); }
    }
    for (final (anchor, person) in siblings) {
      if (!parents.containsKey(person) &&
          confirmed.contains(anchor) &&
          parents[anchor]?.length == 2) { parents[person] = {...parents[anchor]!}; }
    }
    for (final entry in parents.entries) {
      final ids = entry.value.toList()..sort();
      for (final parent in ids) {
        link(children, parent, entry.key);
      }
      final key = pairKey(ids);
      (groups[key] ??= FamilyParentGroup(ids, [])).children.add(entry.key);
      if (ids.length == 2) pair(ids[0], ids[1]);
    }
  }
  static String pairKey(List<int> ids) => (ids.toList()..sort()).join(':');
  final parents = <int, Set<int>>{},
      children = <int, Set<int>>{},
      partners = <int, Set<int>>{};
  final groups = <String, FamilyParentGroup>{};
  final explicitPairs = <String>{};
}

class FamilyParentGroup {
  FamilyParentGroup(this.parents, this.children);
  final List<int> parents, children;
}
