import 'package:flutter/material.dart';

import 'light.dart';

const _whites = {2700: 'Warm white', 4000: 'Neutral white', 6500: 'Cool white'};

/// An on-screen approximation of a white temperature.
Color whiteColor(int kelvin) => Color(0xFF000000 | whiteRgb(kelvin));

class ColorControls extends StatefulWidget {
  const ColorControls({
    super.key,
    required this.state,
    required this.onColor,
    required this.onWhite,
  });

  final LightState state;
  final ValueChanged<int> onColor;
  final ValueChanged<int> onWhite;

  @override
  State<ColorControls> createState() => _ColorControlsState();
}

class _ColorControlsState extends State<ColorControls> {
  // Kept here because RGB loses the hue once saturation reaches zero.
  late HSVColor _hsv = _fromState();

  HSVColor _fromState() =>
      HSVColor.fromColor(Color(0xFF000000 | widget.state.rgb)).withValue(1);

  static int _rgb(HSVColor color) => color.toColor().toARGB32() & 0xFFFFFF;

  @override
  void didUpdateWidget(ColorControls old) {
    super.didUpdateWidget(old);
    if (widget.state.rgb != old.state.rgb && widget.state.rgb != _rgb(_hsv)) {
      _hsv = _fromState();
    }
  }

  void _pick(HSVColor color) {
    setState(() => _hsv = color);
    widget.onColor(_rgb(color));
  }

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Color', style: titles),
        _GradientSlider(
          label: 'Hue',
          value: _hsv.hue / 360,
          colors: [
            for (var h = 0; h <= 360; h += 60)
              HSVColor.fromAHSV(1, h % 360, 1, 1).toColor(),
          ],
          onChanged: (v) => _pick(
            HSVColor.fromAHSV(1, (v * 360).clamp(0, 359), _hsv.saturation, 1),
          ),
        ),
        _GradientSlider(
          label: 'Saturation',
          value: _hsv.saturation,
          colors: [Colors.white, _hsv.withSaturation(1).toColor()],
          onChanged: (v) => _pick(_hsv.withSaturation(v)),
        ),
        const SizedBox(height: 16),
        Text('White', style: titles),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: kelvin, value: name) in _whites.entries)
              ChoiceChip(
                avatar: CircleAvatar(backgroundColor: whiteColor(kelvin)),
                showCheckmark: false,
                label: Text(name),
                selected: widget.state.kelvin == kelvin,
                onSelected: (_) => widget.onWhite(kelvin),
              ),
          ],
        ),
      ],
    );
  }
}

class _GradientSlider extends StatelessWidget {
  const _GradientSlider({
    required this.label,
    required this.value,
    required this.colors,
    required this.onChanged,
  });

  final String label;
  final double value;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 14,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            gradient: LinearGradient(colors: colors),
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: Colors.transparent,
            inactiveTrackColor: Colors.transparent,
            thumbColor: Colors.white,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
          ),
          child: Slider(value: value.clamp(0, 1), onChanged: onChanged),
        ),
      ],
    ),
  );
}
