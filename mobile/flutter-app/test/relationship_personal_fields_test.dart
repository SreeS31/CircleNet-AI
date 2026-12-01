import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myaaptha_mobile/core/network/api_client.dart';
import 'package:myaaptha_mobile/core/network/myaaptha_api.dart';
import 'package:myaaptha_mobile/core/models/network_models.dart';
import 'package:myaaptha_mobile/features/auth/models/auth_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myaaptha_mobile/features/shell/presentation/relationship_personal_fields.dart';
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('both relationship APIs send gender and birth date and preserve dates during edits',()async{
  SharedPreferences.setMockInitialValues({});final requests=<http.Request>[];
  final api=MyAapthaApi(AuthTokenBundle(tokenType:'Bearer',accessToken:'fixture',refreshToken:'fixture',expiresIn:900),client:ApiClient(baseUrl:'https://api.test',httpClient:MockClient((request)async{
   requests.add(request);final payload=jsonDecode(request.body) as Map<String,dynamic>;
   return http.Response(jsonEncode({...payload,'id':9,'person':{'id':2,'displayName':'Parent','accountStatus':'MANAGED','gender':payload['gender']}}),200,headers:{'content-type':'application/json'});
  })));
  final person=Person(id:2,displayName:'Parent',accountStatus:'ACTIVE');
  await api.addRelationship(person,'Mother','RELATIVES',gender:'FEMALE',dateOfBirth:'1960-02-04');
  expect(jsonDecode(requests.last.body)['gender'],'FEMALE');expect(jsonDecode(requests.last.body)['dateOfBirth'],'1960-02-04');
  final saved=await api.addPersonRelationship(fullName:'Parent',type:'Mother',visibility:'RELATIVES',relativeToUserId:1,gender:'FEMALE',dateOfBirth:'1960-02-04');
  expect(jsonDecode(requests.last.body)['gender'],'FEMALE');expect(saved.dateOfBirth,'1960-02-04');expect(saved.person.gender,'FEMALE');
  await api.updateRelationship(saved,'Mother','FRIENDS');expect(jsonDecode(requests.last.body)['dateOfBirth'],'1960-02-04');
 });
 testWidgets('relationship gender and date can be selected and date cleared',(tester)async{
  String? gender,birth;
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:StatefulBuilder(builder:(context,setState)=>RelationshipPersonalFields(gender:gender,dateOfBirth:birth,onGenderChanged:(v)=>setState(()=>gender=v),onDateOfBirthChanged:(v)=>setState(()=>birth=v))))));
  await tester.tap(find.byType(DropdownButtonFormField<String>));await tester.pumpAndSettle();await tester.tap(find.text('Female').last);await tester.pumpAndSettle();expect(gender,'FEMALE');
  await tester.tap(find.byType(TextFormField));await tester.pumpAndSettle();await tester.tap(find.byTooltip('Switch to input'));await tester.pumpAndSettle();
  await tester.enterText(find.descendant(of:find.byType(DatePickerDialog),matching:find.byType(TextField)),'02/04/1960');await tester.tap(find.text('OK'));await tester.pumpAndSettle();expect(birth,'1960-02-04');
  await tester.tap(find.byTooltip('Clear date of birth'));await tester.pumpAndSettle();expect(birth,isNull);expect(tester.takeException(),isNull);
 });
}
