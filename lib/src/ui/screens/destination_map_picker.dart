import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../core/journey.dart';
import '../../theme/app_theme.dart';

class DestinationMapSelection {
  const DestinationMapSelection({required this.point, this.placeName});

  final LatLng point;
  final String? placeName;
}

class DestinationMapPicker extends StatefulWidget {
  const DestinationMapPicker({super.key, this.initial});

  final Destination? initial;

  @override
  State<DestinationMapPicker> createState() => _DestinationMapPickerState();
}

class _DestinationMapPickerState extends State<DestinationMapPicker> {
  static const _searchEndpoint = 'nominatim.openstreetmap.org';
  static const _userAgent = 'MyAssistant/1.0';
  static final Map<String, List<_PlaceResult>> _searchCache = {};
  static DateTime? _lastSearchAt;

  final _mapController = MapController();
  final _searchController = TextEditingController();
  late LatLng _center;
  LatLng? _selectedPoint;
  List<_PlaceResult> _results = const [];
  String? _searchError;
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    _center = widget.initial == null
        ? const LatLng(20, 0)
        : LatLng(widget.initial!.latitude, widget.initial!.longitude);
    _selectedPoint = widget.initial == null ? null : _center;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _searchPlace(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty || _searching) return;
    final key = query.toLowerCase();
    setState(() {
      _searching = true;
      _searchError = null;
      _results = const [];
    });
    try {
      var places = _searchCache[key];
      if (places == null) {
        final last = _lastSearchAt;
        if (last != null) {
          final wait = const Duration(milliseconds: 1100) -
              DateTime.now().difference(last);
          if (wait > Duration.zero) await Future<void>.delayed(wait);
        }
        _lastSearchAt = DateTime.now();
        final uri = Uri.https(_searchEndpoint, '/search', {
          'q': query,
          'format': 'jsonv2',
          'limit': '5',
        });
        final response = await http.get(uri, headers: {
          'User-Agent': _userAgent,
        }).timeout(const Duration(seconds: 12));
        if (response.statusCode != 200) {
          throw const FormatException('Place search is temporarily unavailable.');
        }
        final decoded = jsonDecode(response.body) as List<dynamic>;
        places = decoded
            .whereType<Map<String, dynamic>>()
            .map(_PlaceResult.fromJson)
            .where((place) => place != null)
            .cast<_PlaceResult>()
            .toList();
        _searchCache[key] = places;
      }
      if (!mounted) return;
      setState(() {
        _results = places!;
        if (_results.isEmpty) _searchError = 'No places found. Try another search.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _searchError = 'Could not search places. Check your connection.');
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _selectPlace(_PlaceResult place) {
    final point = LatLng(place.latitude, place.longitude);
    setState(() {
      _selectedPoint = point;
      _center = point;
      _results = const [];
      _searchController.text = place.name;
    });
    _mapController.move(point, 15);
  }

  void _confirm() {
    final point = _selectedPoint;
    if (point == null) return;
    final name = _searchController.text.trim();
    Navigator.of(context).pop(
      DestinationMapSelection(
        point: point,
        placeName: name.isEmpty ? null : name,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose destination'),
        actions: [
          TextButton(
            onPressed: _selectedPoint == null ? null : _confirm,
            child: const Text('Use location'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _searchPlace,
                  decoration: InputDecoration(
                    hintText: 'Search for a place',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searching
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            tooltip: 'Search',
                            onPressed: () => _searchPlace(_searchController.text),
                            icon: const Icon(Icons.arrow_forward_rounded),
                          ),
                  ),
                ),
                if (_searchError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(_searchError!, style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ),
                if (_results.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 190),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final place = _results[index];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.place_outlined),
                          title: Text(place.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                          onTap: () => _selectPlace(place),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: widget.initial == null ? 2 : 14,
                    minZoom: 2,
                    maxZoom: 19,
                    onTap: (tapPosition, point) => setState(() {
                      _selectedPoint = point;
                      _results = const [];
                      _searchError = null;
                    }),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.my_assistant',
                      maxNativeZoom: 19,
                    ),
                    if (_selectedPoint case final point?)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: point,
                            width: 48,
                            height: 48,
                            child: const Icon(
                              Icons.location_pin,
                              size: 46,
                              color: AppColors.skyViolet,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.cardSurface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _selectedPoint == null
                  ? 'Search for a place, then tap the map to pin your destination.'
                  : 'Destination pinned. Tap the map to adjust it.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceResult {
  const _PlaceResult({required this.name, required this.latitude, required this.longitude});

  final String name;
  final double latitude;
  final double longitude;

  static _PlaceResult? fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String?) ?? (json['display_name'] as String?);
    final latitude = double.tryParse(json['lat']?.toString() ?? '');
    final longitude = double.tryParse(json['lon']?.toString() ?? '');
    if (name == null || latitude == null || longitude == null) return null;
    return _PlaceResult(name: name, latitude: latitude, longitude: longitude);
  }
}
