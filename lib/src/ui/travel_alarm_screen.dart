import 'dart:async';

import 'package:flutter/material.dart';

import '../core/journey.dart';
import '../platform/journey_controller.dart';
import '../platform/journey_task.dart';
import '../theme/app_theme.dart';
import 'components/components.dart';
import 'screens/destination_map_picker.dart';

/// Dedicated screen for Destination Alarm with Sky Assistant map visual and range slider.
class TravelAlarmScreen extends StatefulWidget {
  const TravelAlarmScreen({super.key, required this.controller});

  final JourneyController controller;

  @override
  State<TravelAlarmScreen> createState() => _TravelAlarmScreenState();
}

class _TravelAlarmScreenState extends State<TravelAlarmScreen> {
  bool _busy = false;

  JourneyController get _controller => widget.controller;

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
                title: 'Destination Alarm',
                subtitle:
                    'Set an alarm and get notified when you reach your destination.',
                leadingIcon: Icons.location_on_rounded,
                leadingColor: AppColors.skyViolet,
                showBackButton: true,
              ),
              if (journey == null)
                _DestinationForm(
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
                )
              else
                PremiumSurface(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: _JourneyView(
                    journey: journey,
                    warning: _controller.warning,
                    onStop: _stop,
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
  static const List<double> _rangeStops = [500, 1000, 2000, 5000, 10000];

  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late Destination? _selectedDestination = widget.initial;
  int _rangeIndex = 3; // Default 5 km

  double get _radius => _rangeStops[_rangeIndex];

  String _formatRadius(double meters) =>
      meters >= 1000 ? '${meters ~/ 1000} km' : '${meters.round()} m';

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
    final isDark = context.isDarkMode;

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Illustrated Map Preview Hero Card
          GestureDetector(
            onTap: widget.enabled ? _chooseOnMap : null,
            child: PremiumSurface(
              padding: const EdgeInsets.all(10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 172,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(
                          color: const Color(0xFFF6F4FD),
                          child: Image.asset(
                            AppAssets.destinationMapHero,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => CustomPaint(
                              painter: _IllustratedMapPainter(isDark: isDark),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 10,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.nightSurface.withValues(
                                      alpha: 0.90,
                                    )
                                  : Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.skyVioletDeep.withValues(
                                    alpha: 0.12,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 15,
                                  color: context.accentColor,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _selectedDestination == null
                                        ? 'Tap to pick destination on map'
                                        : 'Pinned • ${_selectedDestination!.name}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: context.textPrimary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Location Selector Card
          PremiumSurface(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                onTap: widget.enabled ? _chooseOnMap : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: context.accentColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          Icons.location_on_rounded,
                          color: context.accentColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Location',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _selectedDestination == null
                                  ? 'Choose on Map'
                                  : 'Change pinned destination on map',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: context.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Destination Label & Saved Chips Card
          PremiumSurface(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Destination name',
                    hintText: 'e.g. Central Station, Home, Office',
                    prefixIcon: Icon(Icons.edit_location_alt_outlined),
                  ),
                  validator: (value) =>
                      value!.trim().isEmpty ? 'Enter a name' : null,
                ),
                if (widget.savedDestinations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Saved destinations',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: widget.savedDestinations
                        .map(
                          (destination) => ActionChip(
                            avatar: Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: context.accentColor,
                            ),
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
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Notification Range Slider Card
          PremiumSurface(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Notification Range',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: context.accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _formatRadius(_radius),
                        style: TextStyle(
                          color: context.accentColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _rangeIndex.toDouble(),
                  min: 0,
                  max: (_rangeStops.length - 1).toDouble(),
                  divisions: _rangeStops.length - 1,
                  label: _formatRadius(_radius),
                  onChanged: widget.enabled
                      ? (v) => setState(() => _rangeIndex = v.round())
                      : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: _rangeStops
                        .map(
                          (m) => Text(
                            _formatRadius(m),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          PrimaryButton(
            label: 'Set Alarm',
            icon: Icons.notifications_active_rounded,
            onPressed: widget.enabled && _selectedDestination != null
                ? _submit
                : null,
          ),
          const SizedBox(height: 10),
          Text(
            _selectedDestination == null
                ? 'Choose a location on the map above to arm your alarm.'
                : 'The alarm rings automatically when you enter ${_formatRadius(_radius)}.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _IllustratedMapPainter extends CustomPainter {
  const _IllustratedMapPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = isDark ? const Color(0xFF1E244D) : const Color(0xFFEDEAF9),
    );

    // Soft park patches
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.06, size.height * 0.14, 90, 52),
        const Radius.circular(14),
      ),
      Paint()
        ..color = isDark ? const Color(0xFF213C4C) : const Color(0xFFD5F2E6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.65, size.height * 0.50, 96, 56),
        const Radius.circular(14),
      ),
      Paint()
        ..color = isDark ? const Color(0xFF213C4C) : const Color(0xFFD5F2E6),
    );

    // Stylized roads
    final roadPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.white.withValues(alpha: 0.92)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final road1 = Path()
      ..moveTo(-10, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.42,
        size.width * 1.05,
        size.height * 0.25,
      );
    canvas.drawPath(road1, roadPaint);

    final road2 = Path()
      ..moveTo(size.width * 0.22, -10)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.55,
        size.width * 0.78,
        size.height * 1.05,
      );
    canvas.drawPath(road2, roadPaint..strokeWidth = 7);

    // Soft target radius ring
    final center = Offset(size.width * 0.5, size.height * 0.46);
    canvas.drawCircle(
      center,
      54,
      Paint()..color = AppColors.skyViolet.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      center,
      54,
      Paint()
        ..color = AppColors.skyViolet.withValues(alpha: 0.26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_IllustratedMapPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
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
        Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: ringing
                      ? [AppColors.error, const Color(0xFFB52E3E)]
                      : AppColors.alarmGradient,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                ringing
                    ? Icons.notifications_active_rounded
                    : Icons.radar_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ringing ? 'Wake up!' : 'Alarm armed',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: ringing ? AppColors.error : context.accentColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    journey.destination.name,
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Arrival radius: ${journey.alarmRadiusMeters >= 1000 ? '${(journey.alarmRadiusMeters / 1000).toStringAsFixed(journey.alarmRadiusMeters % 1000 == 0 ? 0 : 1)} km' : '${journey.alarmRadiusMeters.round()} m'}',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(describeJourney(journey), style: theme.textTheme.bodySmall),
        if (warning != null && !ringing) ...[
          const SizedBox(height: 16),
          StatusCard(
            title: 'Location notice',
            statusText: warning!,
            icon: Icons.info_outline_rounded,
            useTerracotta: true,
          ),
        ],
        const SizedBox(height: 22),
        PrimaryButton(
          label: ringing ? 'Stop alarm' : 'Stop journey',
          icon: Icons.stop_circle_outlined,
          backgroundColor: ringing ? AppColors.error : null,
          onPressed: onStop,
        ),
      ],
    );
  }
}
