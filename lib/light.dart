import 'dart:async';

/// A Govee light, reached over Bluetooth.
class GoveeLight {
  const GoveeLight({
    required this.id,
    required this.sku,
    required this.address,
    this.name,
  });

  factory GoveeLight.fromJson(Map<String, dynamic> json) => GoveeLight(
    id: json['id'] as String,
    sku: json['sku'] as String,
    address: json['address'] as String,
    name: json['name'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'sku': sku,
    'address': address,
    'name': ?name,
  };

  final String id;
  final String sku;

  /// Its Bluetooth device id.
  final String address;

  /// What the user calls it, if they chose to name it.
  final String? name;

  String get label => name ?? sku;

  GoveeLight withName(String? name) =>
      GoveeLight(id: id, sku: sku, address: address, name: name);
}

/// The way of talking to lights, apart so tests can replace it. Commands don't report failure: callers watch
/// [states] to see what the light really did.
abstract interface class LightLink {
  /// What lights report, with the address each report came from.
  Stream<(String, LightState)> get states;

  void close();

  /// Lets go of one light's connection, if it has one.
  void release(String address);
  void requestState(String address);
  void turn(String address, bool on);
  void setBrightness(String address, int percent);
  void setColor(String address, {required int rgb, int kelvin = 0});
}

/// An RGB approximation (0xRRGGBB) of a white temperature.
int whiteRgb(int kelvin) {
  final t = ((kelvin - 2000) / 7000).clamp(0.0, 1.0);
  int mix(int warm, int cool) => (warm + (cool - warm) * t).round();
  return mix(0xFF, 0xD6) << 16 | mix(0xB1, 0xE4) << 8 | mix(0x5C, 0xFF);
}

class LightState {
  const LightState({
    required this.on,
    required this.brightness,
    required this.rgb,
    this.kelvin = 0,
  });

  final bool on;

  /// 1 to 100.
  final int brightness;

  /// 0xRRGGBB.
  final int rgb;

  /// White temperature, or 0 when the light is showing [rgb].
  final int kelvin;

  LightState copyWith({bool? on, int? brightness, int? rgb, int? kelvin}) =>
      LightState(
        on: on ?? this.on,
        brightness: brightness ?? this.brightness,
        rgb: rgb ?? this.rgb,
        kelvin: kelvin ?? this.kelvin,
      );
}
