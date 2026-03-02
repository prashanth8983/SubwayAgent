import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:workmanager/workmanager.dart';
import 'data/subway_stations.dart';
import 'models/favorite_route.dart';
import 'models/train_arrival.dart';
import 'screens/map_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'screens/trip_history_screen.dart';
import 'services/alert_service.dart';
import 'services/favorites_service.dart';
import 'services/mta_service.dart';
import 'services/notification_service.dart';
import 'services/theme_service.dart';
import 'services/trip_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initNotifications();
  await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  runApp(const SubwayAgentApp());
}

// ── Root app ─────────────────────────────────────────────────────────────────

class SubwayAgentApp extends StatefulWidget {
  const SubwayAgentApp({super.key});

  @override
  State<SubwayAgentApp> createState() => _SubwayAgentAppState();
}

class _SubwayAgentAppState extends State<SubwayAgentApp> {
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    ThemeService().load().then((m) {
      if (mounted) setState(() => _themeMode = m);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SUBWAY AGENT',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: TrackerScreen(
        themeMode: _themeMode,
        onThemeChanged: (m) => setState(() => _themeMode = m),
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFCCC0A),
        brightness: brightness,
      ),
      scaffoldBackgroundColor: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
      cardColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: isDark ? const Color(0xFF3A3A3C) : const Color(0xFFDDDDE0),
      useMaterial3: true,
    );
  }
}

// ── Screen ───────────────────────────────────────────────────────────────────

class TrackerScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;

  const TrackerScreen({
    super.key,
    required this.themeMode,
    required this.onThemeChanged,
  });

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  final _service = MtaService();
  final _alertService = AlertService();
  final _favService = FavoritesService();

  List<RouteRecommendation>? _recommendations;
  String? _error;
  DateTime? _lastUpdated;
  bool _loading = false;
  Timer? _timer;

  SubwayStation? _selectedOrigin;
  SubwayStation? _selectedDestination;

  List<FavoriteRoute> _favorites = [];
  List<ServiceAlert> _alerts = [];
  bool _alertDismissed = false;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final favs = await _favService.loadFavorites();
    if (mounted) setState(() => _favorites = favs);
  }

  Future<void> _fetch() async {
    if (_loading) return;
    if (_selectedOrigin == null || _selectedDestination == null) return;
    if (_selectedOrigin!.id == _selectedDestination!.id) {
      setState(() {
        _error = 'Origin and destination must be different stations.';
        _recommendations = null;
      });
      return;
    }

    // Connectivity check
    final conn = await Connectivity().checkConnectivity();
    if (conn.contains(ConnectivityResult.none) && conn.length == 1) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No internet connection')),
        );
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _alertDismissed = false;
    });

    try {
      final recs = await _service.fetchRecommendations(
        origin: _selectedOrigin!,
        destination: _selectedDestination!,
      );
      setState(() {
        _recommendations = recs;
        _lastUpdated = DateTime.now();
        _loading = false;
      });

      // Fetch service alerts for routes in results
      final routes = recs.map((r) => r.primaryTrain.routeId).toSet().toList();
      final alerts = await _alertService.fetchAlerts(routes);
      if (mounted) setState(() => _alerts = alerts);

      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => _fetch());
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _fillFromFavorite(FavoriteRoute fav) {
    HapticFeedback.lightImpact();
    final origin =
        kAllStations.where((s) => s.id == fav.originId).firstOrNull;
    final dest =
        kAllStations.where((s) => s.id == fav.destinationId).firstOrNull;
    if (origin == null || dest == null) return;
    setState(() {
      _selectedOrigin = origin;
      _selectedDestination = dest;
      _recommendations = null;
      _timer?.cancel();
    });
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Text(
          'SUBWAY AGENT',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_recommendations != null)
            IconButton(
              icon: const Icon(LucideIcons.refreshCw),
              tooltip: 'Refresh',
              onPressed: _fetch,
            ),
          IconButton(
            icon: const Icon(LucideIcons.history),
            tooltip: 'Trip history',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TripHistoryScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.chartBarBig),
            tooltip: 'Stats',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StatsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.settings),
            tooltip: 'Settings',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(
                    currentTheme: widget.themeMode,
                    onThemeChanged: widget.onThemeChanged,
                  ),
                ),
              );
              _loadFavorites();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Near You GPS banner
          _NearYouBanner(
            onStationSelected: (s) => setState(() {
              _selectedOrigin = s;
              _recommendations = null;
              _timer?.cancel();
            }),
          ),
          // Favorites strip
          if (_favorites.isNotEmpty)
            _FavoritesStrip(
              favorites: _favorites,
              onTap: _fillFromFavorite,
              onDelete: (id) async {
                await _favService.deleteFavorite(id);
                _loadFavorites();
              },
            ),
          // Alert banner
          if (_alerts.isNotEmpty && !_alertDismissed)
            _AlertBanner(
              alerts: _alerts,
              onDismiss: () => setState(() => _alertDismissed = true),
            ),
          _buildSearchSection(),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: KeyedSubtree(
                key: ValueKey(
                  _loading && _recommendations == null
                      ? 'loading'
                      : _error != null
                          ? 'error'
                          : _recommendations == null
                              ? 'empty'
                              : 'content',
                ),
                child: _buildBody(),
              ),
            ),
          ),
          if (_lastUpdated != null) _buildFooter(),
        ],
      ),
    );
  }

  // ── Station search section ─────────────────────────────────────────────────

  Widget _buildSearchSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _StationAutocomplete(
            label: 'From',
            icon: LucideIcons.navigation,
            initialValue: _selectedOrigin?.name,
            onSelected: (s) => setState(() {
              _selectedOrigin = s;
              _recommendations = null;
              _timer?.cancel();
            }),
          ),
          const SizedBox(height: 8),
          _StationAutocomplete(
            label: 'To',
            icon: LucideIcons.mapPin,
            initialValue: _selectedDestination?.name,
            onSelected: (s) => setState(() {
              _selectedDestination = s;
              _recommendations = null;
              _timer?.cancel();
            }),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: (_selectedOrigin != null && _selectedDestination != null)
                ? () {
                    HapticFeedback.lightImpact();
                    _fetch();
                  }
                : null,
            icon: const Icon(LucideIcons.search),
            label: const Text('Find Trains'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFCCC0A),
              foregroundColor: Colors.black,
              disabledBackgroundColor:
                  isDark ? const Color(0xFF3A3A3C) : const Color(0xFFDDDDE0),
              disabledForegroundColor: Colors.grey,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  // ── Body ──────────────────────────────────────────────────────────────────

  Widget _buildLoadingShimmer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Shimmer.fromColors(
      baseColor: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE0E0E0),
      highlightColor: isDark ? const Color(0xFF3A3A3C) : const Color(0xFFF5F5F5),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        itemCount: 3,
        itemBuilder: (_, __) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE0E0E0),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                          height: 14,
                          width: double.infinity,
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 8)),
                      Container(height: 11, width: 160, color: Colors.white),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Container(height: 1, color: Colors.white),
              const SizedBox(height: 14),
              Container(
                  height: 64,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12))),
              const SizedBox(height: 10),
              Container(
                  height: 64,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.wifiOff, color: Colors.grey, size: 52),
              const SizedBox(height: 16),
              const Text('Could not load train data',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              const SizedBox(height: 8),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _fetch,
                icon: const Icon(LucideIcons.refreshCw),
                label: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_loading && _recommendations == null) {
      return _buildLoadingShimmer();
    }

    if (_recommendations == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.trainFront,
                  color: Color(0xFFFCCC0A), size: 52),
              const SizedBox(height: 16),
              const Text('Select stations above',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              const SizedBox(height: 8),
              const Text(
                  'Enter a from and to station, then tap Find Trains.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
      );
    }

    if (_recommendations!.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.trainFront, color: Colors.grey, size: 52),
              const SizedBox(height: 16),
              Text('No trains from ${_selectedOrigin?.name ?? 'origin'}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16)),
              const SizedBox(height: 8),
              const Text(
                  'Service may not be running at this hour.\nCheck back during normal service hours.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      itemCount: _recommendations!.length,
      itemBuilder: (ctx, i) {
        final rec = _recommendations![i];
        return _AnimatedCard(
          delayMs: i * 80,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MapScreen(recommendation: rec),
                ),
              ).then((_) => _loadFavorites());
            },
            child: _RecommendationCard(rec: rec, index: i),
          ),
        );
      },
    );
  }

  Widget _buildFooter() {
    final t = _lastUpdated!;
    final h = t.hour, m = t.minute, s = t.second;
    final period = h < 12 ? 'AM' : 'PM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final ts =
        '$h12:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')} $period';
    return Container(
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        'Updated $ts · auto-refreshes every 30s',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.grey, fontSize: 11),
      ),
    );
  }
}

