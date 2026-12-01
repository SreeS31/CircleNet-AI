import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/core/models/network_models.dart';
import 'package:myaaptha_mobile/features/shell/presentation/family_parent_choice.dart';

void main() {
  final options = [
    for (var id = 1; id <= 2; id++)
      Person(id: id, displayName: 'Partner $id', accountStatus: 'MANAGED')
  ];
  for (final count in [0, 1]) {
    testWidgets('no selector for $count partners', (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: FamilyParentChoice(
                  options: options.take(count).toList(),
                  value: null,
                  onChanged: (_) {}))));
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    });
  }
  testWidgets('multiple partners allow a specific parent or explicit unknown',
      (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
                builder: (context, setState) => FamilyParentChoice(
                    options: options,
                    value: selected,
                    onChanged: (v) => setState(() => selected = v))))));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partner 2').last);
    await tester.pumpAndSettle();
    expect(selected, '2');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parent not specified').last);
    await tester.pumpAndSettle();
    expect(selected, 'unknown');
  });
}
