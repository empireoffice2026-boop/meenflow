import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/app_services.dart';
import 'package:meenflow/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_cloud.dart';

late AppServices app;
late FakePhone phone;

const phoneSize = Size(390, 844);
const desktopSize = Size(1440, 900);

Future<void> pumpApp(WidgetTester tester, {Size size = phoneSize}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  phone = FakePhone(demoServer());
  app = AppServices(phone);
  await tester.pumpWidget(app.provide(const MeenFlowApp()));
  await tester.pumpAndSettle();
}

Future<void> signIn(WidgetTester tester, String email,
    [String password = 'test-pass']) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'), password);
  await tester.ensureVisible(find.text('Sign In'));
  await tester.tap(find.text('Sign In'));
  await tester.pumpAndSettle();
}

Future<void> signOut(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Sign Out'));
  await tester.pumpAndSettle();
}

/// Adds someone with a role of their own to the company.
void addPerson(String uid, List<String> permissions) {
  final server = phone.server;
  server.passwords['$uid@x.test'] = (uid: uid, password: 'test-pass');
  server.docs['roles/role-$uid'] = {'name': uid, 'permissions': permissions};
  server.docs['members/$uid'] = {
    'companyId': 'nkk',
    'name': uid,
    'email': '$uid@x.test',
    'roleId': 'role-$uid',
    'billCode': uid.substring(0, 1).toUpperCase(),
    'active': true,
  };
  phone.online = true; // Fetches the new staff.
}

/// Every tab the signed-in person has, also those under More.
Future<List<String>> tabs(WidgetTester tester) async {
  if (find.byType(NavigationRail).evaluate().isNotEmpty) {
    return tester
        .widget<NavigationRail>(find.byType(NavigationRail))
        .destinations
        .map((d) => (d.label as Text).data!)
        .toList();
  }
  final bar = tester
      .widget<NavigationBar>(find.byType(NavigationBar))
      .destinations
      .cast<NavigationDestination>();
  if (bar.last.tooltip != 'More') return bar.map((d) => d.label).toList();
  await tester.tap(find.byTooltip('More'));
  await tester.pumpAndSettle();
  final rest = find
      .descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile))
      .evaluate()
      .map((e) => ((e.widget as ListTile).title! as Text).data!)
      .toList();
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
  return [...bar.take(bar.length - 1).map((d) => d.label), ...rest];
}

Future<void> openTab(WidgetTester tester, String label) async {
  Finder target;
  if (find.byType(NavigationRail).evaluate().isNotEmpty) {
    target = find.descendant(
        of: find.byType(NavigationRail), matching: find.text(label));
    await tester.ensureVisible(target);
  } else {
    final bar = find.byType(NavigationBar);
    target = find.descendant(of: bar, matching: find.byTooltip(label));
    if (target.evaluate().isEmpty) {
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      target = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.widgetWithText(ListTile, label));
    }
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, String label, String v) async {
  final f = find.widgetWithText(TextField, label).hitTestable();
  final field =
      f.evaluate().isEmpty ? find.widgetWithText(TextField, label) : f;
  await tester.ensureVisible(field.first);
  await tester.enterText(field.first, v);
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

/// Opens a field with a search box and picks [option].
Future<void> pick(WidgetTester tester, String label, String option) async {
  final field = find.ancestor(
      of: find.text(label), matching: find.byType(InputDecorator));
  await tester.ensureVisible(field.last);
  await tester.pumpAndSettle();
  await tester.tap(field.last);
  await tester.pumpAndSettle();
  await type(tester, 'Search $label', option);
  await tester.tap(find.widgetWithText(ListTile, option).last);
  await tester.pumpAndSettle();
}

/// The default test font is far wider than Roboto and reports false overflows.
Future<void> loadRoboto() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('$dir/Roboto-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
