import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../data/subway_stations.dart';
import '../models/favorite_route.dart';
import '../models/train_arrival.dart';
import '../models/trip_record.dart';
import '../services/favorites_service.dart';
import '../services/subway_shape_service.dart';
import '../services/trip_service.dart';
import 'countdown_screen.dart';

class MapScreen extends StatefulWidget {
  final RouteRecommendation recommendation;

  const MapScreen({super.key, required this.recommendation});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  // ── GPS state ──────────────────────────────────────────────────────────────
  StreamSubscription<Position>? _positionSub;
  Position? _currentPosition;
  bool _nearOrigin = false;
  bool _nearDestination = false;
  bool _permissionDenied = false;

  // ── MTA route shapes (fetched async, null until loaded) ───────────────────
  Map<String, List<List<LatLng>>>? _mtaShapes;

  // ── Trip state ─────────────────────────────────────────────────────────────
  bool _tripStarted = false;
  DateTime? _tripStartTime;
  Timer? _elapsedTimer;
  int _elapsedSeconds = 0;

  RouteRecommendation get rec => widget.recommendation;

  @override
  void initState() {
    super.initState();
    _initLocation();
    _loadMtaShapes();
  }

  Future<void> _loadMtaShapes() async {
    final shapes = await SubwayShapeService.instance.getRoutes();
    if (mounted && shapes.isNotEmpty) {
      setState(() => _mtaShapes = shapes);
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _elapsedTimer?.cancel();
    super.dispose();
  }

  // ── Location ───────────────────────────────────────────────────────────────

  Future<void> _initLocation() async {
    final granted = await TripService.requestPermission();
    if (!granted) {
      if (mounted) setState(() => _permissionDenied = true);
      return;
    }
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 20,
      ),
    ).listen(_onPosition);
  }

  void _onPosition(Position pos) {
    final nearO = TripService.isNear(rec.origin, pos);
    final nearD = TripService.isNear(rec.destination, pos);
    setState(() {
      _currentPosition = pos;
      _nearOrigin = nearO;
      _nearDestination = nearD;
    });
  }

  // ── Trip actions ───────────────────────────────────────────────────────────

  void _startTrip() {
    HapticFeedback.mediumImpact();
    setState(() {
      _tripStarted = true;
      _tripStartTime = DateTime.now();
      _elapsedSeconds = 0;
    });
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  Future<void> _endTrip() async {
    HapticFeedback.mediumImpact();
    _elapsedTimer?.cancel();
    final endTime = DateTime.now();
    final actualMinutes = endTime.difference(_tripStartTime!).inMinutes;

    // Planned duration: from GTFS-RT predicted destination arrival minus trip start
    final plannedDestArrival = rec.shouldTransfer
        ? rec.connectingArrivalAtDestination
        : rec.primaryArrivalAtDestination;
    final plannedMinutes = plannedDestArrival != null
        ? plannedDestArrival.difference(_tripStartTime!).inMinutes
        : null;

    final trip = TripRecord(
      id: endTime.millisecondsSinceEpoch.toString(),
      startTime: _tripStartTime!,
      endTime: endTime,
      originId: rec.origin.id,
      originName: rec.origin.name,
      destinationId: rec.destination.id,
      destinationName: rec.destination.name,
      primaryRoute: rec.primaryTrain.routeId,
      usedTransfer: rec.shouldTransfer,
      transferStationName: rec.transferStation?.name,
      plannedMinutes: plannedMinutes,
      actualMinutes: actualMinutes,
    );

    await TripService().saveTrip(trip);

    if (mounted) {
      setState(() {
        _tripStarted = false;
        _tripStartTime = null;
        _elapsedSeconds = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Trip saved · $actualMinutes min actual'
            '${plannedMinutes != null ? ' · planned $plannedMinutes min' : ''}',
          ),
        ),
      );
    }
  }

  // ── Favorite ───────────────────────────────────────────────────────────────

  Future<void> _saveFavorite() async {
    HapticFeedback.lightImpact();
    await FavoritesService().saveFavorite(FavoriteRoute(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      originId: rec.origin.id,
      originName: rec.origin.name,
      destinationId: rec.destination.id,
      destinationName: rec.destination.name,
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Route saved to favorites'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // ── Route polyline ─────────────────────────────────────────────────────────

  List<LatLng> _routePoints(
    SubwayStation from,
    SubwayStation to,
    String line,
    bool northbound,
  ) {
    final stations = kAllStations.where((s) {
      final inRange = northbound
          ? s.sortIndex >= from.sortIndex && s.sortIndex <= to.sortIndex
          : s.sortIndex <= from.sortIndex && s.sortIndex >= to.sortIndex;
      return inRange && s.lines.contains(line);
    }).toList()
      ..sort((a, b) => northbound
          ? a.sortIndex.compareTo(b.sortIndex)
          : b.sortIndex.compareTo(a.sortIndex));
    return stations.map((s) => LatLng(s.lat, s.lng)).toList();
  }

  List<Polyline> _buildPolylines() {
    const yellow = Color(0xFFFCCC0A);
    const white = Colors.white70;
    final nb = rec.isNorthbound;

    if (rec.shouldTransfer && rec.transferStation != null) {
      final connectingRoute = rec.connectingTrain?.routeId ?? '';
      return [
        Polyline(
          points: _getRouteSegment(
            rec.primaryTrain.routeId,
            rec.origin,
            rec.transferStation!,
            nb,
          ),
          color: yellow,
          strokeWidth: 5,
          borderColor: Colors.black45,
          borderStrokeWidth: 1.5,
        ),
        Polyline(
          points: _getRouteSegment(
            connectingRoute,
            rec.transferStation!,
            rec.destination,
            nb,
          ),
          color: white,
          strokeWidth: 5,
          borderColor: Colors.black45,
          borderStrokeWidth: 1.5,
        ),
      ];
    }

    return [
      Polyline(
        points: _getRouteSegment(
          rec.primaryTrain.routeId,
          rec.origin,
          rec.destination,
          nb,
        ),
        color: yellow,
        strokeWidth: 5,
        borderColor: Colors.black45,
        borderStrokeWidth: 1.5,
      ),
    ];
  }

  /// Returns MTA GeoJSON shape segment from [from]→[to] if available,
  /// otherwise falls back to straight lines through station coordinates.
  List<LatLng> _getRouteSegment(
    String routeId,
    SubwayStation from,
    SubwayStation to,
    bool northbound,
  ) {
    if (_mtaShapes != null) {
      final segments = _mtaShapes![routeId];
      if (segments != null && segments.isNotEmpty) {
        final segment = SubwayShapeService.extractBestSegment(
          segments,
          from.lat, from.lng,
          to.lat, to.lng,
        );
        if (segment.length >= 2) return segment;
      }
    }
    // Fallback: straight lines through station waypoints
    return _routePoints(from, to, routeId, northbound);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final origin = rec.origin;
    final dest = rec.destination;
    final transfer = rec.transferStation;

    final allPoints = [
      LatLng(origin.lat, origin.lng),
      if (transfer != null) LatLng(transfer.lat, transfer.lng),
      LatLng(dest.lat, dest.lng),
    ];

    final centerLat =
        allPoints.map((p) => p.latitude).reduce((a, b) => a + b) / allPoints.length;
    final centerLng =
        allPoints.map((p) => p.longitude).reduce((a, b) => a + b) / allPoints.length;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          '${origin.name} → ${dest.name}',
          style: const TextStyle(fontSize: 15),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.bookmark),
            tooltip: 'Save as favorite',
            onPressed: _saveFavorite,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: LatLng(centerLat, centerLng),
              initialZoom: 13.0,
              minZoom: 10.0,
              maxZoom: 18.0,
            ),
            children: [
              // CartoDB dark tiles — clean dark theme
              TileLayer(
                urlTemplate:
                    'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'com.example.flutter_todo',
                retinaMode: RetinaMode.isHighDensity(context),
              ),
              // Route polyline(s)
              PolylineLayer(polylines: _buildPolylines()),
              // Station markers + current location
              MarkerLayer(
                markers: [
                  // Current GPS location — blue pulsing dot
                  if (_currentPosition != null)
                    _locationMarker(LatLng(
                      _currentPosition!.latitude,
                      _currentPosition!.longitude,
                    )),
                  _stationMarker(
                    point: LatLng(origin.lat, origin.lng),
                    color: Colors.green,
                    icon: LucideIcons.mapPin,
                    label: origin.name,
                  ),
                  if (transfer != null && rec.shouldTransfer)
                    _stationMarker(
                      point: LatLng(transfer.lat, transfer.lng),
                      color: Colors.orange,
                      icon: LucideIcons.arrowLeftRight,
                      label: transfer.name,
                    ),
                  _stationMarker(
                    point: LatLng(dest.lat, dest.lng),
                    color: Colors.red,
                    icon: LucideIcons.flag,
                    label: dest.name,
                  ),
                ],
              ),
            ],
          ),
          // Bottom card (scrolls above map)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _buildBottomCard(),
          ),
        ],
      ),
    );
  }

  // ── Widgets ────────────────────────────────────────────────────────────────

  Marker _locationMarker(LatLng point) {
    return Marker(
      point: point,
      width: 36,
      height: 36,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer accuracy ring
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.blue.withOpacity(0.4), width: 1),
            ),
          ),
          // Inner solid dot
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Colors.blue.shade400,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Marker _stationMarker({
    required LatLng point,
    required Color color,
    required IconData icon,
    required String label,
  }) {
    return Marker(
      point: point,
      width: 80,
      height: 72,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 9),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomCard() {
    final now = DateTime.now();
    final originArrival = rec.primaryArrivalAtOrigin;
    final destArrival = rec.shouldTransfer
        ? rec.connectingArrivalAtDestination
        : rec.primaryArrivalAtDestination;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(0, -2))
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Recommendation headline
          _buildHeadline(),

          const SizedBox(height: 12),

          // Station timeline row (tap destination to open countdown)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _TimeStop(label: rec.origin.name, time: originArrival, now: now, dotColor: Colors.green,
                onTap: originArrival != null ? () {
                  HapticFeedback.lightImpact();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => CountdownScreen(
                    arrivalTime: originArrival,
                    routeLetter: rec.primaryTrain.routeId,
                    stationName: rec.origin.name,
                  )));
                } : null),
              const Expanded(child: Divider(color: Color(0xFF3A3A3C), indent: 6, endIndent: 6, thickness: 1.5)),
              if (rec.shouldTransfer && rec.transferStation != null) ...[
                _TimeStop(label: rec.transferStation!.name, time: rec.connectingArrivalAtTransfer, now: now, dotColor: Colors.orange),
                const Expanded(child: Divider(color: Color(0xFF3A3A3C), indent: 6, endIndent: 6, thickness: 1.5)),
              ],
              _TimeStop(label: rec.destination.name, time: destArrival, now: now, dotColor: Colors.red,
                onTap: destArrival != null ? () {
                  HapticFeedback.lightImpact();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => CountdownScreen(
                    arrivalTime: destArrival,
                    routeLetter: rec.shouldTransfer
                        ? (rec.connectingTrain?.routeId ?? rec.primaryTrain.routeId)
                        : rec.primaryTrain.routeId,
                    stationName: rec.destination.name,
                  )));
                } : null),
            ],
          ),

          const SizedBox(height: 12),

          // GPS proximity banner
          if (!_permissionDenied) ...[
            if (_nearOrigin && !_tripStarted)
              _ProximityBanner('Near ${rec.origin.name} · ready to start'),
            if (_nearDestination && _tripStarted)
              _ProximityBanner('Near ${rec.destination.name} · end trip?'),
          ],

          // Start / End trip button
          const SizedBox(height: 8),
          if (!_tripStarted)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _startTrip,
                icon: const Icon(LucideIcons.play),
                label: const Text('Start Trip'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            )
          else
            Row(
              children: [
                // Elapsed timer
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3A3A3C),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8, height: 8,
                          decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatElapsed(_elapsedSeconds),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        const SizedBox(width: 4),
                        const Text('elapsed', style: TextStyle(color: Colors.grey, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _endTrip,
                  icon: const Icon(LucideIcons.squareStop),
                  label: const Text('End Trip'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),

          if (_permissionDenied)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Location permission denied — trip timing unavailable',
                style: TextStyle(color: Colors.grey, fontSize: 10),
              ),
            ),

          // All transfer options
          if (rec.allTransferOptions.length > 1) ...[
            const SizedBox(height: 10),
            const Divider(color: Color(0xFF3A3A3C), height: 1),
            const SizedBox(height: 6),
            const Text('Transfer options',
                style: TextStyle(color: Colors.grey, fontSize: 11)),
            const SizedBox(height: 6),
            ...rec.allTransferOptions.map((opt) => _TransferOptionRow(opt: opt, now: now)),
          ],
        ],
      ),
    );
  }

  Widget _buildHeadline() {
    if (rec.shouldTransfer && rec.transferStation != null) {
      return Row(
        children: [
          Container(width: 8, height: 8,
              decoration: const BoxDecoration(color: Color(0xFFFCCC0A), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Transfer to ${rec.connectingNTrain?.routeId ?? ''} at ${rec.transferStation!.name}',
              style: const TextStyle(color: Color(0xFFFCCC0A), fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          if (rec.timeSaved != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: Colors.green.shade700, borderRadius: BorderRadius.circular(8)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.zap, size: 10, color: Colors.white),
                  const SizedBox(width: 3),
                  Text('${rec.timeSaved!.inMinutes} min faster',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      );
    }
    return Row(
      children: [
        Container(width: 8, height: 8,
            decoration: const BoxDecoration(color: Color(0xFFFCCC0A), shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text('Stay on ${rec.primaryTrain.routeId} train',
            style: const TextStyle(color: Color(0xFFFCCC0A), fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    );
  }

  String _formatElapsed(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

// ── Proximity banner ─────────────────────────────────────────────────────────

class _ProximityBanner extends StatelessWidget {
  final String message;
  const _ProximityBanner(this.message);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF3A2E00),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFFCCC0A), width: 1),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.mapPin, size: 13, color: Color(0xFFFCCC0A)),
          const SizedBox(width: 6),
          Text(message,
              style: const TextStyle(color: Color(0xFFFCCC0A), fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ── Station time stop ────────────────────────────────────────────────────────

class _TimeStop extends StatelessWidget {
  final String label;
  final DateTime? time;
  final DateTime now;
  final Color dotColor;
  final VoidCallback? onTap;

  const _TimeStop({
    required this.label,
    required this.time,
    required this.now,
    required this.dotColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mins = time?.difference(now).inMinutes.clamp(0, 999);
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 60,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10, height: 10,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(color: Colors.white, fontSize: 9),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            if (mins != null) ...[
              const SizedBox(height: 2),
              Text(
                mins == 0 ? 'Now' : '${mins}m',
                style: TextStyle(
                  color: dotColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  decoration: onTap != null ? TextDecoration.underline : null,
                  decorationColor: dotColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Transfer option row ──────────────────────────────────────────────────────

class _TransferOptionRow extends StatelessWidget {
  final TransferOption opt;
  final DateTime now;

  const _TransferOptionRow({required this.opt, required this.now});

  @override
  Widget build(BuildContext context) {
    final minsAtTransfer = opt.arrivalAtTransfer?.difference(now).inMinutes.clamp(0, 999);
    final minsAtDest = opt.arrivalAtDestination?.difference(now).inMinutes.clamp(0, 999);
    final savedMin = opt.timeSaved.inMinutes;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF3A3A3C),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.arrowLeftRight, size: 13, color: Colors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${opt.connecting.routeId} at ${opt.station.name}'
              '${minsAtTransfer != null ? ' ($minsAtTransfer min)' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
          if (minsAtDest != null) ...[
            Text('dest: ${minsAtDest}m',
                style: const TextStyle(color: Colors.grey, fontSize: 11)),
            const SizedBox(width: 6),
          ],
          if (savedMin > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                  color: Colors.green.shade800,
                  borderRadius: BorderRadius.circular(6)),
              child: Text('−${savedMin}m',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}
