import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'light.dart';

/// Builds a 20-byte Govee packet: the bytes, zero padding, then an XOR checksum.
List<int> govee(List<int> bytes) {
  final packet = List.filled(20, 0)..setRange(0, bytes.length, bytes);
  packet[19] = packet.take(19).fold(0, (sum, b) => sum ^ b);
  return packet;
}

/// Sets every segment to one color or white temperature.
List<int> colorPacket({required int rgb, int kelvin = 0}) {
  List<int> channels(int c) => [c >> 16 & 0xff, c >> 8 & 0xff, c & 0xff];
  return govee([
    0x33, 0x05, 0x15, 0x01, //
    ...channels(kelvin == 0 ? rgb : 0xFFFFFF),
    kelvin >> 8, kelvin & 0xff,
    ...channels(kelvin == 0 ? 0 : whiteRgb(kelvin)),
    0xff, 0x7f, // which segments: all
  ]);
}

/// Collects a light's separate replies into one state.
class BleReplies {
  bool? _on;
  int? _brightness;
  int? rgb;
  int kelvin = 0;

  /// Returns the full state once the reply to the last query arrives.
  LightState? add(List<int> p) {
    if (p.length != 20 || p[0] != 0xaa) return null;
    switch (p[1]) {
      case 0x01:
        _on = p[2] == 1;
      case 0xa5 when p[2] == 1:
        // Segments, each as level, r, g, b. The first stands for them all.
        rgb ??= p[4] << 16 | p[5] << 8 | p[6];
      case 0x04:
        _brightness = p[2].clamp(1, 100);
        final on = _on;
        if (on == null) return null;
        return LightState(
          on: on,
          brightness: _brightness!,
          rgb: rgb ?? 0xFFFFFF,
          kelvin: kelvin,
        );
    }
    return null;
  }
}

/// Govee's undocumented Bluetooth protocol, for strips with color segments.
class GoveeBle implements LightLink {
  GoveeBle({this.radio = _LibraryRadio.new});

  final BleRadio Function(String address) radio;
  final _states = StreamController<(String, LightState)>.broadcast();
  final Map<String, _Connection> _connections = {};

  _Connection _to(String address) => _connections.putIfAbsent(
    address,
    () => _Connection(radio(address), (state) => _states.add((address, state))),
  );

  @override
  Stream<(String, LightState)> get states => _states.stream;

  @override
  void close() {
    for (final connection in _connections.values) {
      connection.close();
    }
  }

  @override
  void release(String address) => _connections[address]?.close();

  @override
  void requestState(String address) => _to(address).requestState();

  @override
  void turn(String address, bool on) => _to(address).turn(on);

  @override
  void setBrightness(String address, int percent) =>
      _to(address).setBrightness(percent);

  @override
  void setColor(String address, {required int rgb, int kelvin = 0}) =>
      _to(address).setColor(rgb: rgb, kelvin: kelvin);
}

/// The Bluetooth link to one light, apart so tests can replace it.
abstract interface class BleRadio {
  bool get connected;
  Future<void> connect(void Function(List<int>) onReply);
  Future<void> write(List<int> packet);

  /// With [now], also cancels a connection attempt that's under way.
  Future<void> disconnect({bool now = false});
}

/// One light's connection, kept open since connecting is the slow part.
class _Connection {
  _Connection(this._radio, this._onState);

  final BleRadio _radio;
  final void Function(LightState) _onState;

  bool _connecting = false;
  BleReplies _state = BleReplies();
  Future<void> _queue = Future.value();

  /// Goes up when a connection fails or closes. Commands from before that may
  /// still use an open connection, but never make a new one: by then they're
  /// old, and the light would switch by surprise.
  int _round = 0;

  void close() {
    _round++;
    if (_connecting) {
      _connecting = false;
      _radio.disconnect(now: true).catchError(_log);
    }
    _queue = _queue.then((_) => _radio.disconnect()).catchError(_log);
  }

  void requestState() {
    // Don't pile up requests behind a slow connection.
    if (_connecting) return;
    _send(
      () => [
        govee([0xaa, 0x01]),
        if (_state.rgb == null) govee([0xaa, 0xa5, 0x01]),
        govee([0xaa, 0x04]),
      ],
    );
  }

  void turn(bool on) => _send(
    () => [
      govee([0x33, 0x01, on ? 1 : 0]),
    ],
  );

  void setBrightness(int percent) => _send(
    () => [
      govee([0x33, 0x04, percent.clamp(1, 100)]),
    ],
  );

  void setColor({required int rgb, int kelvin = 0}) => _send(() {
    // Reported back from here on: the light can't report a temperature.
    _state
      ..rgb = rgb
      ..kelvin = kelvin;
    return [colorPacket(rgb: rgb, kelvin: kelvin)];
  });

  void _send(List<List<int>> Function() packets) {
    final round = _round;
    _queue = _queue.then((_) async {
      try {
        if (!_radio.connected) {
          if (round != _round) return;
          await _connect();
          if (round != _round) return;
        }
        for (final packet in packets()) {
          await _radio.write(packet);
        }
      } catch (e) {
        // The light shows as not answering, and the next poll reconnects.
        _round++;
        _log(e);
      }
    });
  }

  Future<void> _connect() async {
    _connecting = true;
    final state = _state = BleReplies();
    try {
      await _radio.connect((reply) {
        final complete = state.add(reply);
        if (complete != null) _onState(complete);
      });
    } finally {
      _connecting = false;
    }
  }

  static void _log(Object e) => debugPrint('Bluetooth: $e');
}

class _LibraryRadio implements BleRadio {
  _LibraryRadio(String address) : _device = BluetoothDevice.fromId(address);

  static final _write = Guid('00010203-0405-0607-0809-0a0b0c0d2b11');
  static final _notify = Guid('00010203-0405-0607-0809-0a0b0c0d2b10');

  final BluetoothDevice _device;
  BluetoothCharacteristic? _control;
  StreamSubscription<List<int>>? _replies;

  @override
  bool get connected => _control != null && _device.isConnected;

  @override
  Future<void> connect(void Function(List<int>) onReply) async {
    _control = null;
    await _replies?.cancel();
    // Nonprofit covers personal use; see the license note in the README.
    await _device.connect(
      license: License.nonprofit,
      timeout: const Duration(seconds: 10),
    );
    final all = [
      for (final service in await _device.discoverServices())
        ...service.characteristics,
    ];
    BluetoothCharacteristic find(Guid id) => all.firstWhere(
      (c) => c.characteristicUuid == id,
      orElse: () => throw StateError('Not a light this app knows.'),
    );
    final notify = find(_notify);
    _replies = notify.onValueReceived.listen(onReply);
    await notify.setNotifyValue(true);
    _control = find(_write);
  }

  @override
  Future<void> write(List<int> packet) {
    final control = _control!;
    return control.write(
      packet,
      withoutResponse: control.properties.writeWithoutResponse,
    );
  }

  @override
  Future<void> disconnect({bool now = false}) async {
    if (!now) {
      _control = null;
      await _replies?.cancel();
    }
    await _device.disconnect(queue: !now);
  }
}
