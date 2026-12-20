import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:screen_backlights/govee_ble.dart';

class FakeRadio implements BleRadio {
  final List<List<int>> written = [];
  int attempts = 0;
  bool reachable = true;
  Completer<void>? _attempt;

  @override
  bool connected = false;

  @override
  Future<void> connect(void Function(List<int>) onReply) async {
    attempts++;
    if (!reachable) {
      final attempt = _attempt = Completer<void>();
      final timeout = Timer(const Duration(seconds: 10), () {
        if (!attempt.isCompleted) attempt.completeError('timed out');
      });
      try {
        await attempt.future;
      } finally {
        timeout.cancel();
      }
    }
    connected = true;
  }

  @override
  Future<void> write(List<int> packet) async => written.add(packet);

  @override
  Future<void> disconnect({bool now = false}) async {
    connected = false;
    final attempt = _attempt;
    if (now && attempt != null && !attempt.isCompleted) {
      attempt.completeError('canceled');
    }
  }
}

void main() {
  testWidgets('commands waiting on a failed connection are dropped', (
    tester,
  ) async {
    final radio = FakeRadio()..reachable = false;
    final ble = GoveeBle(radio: (_) => radio);
    for (var i = 1; i <= 30; i++) {
      ble.setBrightness('x', i);
    }
    ble.turn('x', true);
    await tester.pump(const Duration(seconds: 11));
    radio.reachable = true;
    await tester.pump(const Duration(minutes: 5));
    expect(radio.attempts, 1);
    expect(radio.written, isEmpty);

    ble.turn('x', false);
    await tester.pump();
    expect(radio.written, [
      govee([0x33, 0x01, 0]),
    ]);
  });

  testWidgets('closing cancels a connection attempt at once', (tester) async {
    final radio = FakeRadio()..reachable = false;
    final ble = GoveeBle(radio: (_) => radio)
      ..turn('x', true)
      ..setBrightness('x', 5);
    await tester.pump(const Duration(seconds: 1));
    radio.reachable = true;
    ble.close();
    await tester.pump(const Duration(minutes: 1));
    expect(radio.attempts, 1);
    expect(radio.written, isEmpty);
    expect(radio.connected, isFalse);
  });

  testWidgets('closing lets the last command out, then disconnects', (
    tester,
  ) async {
    final radio = FakeRadio();
    final ble = GoveeBle(radio: (_) => radio)..turn('x', true);
    await tester.pump();
    ble
      ..turn('x', false)
      ..release('x');
    await tester.pump();
    expect(radio.written.last, govee([0x33, 0x01, 0]));
    expect(radio.attempts, 1);
    expect(radio.connected, isFalse);

    // And it can be used again.
    ble.turn('x', true);
    await tester.pump();
    expect(radio.attempts, 2);
    expect(radio.written, hasLength(3));
  });

  test('odd replies are ignored', () {
    final replies = BleReplies();
    expect(replies.add([]), isNull);
    expect(replies.add([0xaa, 0x04]), isNull);
    expect(replies.add(List.filled(20, 0xff)), isNull);
    // Brightness before power: not enough to go on.
    expect(replies.add(govee([0xaa, 0x04, 50])), isNull);
  });

  test('packets are 20 bytes with a checksum', () {
    final on = govee([0x33, 0x01, 0x01]);
    expect(on, hasLength(20));
    expect(on.last, 0x33);
    expect(colorPacket(rgb: 0xFF8000).take(14), [
      0x33, 0x05, 0x15, 0x01, 0xFF, 0x80, 0, 0, 0, 0, 0, 0, 0xFF, 0x7F, //
    ]);
    expect(colorPacket(rgb: 0, kelvin: 2700).sublist(7, 9), [0x0A, 0x8C]);
  });

  test('replies add up to a state', () {
    final replies = BleReplies();
    expect(replies.add(govee([0xaa, 0x01, 0x01])), isNull);
    expect(replies.add(govee([0xaa, 0xa5, 0x01, 100, 1, 2, 3])), isNull);
    final state = replies.add(govee([0xaa, 0x04, 42]))!;
    expect(state.on, isTrue);
    expect(state.brightness, 42);
    expect(state.rgb, 0x010203);
  });
}
