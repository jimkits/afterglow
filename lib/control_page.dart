import 'package:flutter/material.dart';

import 'color_controls.dart';
import 'light.dart';
import 'light_controller.dart';
import 'light_session.dart';

class ControlPage extends StatelessWidget {
  const ControlPage({super.key, required this.controller, required this.id});

  final LightController controller;
  final String id;

  Future<void> _rename(BuildContext context, GoveeLight light) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(light: light),
    );
    if (name != null) controller.rename(light, name);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final session = controller.session(id);
      // Just forgotten, and the page is closing.
      if (session == null) return const Scaffold();
      final light = session.light;
      return Scaffold(
        appBar: AppBar(
          title: Text(light.label),
          backgroundColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: 'Name this light',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(context, light),
            ),
            PopupMenuButton<void>(
              itemBuilder: (_) => [
                PopupMenuItem(
                  child: const Text('Forget this light'),
                  onTap: () {
                    Navigator.of(context).pop();
                    controller.forget(light);
                  },
                ),
              ],
            ),
          ],
        ),
        body: SafeArea(child: _body(session)),
      );
    },
  );

  Widget _body(LightSession session) {
    final light = session.light;
    final state = session.state;
    if (state != null) {
      return _Controls(session: session, state: state);
    }
    if (!session.notAnswering) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          '${light.label} is not answering.\n\nCheck that it has power, that '
          'Bluetooth is on, and that no other phone is connected to it. Still '
          'trying.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.light});

  final GoveeLight light;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.light.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_text.text);

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Name this light'),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 30,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: widget.light.sku,
        helperText: 'Leave blank to show the model.',
      ),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

class _Controls extends StatelessWidget {
  const _Controls({required this.session, required this.state});

  final LightSession session;
  final LightState state;

  @override
  Widget build(BuildContext context) {
    final light = session.light;
    final glow = state.kelvin != 0
        ? whiteColor(state.kelvin)
        : Color(0xFF000000 | state.rgb);
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        const SizedBox(height: 24),
        Center(
          child: _PowerButton(
            on: state.on,
            glow: glow,
            strength: state.brightness / 100,
            onPressed: () => session.setPower(!state.on),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          state.on ? 'On' : 'Off',
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        Text(
          [if (light.name != null) light.sku, 'Bluetooth'].join(' · '),
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: Colors.white60),
        ),
        const SizedBox(height: 32),
        IgnorePointer(
          ignoring: !state.on,
          child: AnimatedOpacity(
            opacity: state.on ? 1 : 0.3,
            duration: const Duration(milliseconds: 200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Brightness  ${state.brightness}%',
                  style: text.titleMedium,
                ),
                Slider(
                  min: 1,
                  max: 100,
                  value: state.brightness.toDouble(),
                  semanticFormatterCallback: (v) => '${v.round()}%',
                  onChanged: (v) => session.setBrightness(v.round()),
                ),
                const SizedBox(height: 16),
                ColorControls(
                  state: state,
                  onColor: session.setColor,
                  onWhite: session.setWhite,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PowerButton extends StatelessWidget {
  const _PowerButton({
    required this.on,
    required this.glow,
    required this.strength,
    required this.onPressed,
  });

  final bool on;
  final Color glow;
  final double strength;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: on,
    label: 'Power',
    child: GestureDetector(
      onTap: onPressed,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 168,
        height: 168,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1B1D26),
          border: Border.all(color: on ? glow : Colors.white24, width: 3),
          boxShadow: [
            if (on)
              BoxShadow(
                color: glow.withValues(alpha: 0.25 + 0.5 * strength),
                blurRadius: 30 + 50 * strength,
                spreadRadius: 10 * strength,
              ),
          ],
        ),
        child: Icon(
          Icons.power_settings_new,
          size: 72,
          color: on ? Colors.white : Colors.white38,
        ),
      ),
    ),
  );
}
