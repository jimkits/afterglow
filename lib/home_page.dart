import 'package:flutter/material.dart';

import 'color_controls.dart';
import 'control_page.dart';
import 'license_page.dart';
import 'light.dart';
import 'light_controller.dart';
import 'light_session.dart';

/// Every light discovered so far.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});

  final LightController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AppLifecycleListener _lifecycle;

  LightController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onShow: _controller.resume,
      onHide: _controller.pause,
    );
    _controller.resume();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(GoveeLight light) async {
    _controller.open(light);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ControlPage(controller: _controller, id: light.id),
      ),
    );
    _controller.leave();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final lights = _controller.lights;
      final searching = _controller.searching;
      final problem = _controller.bluetoothError;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Afterglow'),
          backgroundColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: 'Search again',
              icon: const Icon(Icons.refresh),
              onPressed: searching ? null : _controller.search,
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: searching
                ? const LinearProgressIndicator()
                : const SizedBox(height: 4),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AppLicensePage()),
              ),
              child: const Text(
                'License',
                style: TextStyle(color: Colors.white60),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final light in lights)
                _LightTile(
                  light: light,
                  session: _controller.session(light.id),
                  onTap: () => _open(light),
                  onPower: () => _controller.connect(light).togglePower(),
                ),
              if (lights.isEmpty && problem == null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    searching
                        ? 'Looking for lights…'
                        : 'No lights found. Check that they have power and '
                              'that Govee Home is closed, then search again.',
                    textAlign: TextAlign.center,
                  ),
                ),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(problem, textAlign: TextAlign.center),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _LightTile extends StatelessWidget {
  const _LightTile({
    required this.light,
    required this.session,
    required this.onTap,
    required this.onPower,
  });

  final GoveeLight light;

  /// Null while the light isn't connected.
  final LightSession? session;
  final VoidCallback onTap;
  final VoidCallback onPower;

  @override
  Widget build(BuildContext context) {
    final session = this.session;
    final state = session?.state;
    final notAnswering = session?.notAnswering ?? false;
    final on = state?.on ?? false;
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: Colors.white60);
    final glow = !on
        ? null
        : state!.kelvin != 0
        ? whiteColor(state.kelvin)
        : Color(0xFF000000 | state.rgb);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFF1B1D26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(light.label, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (light.name != null) light.sku,
                        'Bluetooth',
                        if (notAnswering)
                          'Not answering'
                        else if (session != null && state == null)
                          'Connecting…',
                      ].join(' · '),
                      style: small,
                    ),
                    Text(light.address, style: small),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                tooltip: state == null
                    ? 'Switch ${light.label}'
                    : 'Turn ${on ? 'off' : 'on'} ${light.label}',
                iconSize: 28,
                padding: const EdgeInsets.all(12),
                style: IconButton.styleFrom(
                  // Outlined: we don't know. Filled gray: off. Colored: on.
                  backgroundColor: state == null
                      ? Colors.transparent
                      : glow?.withValues(alpha: 0.4) ?? const Color(0xFF2A2D3A),
                  foregroundColor: on ? Colors.white : Colors.white60,
                  side: state == null
                      ? const BorderSide(color: Colors.white38)
                      : glow == null
                      ? null
                      : BorderSide(color: glow, width: 2),
                ),
                onPressed: onPower,
                icon: session?.togglePending ?? false
                    ? const SizedBox.square(
                        dimension: 28,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      )
                    : const Icon(Icons.power_settings_new),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
