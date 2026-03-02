import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/subway_stations.dart';
import '../models/trip_record.dart';

class TripService {
  static const _prefKey = 'trip_history_v1';
  static const _maxTrips = 50;

  // ── Persistence ────────────────────────────────────────────────────────────

  Future<List<TripRecord>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_prefKey) ?? [];
    final records = <TripRecord>[];
    for (final s in raw) {
      try {
        records.add(TripRecord.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {
        // Skip corrupt entries
      }
    }
    return records; // Already newest-first (prepended on save)
  }

  Future<void> saveTrip(TripRecord trip) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(_prefKey) ?? [];
    final updated = [jsonEncode(trip.toJson()), ...existing];
    // Cap at max trips
    if (updated.length > _maxTrips) updated.removeRange(_maxTrips, updated.length);
    await prefs.setStringList(_prefKey, updated);
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey);
  }

  // ── GPS helpers ────────────────────────────────────────────────────────────

  /// Returns true if [pos] is within [radiusM] metres of [station].
  static bool isNear(
    SubwayStation station,
    Position pos, {
    double radiusM = 250,
  }) {
    final dist = Geolocator.distanceBetween(
      pos.latitude,
      pos.longitude,
      station.lat,
      station.lng,
    );
    return dist <= radiusM;
  }

  /// Requests location permission. Returns true if granted.
  static Future<bool> requestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }
}
