import 'dart:async';

import 'package:flutter/material.dart';

import '../core/journey.dart';
import '../platform/journey_controller.dart';
import '../platform/journey_task.dart';
import '../theme/app_theme.dart';
import 'components/components.dart';
import 'screens/destination_map_picker.dart';

/// Dedicated screen for the existing Destination Alarm module.
///
/// Preserves all existing [JourneyController] business logic, adaptive polling,
/// background task lifecycle, and notification behavior unchanged.
class TravelAlarmScreen extends StatefulWidget {
  const TravelAlarmScreen({super.key, required this.controller});

  final JourneyController controller;

  @override
  State<TravelAlarmScreen> createState() => _TravelAlarmScreenState();
}

class _TravelAlarmScreenState extends State<TravelAlarmScreen> {
  bool _busy = false;

  JourneyController get _controller => widget.controller;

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
    return AppScaffold(
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final journey = _controller.journey;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              const AppHeader(
                title: 'Destination alarm',
                subtitle: 'Travel & Safety',
                showBackButton: true,
              ),
              if (journey == null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: _DestinationForm(
                      key: ValueKey(_controller.lastDestination == null),
                      initial: _controller.lastDestination,
                      savedDestinations: _controller.savedDestinations,
                      enabled: !_busy,
                      onStart: (destination, radius) => _run(
                        () => _controller.start(
                          destination,
                          alarmRadiusMeters: radius,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: _JourneyView(
                      journey: journey,
                      warning: _controller.warning,
                      onStop: _stop,
                    ),
                  ),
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
    required this.savedDestinations,
    required this.enabled,
    required this.onStart,
  });

  final Destination? initial;
  final bool enabled;
  final List<Destination> savedDestinations;
  final void Function(Destination, double) onStart;

  @override
  State<_DestinationForm> createState() => _DestinationFormState();
}

class _DestinationFormState extends State<_DestinationForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late Destination? _selectedDestination = widget.initial;
  double _radius = 5000;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _chooseOnMap() async {
    final selection = await Navigator.of(context).push<DestinationMapSelection>(
      MaterialPageRoute<DestinationMapSelection>(
        builder: (_) => DestinationMapPicker(initial: _selectedDestination),
      ),
    );
    if (!mounted || selection == null) return;
    setState(() {
      _selectedDestination = Destination(
        name: _name.text.trim().isNotEmpty
            ? _name.text.trim()
            : (selection.placeName ?? 'Destination'),
        latitude: selection.point.latitude,
        longitude: selection.point.longitude,
      );
      if (_name.text.trim().isEmpty && selection.placeName != null) {
        _name.text = selection.placeName!;
      }
    });
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final point = _selectedDestination!;
    widget.onStart(
      Destination(
        name: _name.text.trim(),
        latitude: point.latitude,
        longitude: point.longitude,
      ),
      _radius,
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
          if (widget.savedDestinations.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Saved destinations'),
            ),
            Wrap(
              spacing: 8,
              children: widget.savedDestinations
                  .map(
                    (destination) => ActionChip(
                      label: Text(destination.name),
                      onPressed: () => setState(() {
                        _selectedDestination = destination;
                        _name.text = destination.name;
                      }),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.enabled ? _chooseOnMap : null,
            icon: const Icon(Icons.map_outlined),
            label: Text(
              _selectedDestination == null
                  ? 'Choose location on map'
                  : 'Change location on map',
            ),
          ),
          const SizedBox(height: 8),
          if (_selectedDestination == null)
            Text(
              'Search for a place or tap the map to pin your destination.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: AppColors.forestGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Location pinned on map',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          DropdownButtonFormField<double>(
            initialValue: _radius,
            decoration: const InputDecoration(
              labelText: 'Arrival alarm radius',
            ),
            items: const [1000.0, 2000.0, 5000.0, 10000.0]
                .map(
                  (meters) => DropdownMenuItem(
                    value: meters,
                    child: Text(
                      meters >= 1000
                          ? '${meters ~/ 1000} km'
                          : '${meters.round()} m',
                    ),
                  ),
                )
                .toList(),
            onChanged: widget.enabled
                ? (value) => setState(() => _radius = value ?? 5000)
                : null,
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Start alarm',
            icon: Icons.alarm_on_rounded,
            onPressed: widget.enabled && _selectedDestination != null
                ? _submit
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            'The alarm rings when you enter the selected radius.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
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
          style: theme.textTheme.headlineMedium?.copyWith(
            color: ringing ? AppColors.error : AppColors.forestGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(journey.destination.name, style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Arrival radius: ${(journey.alarmRadiusMeters / 1000).toStringAsFixed(journey.alarmRadiusMeters % 1000 == 0 ? 0 : 1)} km',
        ),
        const SizedBox(height: 8),
        Text(describeJourney(journey)),
        if (warning != null && !ringing) ...[
          const SizedBox(height: 16),
          StatusCard(
            title: 'Location notice',
            statusText: warning!,
            icon: Icons.info_outline_rounded,
            useTerracotta: true,
          ),
        ],
        const SizedBox(height: 24),
        PrimaryButton(
          label: ringing ? 'Stop alarm' : 'Stop journey',
          icon: Icons.stop_circle_outlined,
          backgroundColor: ringing ? AppColors.error : AppColors.forestGreen,
          onPressed: onStop,
        ),
      ],
    );
  }
}
