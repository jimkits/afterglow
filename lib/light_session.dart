import 'dart:async';

import 'light.dart';

enum _Field { power, brightness, color }

/// Controls one light.
///
/// Delivery isn't guaranteed, so changes show immediately, then get checked
/// against the light's real state and resent if they were lost.
class LightSession {
  LightSession(this.light, this._link, this._onChange);

  static const _sendInterval = Duration(milliseconds: 100);
  static const _confirmDelay = Duration(milliseconds: 600);
  static const _maxResends = 2;

  /// How long a light can stay silent before it counts as not answering.
  static const _patience = Duration(seconds: 12);

  /// How many polls pass between tries when a light isn't answering.
  static const _slowPoll = 6;

  GoveeLight light;
  final LightLink _link;
  final void Function() _onChange;

  LightState? _state;
  bool _paused = true;
  bool _notAnswering = false;
  bool _toggleWhenKnown = false;

  final Set<_Field> _unsent = {};
  final Set<_Field> _unconfirmed = {};
  bool _confirming = false;
  int _resends = 0;
  int _skippedPolls = 0;

  Timer? _sendTimer;
  Timer? _confirmTimer;
  Timer? _silenceTimer;

  /// Null unless the light has told us recently.
  LightState? get state => _state;
  bool get notAnswering => _notAnswering;

  /// A power tap is waiting for the light to connect.
  bool get togglePending => _toggleWhenKnown;

  /// Tries to reach the light now.
  void wake() {
    _paused = false;
    _notAnswering = false;
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _query();
  }

  /// Call regularly: it notices outside changes and keeps the light connected.
  void poll() {
    if (_notAnswering && ++_skippedPolls < _slowPoll) return;
    _skippedPolls = 0;
    _query();
  }

  /// Sends anything outstanding and goes quiet until [wake].
  void pause() {
    if (_unsent.isNotEmpty) _flush();
    _paused = true;
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _forget();
  }

  /// Drops what we knew and any change still under way. Anything could have
  /// happened to the light by the next time it answers, so neither a tap nor an
  /// old state may carry over.
  void _forget() {
    _sendTimer?.cancel();
    _sendTimer = null;
    _confirmTimer?.cancel();
    _unsent.clear();
    _unconfirmed.clear();
    _confirming = false;
    _toggleWhenKnown = false;
    _state = null;
  }

  void dispose() {
    pause();
    _link.release(light.address);
  }

  /// Switches the light over, connecting first if its state isn't known yet.
  void togglePower() {
    final state = _state;
    if (state != null) {
      setPower(!state.on);
      return;
    }
    _toggleWhenKnown = true;
    wake();
    _onChange();
  }

  void setPower(bool on) => _change(_Field.power, (s) => s.copyWith(on: on));

  void setBrightness(int percent) =>
      _change(_Field.brightness, (s) => s.copyWith(brightness: percent));

  void setColor(int rgb) =>
      _change(_Field.color, (s) => s.copyWith(rgb: rgb, kelvin: 0));

  void setWhite(int kelvin) =>
      _change(_Field.color, (s) => s.copyWith(kelvin: kelvin));

  void _change(_Field field, LightState Function(LightState) update) {
    final state = _state;
    if (state == null) return;
    _state = update(state);
    _unsent.add(field);
    _resends = 0;
    _onChange();
    // Dragging a slider produces far more changes than the light can take.
    if (_sendTimer == null) _flush();
  }

  void _flush() {
    final address = light.address;
    final state = _state!;
    if (_unsent.contains(_Field.power)) _link.turn(address, state.on);
    if (_unsent.contains(_Field.brightness)) {
      _link.setBrightness(address, state.brightness);
    }
    if (_unsent.contains(_Field.color)) {
      _link.setColor(address, rgb: state.rgb, kelvin: state.kelvin);
    }
    _unconfirmed.addAll(_unsent);
    _unsent.clear();
    _sendTimer = Timer(_sendInterval, () {
      _sendTimer = null;
      if (_unsent.isNotEmpty) _flush();
    });
    _confirming = false;
    _confirmTimer?.cancel();
    _confirmTimer = Timer(_confirmDelay, () {
      _confirming = true;
      _query();
    });
  }

  void _query() {
    if (!_notAnswering) {
      _silenceTimer ??= Timer(_patience, () {
        _notAnswering = true;
        _forget();
        _onChange();
      });
    }
    _link.requestState(light.address);
  }

  void onState(LightState reported) {
    if (_paused) return;
    _notAnswering = false;
    _silenceTimer?.cancel();
    _silenceTimer = null;
    final changing =
        _unsent.isNotEmpty || (_unconfirmed.isNotEmpty && !_confirming);
    if (!changing) {
      if (_unconfirmed.isNotEmpty &&
          !_matches(reported) &&
          _resends < _maxResends) {
        _resends++;
        _unsent.addAll(_unconfirmed);
        _flush();
      } else {
        _unconfirmed.clear();
        _confirming = false;
        _state = reported;
      }
    }
    if (_toggleWhenKnown) {
      _toggleWhenKnown = false;
      togglePower();
    }
    _onChange();
  }

  bool _matches(LightState reported) {
    final wanted = _state!;
    return _unconfirmed.every(
      (field) => switch (field) {
        _Field.power => reported.on == wanted.on,
        _Field.brightness =>
          (reported.brightness - wanted.brightness).abs() <= 1,
        _Field.color =>
          wanted.kelvin != 0
              ? reported.kelvin == wanted.kelvin
              : reported.rgb == wanted.rgb && reported.kelvin == 0,
      },
    );
  }
}
