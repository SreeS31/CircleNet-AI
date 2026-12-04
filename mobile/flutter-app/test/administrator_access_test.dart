import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/core/network/myaaptha_api.dart';
import 'package:myaaptha_mobile/features/auth/models/auth_models.dart';
import 'package:myaaptha_mobile/features/shell/presentation/administrator_access_screen.dart';

class AccessApi extends MyAapthaApi {
  AccessApi({this.admin = false, this.verified = false, this.owner = false})
      : super(AuthTokenBundle(
            tokenType: 'Bearer',
            accessToken: 'test',
            refreshToken: 'test',
            expiresIn: 900));
  final bool admin, verified, owner;
  bool requested = false, completed = false;
  String? invitation;
  @override
  Future<Map<String, dynamic>> sessionProfile() async =>
      {'role': admin ? 'ADMIN' : 'USER'};
  @override
  Future<Map<String, dynamic>> administratorEnrollment() async => {
        'invited': true,
        'phoneVerified': verified,
        'admin': false,
        'username': 'Owner',
        'owner': owner
      };
  @override
  Future<Map<String, dynamic>> startAdministratorEnrollment() async {
    requested = true;
    return {'secret': 'JBSWY3DPEHPK3PXP'};
  }

  @override
  Future<void> completeAdministratorEnrollment(String code) async {
    completed = true;
  }

  @override
  Future<List<dynamic>> administrators() async => [];
  @override
  Future<void> inviteAdministrator(String account) async {
    invitation = account;
  }
}

void main() {
  testWidgets(
      'operator-approved owner can enroll with authenticator while phone stays unverified',
      (tester) async {
    final api = AccessApi(owner: true);
    await tester
        .pumpWidget(MaterialApp(home: AdministratorAccessScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Open phone verification'), findsNothing);
    await tester.tap(find.text('Get setup key'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.ensureVisible(find.text('Confirm and enable owner access'));
    await tester.tap(find.text('Confirm and enable owner access'));
    await tester.pumpAndSettle();
    expect(api.completed, isTrue);
    expect(find.text('Sign in as administrator'), findsOneWidget);
  });

  testWidgets('unverified invitation does not expose authenticator setup',
      (tester) async {
    final api = AccessApi();
    await tester
        .pumpWidget(MaterialApp(home: AdministratorAccessScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Open phone verification'), findsOneWidget);
    expect(find.text('Get setup key'), findsNothing);
    expect(api.requested, isFalse);
  });
  testWidgets('verified invitee confirms setup and is asked to sign in again',
      (tester) async {
    final api = AccessApi(verified: true);
    await tester
        .pumpWidget(MaterialApp(home: AdministratorAccessScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get setup key'));
    await tester.pumpAndSettle();
    expect(find.text('JBSWY3DPEHPK3PXP'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.ensureVisible(find.text('Confirm and enable Admin'));
    await tester.tap(find.text('Confirm and enable Admin'));
    await tester.pumpAndSettle();
    expect(api.completed, isTrue);
    expect(find.text('Sign in as administrator'), findsOneWidget);
    expect(find.text('JBSWY3DPEHPK3PXP'), findsNothing);
  });
  testWidgets('member cannot open administrator management', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: AdministratorAccessScreen(api: AccessApi(), admin: true)));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Administrator access required'), findsOneWidget);
  });
}
