import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'light.dart';

/// Which Bluetooth names belong to lights, from `lights.json` at the top of the
/// project.
class LightNames {
  LightNames({required List<String> prefixes, required String modelPattern})
    : _light = RegExp(
        '^(${prefixes.map(RegExp.escape).join('|')})',
        caseSensitive: false,
      ),
      _model = RegExp(modelPattern, caseSensitive: false) {
    // A blank prefix would make every Bluetooth device nearby a "light".
    if (prefixes.isEmpty || prefixes.any((p) => p.trim().isEmpty)) {
      throw const FormatException('lights.json: a name prefix is missing.');
    }
    if (_model.hasMatch('')) {
      throw const FormatException(
        'lights.json: modelPattern must match at least one character.',
      );
    }
  }

  factory LightNames.fromJson(Map<String, dynamic> json) => LightNames(
    prefixes: (json['namePrefixes'] as List).cast<String>(),
    modelPattern: json['modelPattern'] as String,
  );

  static Future<LightNames>? _bundled;

  /// The copy built into the app.
  static Future<LightNames> bundled() => _bundled ??= rootBundle
      .loadString('lights.json')
      .then((text) => LightNames.fromJson(jsonDecode(text)));

  final RegExp _light;
  final RegExp _model;

  bool isLight(String name) => _light.hasMatch(name);

  /// The model in a Bluetooth name, e.g. H6172 in "ihoment_H6172_1A2B".
  String? model(String name) =>
      _model.firstMatch(name)?.group(0)?.toUpperCase();
}

/// Nearby Govee devices. This only looks; it never connects. Canceling the
/// subscription stops the search.
Stream<List<GoveeLight>> searchBluetooth() async* {
  final names = await LightNames.bundled();
  if (!await FlutterBluePlus.isSupported) {
    throw StateError('This device has no Bluetooth, which Afterglow needs.');
  }
  final adapter = await FlutterBluePlus.adapterState
      .where(
        (s) =>
            s != BluetoothAdapterState.unknown &&
            s != BluetoothAdapterState.turningOn,
      )
      .first
      .timeout(const Duration(seconds: 3));
  if (adapter == BluetoothAdapterState.off) {
    throw StateError('Turn on Bluetooth, then search again.');
  }
  // Asks for the Bluetooth permission if needed.
  await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
  try {
    yield* FlutterBluePlus.scanResults.map(
      (results) => [
        for (final r in results)
          if (names.isLight(r.advertisementData.advName))
            GoveeLight(
              id: 'bluetooth:${r.device.remoteId.str}',
              sku:
                  names.model(r.advertisementData.advName) ??
                  r.advertisementData.advName,
              address: r.device.remoteId.str,
            ),
      ],
    );
  } finally {
    await FlutterBluePlus.stopScan();
  }
}