// ── Near You GPS banner ───────────────────────────────────────────────────────

class _NearYouBanner extends StatefulWidget {
  final ValueChanged<SubwayStation> onStationSelected;

  const _NearYouBanner({required this.onStationSelected});

  @override
  State<_NearYouBanner> createState() => _NearYouBannerState();
}

class _NearYouBannerState extends State<_NearYouBanner> {
  SubwayStation? _nearest;
  bool _loading = true;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _detect();
  }

  Future<void> _detect() async {
    try {
      final granted = await TripService.requestPermission();
      if (!granted) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final pos = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.low),
          );
      // Find nearest station within 1km
      SubwayStation? best;
      double bestDist = 1000;
      for (final s in kAllStations) {
        final d = Geolocator.distanceBetween(
            pos.latitude, pos.longitude, s.lat, s.lng);
        if (d < bestDist) {
          bestDist = d;
          best = s;
        }
      }
      if (mounted) setState(() {
        _nearest = best;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _dismissed || _nearest == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF3A2E00),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFCCC0A), width: 1),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.mapPin, color: Color(0xFFFCCC0A), size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Near you',
                      style: TextStyle(
                          color: Color(0xFFFCCC0A),
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                  Text(
                    _nearest!.name,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    _nearest!.lines.join(' · '),
                    style: const TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                widget.onStationSelected(_nearest!);
                setState(() => _dismissed = true);
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
              ),
              child: const Text('Set as From',
                  style: TextStyle(
                      color: Color(0xFFFCCC0A), fontSize: 11, fontWeight: FontWeight.bold)),
            ),
            IconButton(
              icon: const Icon(LucideIcons.x, color: Colors.grey, size: 16),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => setState(() => _dismissed = true),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Favorites strip ───────────────────────────────────────────────────────────

class _FavoritesStrip extends StatelessWidget {
  final List<FavoriteRoute> favorites;
  final ValueChanged<FavoriteRoute> onTap;
  final ValueChanged<String> onDelete;

  const _FavoritesStrip({
    required this.favorites,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: Theme.of(context).cardColor,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: favorites.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final fav = favorites[i];
            return GestureDetector(
              onLongPress: () async {
                final del = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Remove favorite?'),
                    content: Text(fav.label,
                        style: const TextStyle(color: Colors.grey)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Remove',
                              style: TextStyle(color: Colors.red))),
                    ],
                  ),
                );
                if (del == true) onDelete(fav.id);
              },
              child: ActionChip(
                avatar: const Icon(LucideIcons.bookmark,
                    size: 14, color: Color(0xFFFCCC0A)),
                label: Text(fav.label,
                    style: const TextStyle(fontSize: 11)),
                backgroundColor:
                    isDark ? const Color(0xFF3A3A3C) : const Color(0xFFEEEEF3),
                onPressed: () => onTap(fav),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                visualDensity: VisualDensity.compact,
              ),
            );
          },
        ),
      ),
    );
  }
}

