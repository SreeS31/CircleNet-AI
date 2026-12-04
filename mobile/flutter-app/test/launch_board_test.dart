import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/core/network/myaaptha_api.dart';
import 'package:myaaptha_mobile/features/auth/models/auth_models.dart';
import 'package:myaaptha_mobile/features/shell/presentation/launch_board_screen.dart';

class BoardApi extends MyAapthaApi {
  BoardApi({this.admin = true})
      : super(AuthTokenBundle(
            tokenType: 'Bearer',
            accessToken: 'test',
            refreshToken: 'test',
            expiresIn: 900));
  final bool admin;
  bool loaded = false;
  Map<String, dynamic>? saved;
  final task = <String, dynamic>{
    'key': 'T1',
    'moduleKey': 'family',
    'title': 'Family tree export',
    'originalIdea': 'Export family tree',
    'brief': 'Export saved relationships',
    'acceptance': 'Verify export',
    'recommendations': '',
    'questions': '',
    'status': 'BACKLOG',
    'owner': 'Product',
    'priority': 'NORMAL',
    'version': 1
  };
  @override
  Future<Map<String, dynamic>> sessionProfile() async =>
      {'role': admin ? 'ADMIN' : 'USER'};
  @override
  Future<Map<String, dynamic>> launchBoard() async {
    loaded = true;
    return {
      'aiConfigured': false,
      'modules': [
        {
          'key': 'family',
          'name': 'Relationships',
          'summary': 'Family trees',
          'version': 1
        }
      ],
      'tasks': [task]
    };
  }

  @override
  Future<Map<String, dynamic>> analyzeLaunchIdea(String idea) async => {
        'mode': 'DUPLICATE',
        'notice': 'This task is already assigned.',
        'draft': task,
        'matches': [
          {'task': task, 'reason': 'Same request'}
        ]
      };
  @override
  Future<Map<String, dynamic>> saveLaunchTask(Map<String, dynamic> draft,
      {String? key}) async {
    saved = Map.of(draft);
    return {...draft, 'version': 2};
  }
}

void main() {
  testWidgets('coloured board and module status share recorded completion', (tester) async {
    final api = BoardApi();
    api.task['status'] = 'DONE';
    await tester.pumpWidget(MaterialApp(home: LaunchBoardScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('1 / 1 complete'), findsOneWidget);
    expect(find.text('Needs input'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Done'), 150,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Family tree export'), findsOneWidget);
    await tester.ensureVisible(find.text('Module status'));
    await tester.tap(find.text('Module status'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Relationships'));
    await tester.tap(find.text('Relationships'));
    await tester.pumpAndSettle();
    expect(find.text('Family tree export'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('members cannot load the launch board', (tester) async {
    final api = BoardApi(admin: false);
    await tester.pumpWidget(MaterialApp(home: LaunchBoardScreen(api: api)));
    await tester.pumpAndSettle();
    expect(api.loaded, isFalse);
    expect(
        find.textContaining('Administrator access required'), findsOneWidget);
  });
  testWidgets(
      'duplicate idea opens existing assignment instead of creating another',
      (tester) async {
    final api = BoardApi();
    await tester.pumpWidget(MaterialApp(home: LaunchBoardScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add idea'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Export family tree');
    await tester.tap(find.text('Refine & check'));
    await tester.pumpAndSettle();
    expect(find.text('This task is already assigned.'), findsOneWidget);
    expect(find.text('Separate task'), findsNothing);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Title'), findsOneWidget);
    expect(api.saved, isNull);
  });
}
