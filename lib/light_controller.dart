import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bluetooth_search.dart' as bluetooth_search;
import 'light.dart';
import 'light_session.dart';

/// Finds lights, remembers them, and connects only to the ones being used.
class LightController extends ChangeNotifier {
  LightController(
    this._link, {
    this.searchBluetooth = bluetooth_search.searchBluetooth,
  }) {
    _states = _link.states.listen((event) {
      for (final session in _sessions.values) {
        if (session.light.address == event.$1) session.onState(event.$2);
      }
    });
  }

  static const _pollInterval = Duration(seconds: 5);
  static const _idleTime = Duration(seconds: 30);
  static const _searchTime = Duration(seconds: 8);

  final LightLink _link;
  final Stream<List<GoveeLight>> Function() searchBluetooth;
  late final StreamSubscription<void> _states;

  /// Every light discovered so far, by id. Kept between launches.
  final Map<String, GoveeLight> _lights = {};

  /// Connected lights, by id. One starts when the user opens or switches a
  /// light, and ends after [_idleTime] unless its page is open.
  final Map<String, LightSession> _sessions = {};
  final Map<String, Timer> _idleTimers = {};
  String? _openId;
  bool _loaded = false;

  /// Changes each time the app is shown or hidden.
  int _visit = 0;

  StreamSubscription<List<GoveeLight>>? _bluetoothSearch;
  Timer? _searchTimer;
  Timer? _pollTimer;
  String? _bluetoothError;
  bool _disposed = false;

  List<GoveeLight> get lights => _lights.values.toList();
  String? get bluetoothError => _bluetoothError;
  bool get searching => _searchTimer != null;

  /// The session of a connected (or connecting) light, or null.
  LightSession? session(String id) => _sessions[id];

  /// Call at launch and whenever the app returns to the foreground.
  Future<void> resume() async {
    final visit = ++_visit;
    await _load();
    // Hidden again in the meantime.
    if (_disposed || visit != _visit) return;
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _poll());
    for (final session in _sessions.values) {
      session.wake();
    }
    search();
  }

  void pause() {
    _visit++;
    _pollTimer?.cancel();
    _stopSearch();
    for (final id in _sessions.keys.toList()) {
      if (id != _openId) _disconnect(id);
    }
    _sessions[_openId]?.pause();
    // Lights accept one Bluetooth connection, so let other apps have it.
    _link.close();
  }

  /// Looks for lights nearby for a few seconds.
  void search() {
    if (searching || _disposed) return;
    _bluetoothError = null;
    _searchTimer = Timer(_searchTime, () {
      _stopSearch();
      _notify();
    });
    _notify();
    _bluetoothSearch = searchBluetooth().listen(
      (lights) => lights.forEach(_onLight),
      onError: (Object e) {
        _stopSearch();
        _bluetoothError = switch (e) {
          StateError(:final message) => message,
          TimeoutException() =>
            'Bluetooth isn\'t responding. Turn it off and on, then search '
                'again.',
          _ =>
            'Bluetooth search failed. In the phone\'s settings, allow '
                'Afterglow to find nearby devices, then search again.',
        };
        _notify();
      },
    );
  }

  void _stopSearch() {
    _searchTimer?.cancel();
    _searchTimer = null;
    _bluetoothSearch?.cancel();
    _bluetoothSearch = null;
  }

  /// Connects to [light], or keeps it connected for longer.
  LightSession connect(GoveeLight light) {
    var session = _sessions[light.id];
    if (session == null) {
      // Connecting is slower during a search.
      _stopSearch();
      session = LightSession(light, _link, _notify);
      _sessions[light.id] = session..wake();
      _notify();
    } else if (session.notAnswering) {
      session.wake();
    }
    _restartIdleTimer(light.id);
    return session;
  }

  /// Connects to [light] until [leave].
  void open(GoveeLight light) {
    _openId = light.id;
    connect(light);
  }

  /// Call when the opened light's page closes.
  void leave() {
    final id = _openId;
    _openId = null;
    if (id != null && _sessions.containsKey(id)) _restartIdleTimer(id);
  }

  void _restartIdleTimer(String id) {
    _idleTimers.remove(id)?.cancel();
    if (id == _openId) return;
    _idleTimers[id] = Timer(_idleTime, () {
      _disconnect(id);
      _notify();
    });
  }

  void _disconnect(String id) {
    _idleTimers.remove(id)?.cancel();
    _sessions.remove(id)?.dispose();
  }

  /// Names [light]. A blank name goes back to showing its model.
  void rename(GoveeLight light, String name) {
    final trimmed = name.trim();
    final renamed = light.withName(trimmed.isEmpty ? null : trimmed);
    _lights[light.id] = renamed;
    _sessions[light.id]?.light = renamed;
    _save();
    _notify();
  }

  /// Drops [light] from the list. It returns if a search finds it again.
  void forget(GoveeLight light) {
    _disconnect(light.id);
    _lights.remove(light.id);
    _save();
    _notify();
  }

  void _poll() {
    for (final session in _sessions.values) {
      session.poll();
    }
  }

  void _onLight(GoveeLight light) {
    if (_lights.containsKey(light.id)) return;
    _lights[light.id] = light;
    _save();
    _notify();
  }

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    for (final saved in prefs.getStringList('lights') ?? const <String>[]) {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      // Saved by an early version that also used Wi-Fi.
      if (json['bluetooth'] == false) continue;
      final light = GoveeLight.fromJson(json);
      _lights[light.id] = light;
    }
  }

  Future<void> _save() async {
    final saved = [for (final light in lights) jsonEncode(light.toJson())];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('lights', saved);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopSearch();
    _states.cancel();
    _pollTimer?.cancel();
    _sessions.keys.toList().forEach(_disconnect);
    _link.close();
    super.dispose();
  }
}
