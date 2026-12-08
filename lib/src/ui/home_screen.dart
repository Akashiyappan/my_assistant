import 'dart:async';

import 'package:flutter/material.dart';

import '../core/journey.dart';
import '../platform/journey_controller.dart';
import '../platform/journey_task.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final JourneyController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLifecycleListener _lifecycle;
  bool _busy = false;

  JourneyController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => _run(_controller.resume));
    unawaited(_run(_controller.resume));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Runs a journey action, ignoring it while another is in progress.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on JourneyStartException catch (error) {
      _showError(error.message, error.openSettings);
    } catch (error) {
      _showError('Something went wrong: $error', null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Not gated on [_busy]: a ringing alarm must always be stoppable.
  Future<void> _stop() async {
    try {
      await _controller.stop();
    } catch (error) {
      _showError('Could not stop the journey: $error', null);
    }
  }

  void _showError(String message, Future<void> Function()? openSettings) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: openSettings == null
            ? null
            : SnackBarAction(label: 'Settings', onPressed: openSettings),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Destination alarm')),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final journey = _controller.journey;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (journey == null)
                _DestinationForm(
                  key: ValueKey(_controller.lastDestination == null),
                  initial: _controller.lastDestination,
                  enabled: !_busy,
                  onStart: (destination) =>
                      _run(() => _controller.start(destination)),
                )
              else
                _JourneyView(
                  journey: journey,
                  warning: _controller.warning,
                  onStop: _stop,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DestinationForm extends StatefulWidget {
  const _DestinationForm({
    super.key,
    required this.initial,
    required this.enabled,
    required this.onStart,
  });

  final Destination? initial;
  final bool enabled;
  final ValueChanged<Destination> onStart;

  @override
  State<_DestinationForm> createState() => _DestinationFormState();
}

class _DestinationFormState extends State<_DestinationForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _coordinates = TextEditingController(
    text: widget.initial == null
        ? ''
        : '${widget.initial!.latitude}, ${widget.initial!.longitude}',
  );

  @override
  void dispose() {
    _name.dispose();
    _coordinates.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final point = Destination.parseCoordinates(_coordinates.text)!;
    widget.onStart(
      Destination(
        name: _name.text.trim(),
        latitude: point.latitude,
        longitude: point.longitude,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Destination name'),
            validator: (value) => value!.trim().isEmpty ? 'Enter a name' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _coordinates,
            decoration: const InputDecoration(
              labelText: 'Coordinates',
              hintText: '12.9716, 77.5946',
              helperText: 'Latitude, longitude. Paste from any map app.',
            ),
            validator: (value) => Destination.parseCoordinates(value!) == null
                ? 'Enter as latitude, longitude'
                : null,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: widget.enabled ? _submit : null,
            child: const Text('Start alarm'),
          ),
          const SizedBox(height: 12),
          const Text('The alarm rings when you are within 5 km.'),
        ],
      ),
    );
  }
}

class _JourneyView extends StatelessWidget {
  const _JourneyView({
    required this.journey,
    required this.warning,
    required this.onStop,
  });

  final Journey journey;
  final String? warning;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ringing = journey.status == JourneyStatus.ringing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          ringing ? 'Wake up!' : 'Alarm armed',
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(journey.destination.name, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(describeJourney(journey)),
        if (warning != null && !ringing) ...[
          const SizedBox(height: 16),
          Card(
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(warning!),
            ),
          ),
        ],
        const SizedBox(height: 32),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
          onPressed: onStop,
          child: Text(ringing ? 'Stop alarm' : 'Stop journey'),
        ),
      ],
    );
  }
}
