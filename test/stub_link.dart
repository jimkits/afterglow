import 'dart:async';

import 'package:screen_backlights/light.dart';

/// Stands in for Bluetooth in tests: nothing is sent anywhere.
class StubLink implements LightLink {
  final _statesOut = StreamController<(String, LightState)>.broadcast();

  /// Changes sent by the app, including dropped ones.
  int changes = 0;

  /// How many upcoming changes to lose.
  int dropNext = 0;

  bool answering = true;

  int queries = 0;

  final List<String> released = [];

  void _apply(LightState next) {
    changes++;
    if (dropNext > 0) {
      dropNext--;
    } else {
      state = next;
    }
  }

  LightState state = const LightState(on: false, brightness: 80, rgb: 0xFF5000);

  @override
  Stream<(String, LightState)> get states => _statesOut.stream;
  @override
  void close() {}

  /// Finds one light, if it's answering.
  Stream<List<GoveeLight>> search() => Stream.value([
    if (answering)
      const GoveeLight(id: 'a', sku: 'H0000', address: 'address-a'),
  ]);

  @override
  void release(String address) => released.add(address);
  @override
  void requestState(String address) {
    queries++;
    if (answering) _statesOut.add((address, state));
  }

  @override
  void turn(String address, bool on) => _apply(state.copyWith(on: on));
  @override
  void setBrightness(String address, int percent) =>
      _apply(state.copyWith(brightness: percent));
  @override
  void setColor(String address, {required int rgb, int kelvin = 0}) =>
      _apply(state.copyWith(rgb: rgb, kelvin: kelvin));
}
