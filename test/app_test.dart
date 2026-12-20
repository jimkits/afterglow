import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screen_backlights/light.dart';
import 'package:screen_backlights/light_controller.dart';
import 'package:screen_backlights/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stub_link.dart';

void main() {
  testWidgets('find a light, then control it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final link = StubLink();
    await tester.pumpWidget(
      AfterglowApp(
        controller: LightController(
          link,
          searchBluetooth: () => Stream.value(const [
            GoveeLight(id: 'a', sku: 'H0000', address: 'address-a'),
            GoveeLight(id: 'b', sku: 'H618A', address: 'address-b'),
          ]),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('H618A'), findsOneWidget);
    // Switching from the list, without opening the light.
    await tester.tap(find.byTooltip('Switch H0000'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.on, isTrue);
    expect(find.text('address-a'), findsOneWidget);
    await tester.tap(find.byTooltip('Turn off H0000'));
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.on, isFalse);

    await tester.tap(find.text('H0000'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Off'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.power_settings_new));
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.on, isTrue);
    expect(find.text('On'), findsOneWidget);

    await tester.tap(find.byType(Slider).first);
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.brightness, closeTo(50, 2));

    await tester.tap(find.byType(Slider).at(1));
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.rgb, 0x00FFFF);

    await tester.tap(find.text('Warm white'));
    await tester.pump(const Duration(seconds: 1));
    expect(link.state.kelvin, 2700);

    Future<void> rename(String name) async {
      await tester.tap(find.byTooltip('Name this light'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await rename(' TV ');
    expect(find.text('TV'), findsOneWidget);
    await rename('');
    expect(find.text('H0000'), findsOneWidget);
    await rename('TV');

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('H618A'), findsOneWidget);
    expect(find.text('H0000 · Bluetooth'), findsOneWidget);
    expect(find.byTooltip('Turn off TV'), findsOneWidget);

    // Finding it again keeps the name.
    await tester.pump(const Duration(seconds: 8));
    await tester.tap(find.byTooltip('Search again'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('TV'), findsOneWidget);
    expect(find.text('H0000'), findsNothing);

    await tester.tap(find.text('TV'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(PopupMenuButton<void>));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Forget this light'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('TV'), findsNothing);
    expect(find.text('H618A'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('with Bluetooth off, the search stops and says why', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      AfterglowApp(
        controller: LightController(
          StubLink(),
          searchBluetooth: () => Stream.error(StateError('Turn it on.')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Turn it on.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('No lights found'), findsNothing);
    final refresh = find.widgetWithIcon(IconButton, Icons.refresh);
    expect(tester.widget<IconButton>(refresh).onPressed, isNotNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the footer opens the license', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      AfterglowApp(
        controller: LightController(
          StubLink(),
          searchBluetooth: StubLink().search,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('License'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Free for personal'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Personal Uses'), 400);
    expect(find.textContaining('jimkits'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
