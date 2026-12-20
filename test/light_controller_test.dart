import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:screen_backlights/bluetooth_search.dart';
import 'package:screen_backlights/light.dart';
import 'package:screen_backlights/light_controller.dart';
import 'package:screen_backlights/light_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stub_link.dart';

// testWidgets is used for its fake clock; tester.pump moves time along.
void main() {
  late StubLink link;
  late LightController controller;
  late LightSession session;

  Future<void> connect(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    link = StubLink();
    controller = LightController(link, searchBluetooth: link.search)..resume();
    await tester.pump(const Duration(seconds: 4));
    session = controller.connect(controller.lights.single);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('reads the state of a discovered light', (tester) async {
    await connect(tester);
    expect(session.light.sku, 'H0000');
    expect(session.state!.on, isFalse);
    expect(session.state!.brightness, 80);
    controller.dispose();
  });

  testWidgets('resends a change the light never got', (tester) async {
    await connect(tester);
    link.dropNext = 1;
    session.setPower(true);
    await tester.pump(const Duration(milliseconds: 300));
    expect(link.state.on, isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.on, isTrue);
    expect(link.changes, 2);
    controller.dispose();
  });

  testWidgets('limits how often a dragged slider sends', (tester) async {
    await connect(tester);
    for (var i = 1; i <= 50; i++) {
      session.setBrightness(i);
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.brightness, 50);
    expect(link.changes, lessThan(12));
    controller.dispose();
  });

  testWidgets('notices when the light stops answering', (tester) async {
    await connect(tester);
    link.answering = false;
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(session.notAnswering, isTrue);
    controller.dispose();
  });

  testWidgets('remembers lights after a restart, until forgotten', (
    tester,
  ) async {
    await connect(tester);
    controller.rename(controller.lights.single, 'TV');
    await tester.pump();
    controller.dispose();
    LightController restart() {
      final away = StubLink()..answering = false;
      return LightController(away, searchBluetooth: away.search)..resume();
    }

    controller = restart();
    await tester.pump(const Duration(seconds: 1));
    expect(controller.lights.single.sku, 'H0000');
    expect(controller.lights.single.name, 'TV');
    // Opening the app doesn't connect to anything.
    expect(controller.session('a'), isNull);
    controller.forget(controller.lights.single);
    await tester.pump(const Duration(seconds: 8));
    controller.dispose();
    controller = restart();
    await tester.pump(const Duration(seconds: 8));
    expect(controller.lights, isEmpty);
    controller.dispose();
  });

  testWidgets('disconnects when idle, unless the page is open', (tester) async {
    await connect(tester);
    final light = controller.lights.single;
    await tester.pump(const Duration(seconds: 20));
    controller.connect(light).togglePower();
    await tester.pump(const Duration(seconds: 20));
    expect(controller.session('a'), isNotNull);
    await tester.pump(const Duration(seconds: 11));
    expect(controller.session('a'), isNull);
    expect(link.released, ['address-a']);

    controller.open(light);
    await tester.pump(const Duration(minutes: 5));
    expect(controller.session('a'), isNotNull);
    controller.pause();
    await controller.resume();
    expect(controller.session('a'), isNotNull);
    controller.leave();
    await tester.pump(const Duration(seconds: 31));
    expect(controller.session('a'), isNull);

    controller.connect(light);
    controller.pause();
    expect(controller.session('a'), isNull);
    controller.dispose();
  });

  testWidgets('a power tap waits for the light, but not for long', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    link = StubLink();
    controller = LightController(link, searchBluetooth: link.search)..resume();
    await tester.pump(const Duration(seconds: 1));
    final light = controller.lights.single;
    expect(controller.session(light.id), isNull);
    link.answering = false;
    session = controller.connect(light)..togglePower();
    expect(session.togglePending, isTrue);
    link.answering = true;
    await tester.pump(const Duration(seconds: 6));
    expect(link.state.on, isTrue);

    controller.forget(light);
    link.answering = false;
    session = controller.connect(light)..togglePower();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(session.togglePending, isFalse);
    link.answering = true;
    await tester.pump(const Duration(seconds: 60));
    expect(link.state.on, isTrue);
    controller.dispose();
  });

  testWidgets('loads lights saved by the version that also used Wi-Fi', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'lights': [
        '{"id":"w","sku":"H0000","address":"192.0.2.1","bluetooth":false}',
        '{"id":"b","sku":"H618A","address":"x","bluetooth":true,"name":"TV"}',
      ],
    });
    link = StubLink()..answering = false;
    controller = LightController(link, searchBluetooth: link.search)..resume();
    await tester.pump(const Duration(seconds: 9));
    expect(controller.lights.single.id, 'b');
    expect(controller.lights.single.name, 'TV');
    controller.dispose();
  });

  // Regressions: each of these once switched a light, or showed a wrong state.

  testWidgets('an undelivered change is not sent when the light returns', (
    tester,
  ) async {
    await connect(tester);
    controller.open(controller.lights.single);
    link
      ..answering = false
      ..dropNext = 99;
    session.setPower(true);
    await tester.pump(const Duration(seconds: 13));
    expect(session.notAnswering, isTrue);
    expect(session.state, isNull);
    link
      ..answering = true
      ..dropNext = 0;
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(session.state!.on, isFalse);
    expect(link.state.on, isFalse);
    controller.dispose();
  });

  testWidgets('leaving right after a change sends it, then starts fresh', (
    tester,
  ) async {
    await connect(tester);
    controller.open(controller.lights.single);
    session
      ..setBrightness(10)
      ..setPower(true);
    controller.pause();
    expect(link.state.on, isTrue);
    expect(session.state, isNull);
    await tester.pump(const Duration(minutes: 10));
    link.state = const LightState(on: false, brightness: 20, rgb: 0);
    controller.resume();
    await tester.pump(const Duration(seconds: 1));
    expect(session.state!.on, isFalse);
    session.setBrightness(50);
    await tester.pump(const Duration(seconds: 3));
    expect(link.state.on, isFalse);
    expect(link.state.brightness, 50);
    controller.dispose();
  });

  testWidgets('hiding the app while it is still opening keeps it quiet', (
    tester,
  ) async {
    await connect(tester);
    controller.open(controller.lights.single);
    controller.pause();
    controller.resume();
    controller.pause();
    await tester.pump();
    final queries = link.queries;
    await tester.pump(const Duration(minutes: 1));
    expect(link.queries, queries);
    expect(controller.searching, isFalse);
    controller.dispose();
  });

  testWidgets('switching a silent light checks its real state first', (
    tester,
  ) async {
    await connect(tester);
    final light = controller.lights.single;
    controller.open(light);
    session.setPower(true);
    await tester.pump(const Duration(seconds: 1));
    link.answering = false;
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
    controller.leave();
    link
      ..state = const LightState(on: false, brightness: 20, rgb: 0)
      ..answering = true;
    controller.connect(light).togglePower();
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.on, isTrue);
    controller.dispose();
  });

  test('the app finds lights.json', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final names = await LightNames.bundled();
    expect(names.isLight('Govee_H618A_1A2B'), isTrue);
  });

  test('refuses settings that would list every device', () {
    LightNames make(List<String> prefixes, [String model = 'H[0-9]{4}']) =>
        LightNames(prefixes: prefixes, modelPattern: model);
    expect(() => make([]), throwsFormatException);
    expect(() => make(['Govee', '']), throwsFormatException);
    expect(() => make(['Govee', '  ']), throwsFormatException);
    expect(() => make(['Govee'], 'H?'), throwsFormatException);
    expect(make(['Govee']).isLight('Galaxy Buds'), isFalse);
  });

  test('recognizes Govee Bluetooth names, using lights.json', () {
    final json = jsonDecode(File('lights.json').readAsStringSync());
    final names = LightNames.fromJson(json as Map<String, dynamic>);
    expect(names.isLight('ihoment_H6172_1A2B'), isTrue);
    expect(names.isLight('GBK_H618A_1A2B'), isTrue);
    expect(names.isLight('Galaxy Buds'), isFalse);
    expect(names.model('Govee_H6199_99FF'), 'H6199');
    expect(names.model('ihoment_light'), isNull);
  });
}