// ── Alert banner ──────────────────────────────────────────────────────────────

class _AlertBanner extends StatelessWidget {
  final List<ServiceAlert> alerts;
  final VoidCallback onDismiss;

  const _AlertBanner({required this.alerts, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final first = alerts.first;
    return Container(
      color: const Color(0xFF3A2E00),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Row(
        children: [
          const Icon(LucideIcons.triangleAlert,
              color: Color(0xFFFCCC0A), size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '[${first.routeId}] ${first.header}',
              style: const TextStyle(color: Color(0xFFFCCC0A), fontSize: 11),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.x, color: Colors.grey, size: 15),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

// ── Station autocomplete field ─────────────────────────────────────────────────

class _StationAutocomplete extends StatelessWidget {
  final String label;
  final ValueChanged<SubwayStation> onSelected;
  final IconData icon;
  final String? initialValue;

  const _StationAutocomplete({
    required this.label,
    required this.onSelected,
    this.icon = LucideIcons.mapPin,
    this.initialValue,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fillColor = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFF0F0F5);

    return Autocomplete<SubwayStation>(
      displayStringForOption: (s) => s.name,
      initialValue: initialValue != null
          ? TextEditingValue(text: initialValue!)
          : null,
      optionsBuilder: (TextEditingValue textValue) {
        if (textValue.text.isEmpty) return const [];
        final query = textValue.text.toLowerCase();
        return kAllStations
            .where((s) => s.name.toLowerCase().contains(query))
            .take(6);
      },
      onSelected: (SubwayStation selection) {
        onSelected(selection);
        FocusScope.of(context).unfocus();
      },
      fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
        return TextField(
          controller: textController,
          focusNode: focusNode,
          style: TextStyle(color: isDark ? Colors.white : Colors.black87),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: const TextStyle(color: Colors.grey),
            filled: true,
            fillColor: fillColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            prefixIcon:
                Icon(icon, color: const Color(0xFFFCCC0A), size: 20),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          ),
        );
      },
      optionsViewBuilder: (context, onAutocompleteSelected, options) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260, maxWidth: 400),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final station = options.elementAt(index);
                  return InkWell(
                    onTap: () => onAutocompleteSelected(station),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Wrap(
                            spacing: 3,
                            children: station.lines
                                .take(4)
                                .map((l) => _RouteBadge(l, size: 11))
                                .toList(),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              station.name,
                              style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black87,
                                  fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

// ── Card ──────────────────────────────────────────────────────────────────────

class _RecommendationCard extends StatelessWidget {
  final RouteRecommendation rec;
  final int index;

  const _RecommendationCard({required this.rec, required this.index});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final originArrival = rec.primaryArrivalAtOrigin;
    if (originArrival == null) return const SizedBox.shrink();

    final minsAway = originArrival.difference(now).inMinutes;
    final minsAwayStr = minsAway <= 0 ? 'Arriving now' : 'in $minsAway min';
    final routeLetter = rec.primaryTrain.routeId;

    return Card(
      color: Theme.of(context).cardColor,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────────
            Row(
              children: [
                _RouteBadge(routeLetter),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$routeLetter Train · $minsAwayStr',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                      ),
                      Text(
                        '${rec.origin.name} at ${_fmt(originArrival)}',
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronRight, color: Colors.grey, size: 20),
              ],
            ),

            const SizedBox(height: 14),
            Divider(color: Theme.of(context).dividerColor, height: 1),
            const SizedBox(height: 14),

            // ── Option 1: Stay on primary ────────────────────────────────
            _OptionRow(
              routeLetter: routeLetter,
              label: 'Stay on $routeLetter',
              detail: rec.primaryArrivalAtDestination != null
                  ? '${rec.destination.name} at ${_fmt(rec.primaryArrivalAtDestination!)} '
                      '(${_mins(now, rec.primaryArrivalAtDestination!)} min)'
                  : 'Arrival time unavailable',
              isRecommended: !rec.shouldTransfer,
              savedTime: null,
            ),

            const SizedBox(height: 10),

            // ── Option 2: Transfer ───────────────────────────────────────
            if (rec.connectingNTrain != null && rec.transferStation != null)
              _OptionRow(
                routeLetter: rec.connectingNTrain!.routeId,
                label:
                    'Transfer to ${rec.connectingNTrain!.routeId} at ${rec.transferStation!.name}',
                detail: _transferDetail(now, rec),
                isRecommended: rec.shouldTransfer,
                savedTime: rec.timeSaved,
              )
            else if (rec.transferStation != null)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Row(
                  children: [
                    Icon(LucideIcons.info, size: 15, color: Colors.grey),
                    SizedBox(width: 6),
                    Text('No connecting train available',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _transferDetail(DateTime now, RouteRecommendation rec) {
    final n = rec.connectingNTrain!;
    final parts = <String>[];
    final transferStopId = rec.transferStopId;
    if (transferStopId != null && n.arrivalAt(transferStopId) != null) {
      parts.add(
          '${rec.connectingNTrain!.routeId} at ${rec.transferStation!.name}: ${_fmt(n.arrivalAt(transferStopId)!)}');
    }
    if (rec.connectingArrivalAtDestination != null) {
      parts.add(
          '${rec.destination.name}: ${_fmt(rec.connectingArrivalAtDestination!)} '
          '(${_mins(now, rec.connectingArrivalAtDestination!)} min)');
    }
    return parts.join(' → ');
  }

  String _fmt(DateTime dt) {
    final h = dt.hour, m = dt.minute;
    final period = h < 12 ? 'AM' : 'PM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  int _mins(DateTime now, DateTime target) =>
      target.difference(now).inMinutes.clamp(0, 999);
}

// ── Option row ────────────────────────────────────────────────────────────────

class _OptionRow extends StatelessWidget {
  final String routeLetter;
  final String label;
  final String detail;
  final bool isRecommended;
  final Duration? savedTime;

  const _OptionRow({
    required this.routeLetter,
    required this.label,
    required this.detail,
    required this.isRecommended,
    required this.savedTime,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isRecommended
        ? (isDark ? const Color(0xFF1A3A1A) : const Color(0xFFE8F5E9))
        : (isDark ? const Color(0xFF3A3A3C) : const Color(0xFFF0F0F5));
    final borderColor =
        isRecommended ? Colors.green.shade700 : Colors.transparent;
    final textColor = isDark ? Colors.white : Colors.black87;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RouteBadge(routeLetter),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(label,
                          style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 13),
                          overflow: TextOverflow.ellipsis),
                    ),
                    if (isRecommended) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green.shade700,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              savedTime != null
                                  ? LucideIcons.zap
                                  : LucideIcons.check,
                              size: 10,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              savedTime != null
                                  ? '${savedTime!.inMinutes} min faster'
                                  : 'Recommended',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(detail,
                    style:
                        const TextStyle(color: Colors.grey, fontSize: 11.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Animated card entrance ────────────────────────────────────────────────────

class _AnimatedCard extends StatefulWidget {
  final Widget child;
  final int delayMs;

  const _AnimatedCard({required this.child, this.delayMs = 0});

  @override
  State<_AnimatedCard> createState() => _AnimatedCardState();
}

class _AnimatedCardState extends State<_AnimatedCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _opacity;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 380));
    _opacity = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    if (widget.delayMs == 0) {
      _ctrl.forward();
    } else {
      Future.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

// ── Route badge (MTA yellow circle) ──────────────────────────────────────────

class _RouteBadge extends StatelessWidget {
  final String letter;
  final double size;

  const _RouteBadge(this.letter, {this.size = 20});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size * 1.8,
      height: size * 1.8,
      decoration: const BoxDecoration(
        color: Color(0xFFFCCC0A),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          letter,
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
            fontSize: size,
          ),
        ),
      ),
    );
  }
}
