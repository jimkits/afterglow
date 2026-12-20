import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'light.dart';

final _goveeName = RegExp(r'^(ihoment|govee|gbk|gvh)', caseSensitive: false);
final _model = RegExp(r'H[0-9A-F]{4}', caseSensitive: false);

bool isGoveeName(String name) => _goveeName.hasMatch(name);

/// The model in a Bluetooth name, e.g. H6172 in "ihoment_H6172_1A2B".
String? modelFromName(String name) =>
    _model.firstMatch(name)?.group(0)?.toUpperCase();

/// Nearby Govee devices. This only looks; it never connects. Canceling the
/// subscription stops the search.
Stream<List<GoveeLight>> searchBluetooth() async* {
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
          if (isGoveeName(r.advertisementData.advName))
            GoveeLight(
              id: 'bluetooth:${r.device.remoteId.str}',
              sku:
                  modelFromName(r.advertisementData.advName) ??
                  r.advertisementData.advName,
              address: r.device.remoteId.str,
            ),
      ],
    );
  } finally {
    await FlutterBluePlus.stopScan();
  }
}
