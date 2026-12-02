import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/core/models/network_models.dart';
import 'package:myaaptha_mobile/core/network/myaaptha_api.dart';
import 'package:myaaptha_mobile/features/auth/models/auth_models.dart';
import 'package:myaaptha_mobile/features/shell/presentation/relationship_edit_sheet.dart';

class EditApi extends MyAapthaApi {
  EditApi()
      : super(AuthTokenBundle(
            tokenType: 'Bearer',
            accessToken: 'test',
            refreshToken: 'test',
            expiresIn: 900));
  final requests = <Map<String, dynamic>>[];
  bool fail = false;
  @override
  Future<List<Relationship>> relationships() async => [];
  @override
  Future<List<Person>> relationshipParentOptions({int? parentUserId}) async =>
      [];
  @override
  Future<Relationship> updateRelationship(
      Relationship row, String type, String visibility,
      {int? coParentUserId,
      bool? otherParentUnknown,
      Map<String, dynamic>? details}) async {
    requests.add(details!);
    if (fail) throw Exception('Save failed; retry');
    return row;
  }
}

Relationship get row => Relationship(
    id: 1,
    type: 'Mother',
    person: Person(
        id: 2,
        displayName: 'Mother original',
        accountStatus: 'MANAGED',
        identityType: 'MANAGED',
        managedCategory: 'MEMORIAL',
        gender: 'FEMALE'),
    visibilityScope: 'RELATIVES',
    dateOfBirth: '1940-01-02',
    dateOfDeath: '2020-03-04',
    milestoneDate: '1960-05-06',
    deceased: true,
    canEditManagedProfile: true,
    notes: 'Original private note');
Future<void> open(WidgetTester tester, EditApi api) async {
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                  onPressed: () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      builder: (_) =>
                          RelationshipEditSheet(api: api, relationship: row)),
                  child: const Text('Open editor'))))));
  await tester.tap(find.text('Open editor'));
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'all contact fields and notes save; memorial checkbox and date clearing work',
      (tester) async {
    final api = EditApi();
    await open(tester, api);
    await enter(tester, 'Person name', 'Edited mother');
    await enter(tester, 'Mobile number', '+15555550123');
    await enter(tester, 'Email address', 'private@example.test');
    final clear = find.byTooltip('Clear date of birth');
    await tester.ensureVisible(clear);
    await tester.tap(clear);
    await tester.pumpAndSettle();
    final deceased = find.byType(CheckboxListTile);
    await tester.ensureVisible(deceased);
    await tester.tap(deceased);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(deceased).value, false);
    await tester.tap(deceased);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(deceased).value, true);
    await tester.tap(deceased);
    await tester.pumpAndSettle();
    await enter(tester, 'Notes', 'Edited private note');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Edit relationship'), findsNothing);
    expect(api.requests.single, containsPair('contactName', 'Edited mother'));
    expect(api.requests.single, containsPair('gender', 'FEMALE'));
    expect(api.requests.single, containsPair('contactPhone', '+15555550123'));
    expect(api.requests.single,
        containsPair('contactEmail', 'private@example.test'));
    expect(api.requests.single, containsPair('notes', 'Edited private note'));
    expect(api.requests.single, containsPair('dateOfBirth', ''));
    expect(api.requests.single, containsPair('dateOfDeath', ''));
    expect(api.requests.single, containsPair('managedCategory', 'OTHER'));
    expect(api.requests.single, containsPair('deceased', false));
    expect(tester.takeException(), isNull);
  });
  testWidgets('failed save keeps draft and permits retry without dismissing',
      (tester) async {
    final api = EditApi()..fail = true;
    await open(tester, api);
    await enter(tester, 'Person name', 'Keep draft');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Edit relationship'), findsOneWidget);
    expect(api.requests.single['contactName'], 'Keep draft');
    expect(
        tester
            .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Save changes'))
            .onPressed,
        isNotNull);
    api.fail = false;
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(api.requests.length, 2);
    expect(api.requests.last['contactName'], 'Keep draft');
    expect(find.text('Edit relationship'), findsNothing);
  });
}
