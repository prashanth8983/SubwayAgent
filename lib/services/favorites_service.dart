import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/favorite_route.dart';

class FavoritesService {
  static const _favKey = 'favorites_v1';
  static const _homeStationKey = 'home_station_id';
  static const _homeDestKey = 'home_dest_id';
  static const _commuteKey = 'commute_settings_v1';

  // ── Favorite routes ──────────────────────────────────────────────────────

  Future<List<FavoriteRoute>> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_favKey) ?? [];
    return raw
        .map(FavoriteRoute.tryParse)
        .whereType<FavoriteRoute>()
        .toList();
  }

  Future<void> saveFavorite(FavoriteRoute route) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await loadFavorites();
    // Avoid duplicates by same origin+dest
    if (existing.any((f) =>
        f.originId == route.originId &&
        f.destinationId == route.destinationId)) {
      return;
    }
    existing.insert(0, route);
    await prefs.setStringList(
        _favKey, existing.map((f) => jsonEncode(f.toJson())).toList());
  }

  Future<void> deleteFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await loadFavorites();
    existing.removeWhere((f) => f.id == id);
    await prefs.setStringList(
        _favKey, existing.map((f) => jsonEncode(f.toJson())).toList());
  }

  // ── Home station ─────────────────────────────────────────────────────────

  Future<String?> loadHomeStationId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_homeStationKey);
  }

  Future<void> saveHomeStationId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_homeStationKey);
    } else {
      await prefs.setString(_homeStationKey, id);
    }
  }

  Future<String?> loadHomeDestId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_homeDestKey);
  }

  Future<void> saveHomeDestId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_homeDestKey);
    } else {
      await prefs.setString(_homeDestKey, id);
    }
  }

  // ── Commute settings ─────────────────────────────────────────────────────

  Future<CommuteSettings> loadCommuteSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_commuteKey);
    if (raw == null) return const CommuteSettings();
    try {
      return CommuteSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const CommuteSettings();
    }
  }

  Future<void> saveCommuteSettings(CommuteSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_commuteKey, jsonEncode(settings.toJson()));
  }
}

// ── Commute settings model ───────────────────────────────────────────────────

class CommuteSettings {
  final bool notificationsEnabled;
  final int? morningHour;
  final int? morningMinute;
  final String? morningOriginId;
  final String? morningOriginName;
  final String? morningDestId;
  final String? morningDestName;
  final int? eveningHour;
  final int? eveningMinute;
  final String? eveningOriginId;
  final String? eveningOriginName;
  final String? eveningDestId;
  final String? eveningDestName;

  const CommuteSettings({
    this.notificationsEnabled = false,
    this.morningHour,
    this.morningMinute,
    this.morningOriginId,
    this.morningOriginName,
    this.morningDestId,
    this.morningDestName,
    this.eveningHour,
    this.eveningMinute,
    this.eveningOriginId,
    this.eveningOriginName,
    this.eveningDestId,
    this.eveningDestName,
  });

  Map<String, dynamic> toJson() => {
        'notificationsEnabled': notificationsEnabled,
        'morningHour': morningHour,
        'morningMinute': morningMinute,
        'morningOriginId': morningOriginId,
        'morningOriginName': morningOriginName,
        'morningDestId': morningDestId,
        'morningDestName': morningDestName,
        'eveningHour': eveningHour,
        'eveningMinute': eveningMinute,
        'eveningOriginId': eveningOriginId,
        'eveningOriginName': eveningOriginName,
        'eveningDestId': eveningDestId,
        'eveningDestName': eveningDestName,
      };

  factory CommuteSettings.fromJson(Map<String, dynamic> j) => CommuteSettings(
        notificationsEnabled: j['notificationsEnabled'] as bool? ?? false,
        morningHour: j['morningHour'] as int?,
        morningMinute: j['morningMinute'] as int?,
        morningOriginId: j['morningOriginId'] as String?,
        morningOriginName: j['morningOriginName'] as String?,
        morningDestId: j['morningDestId'] as String?,
        morningDestName: j['morningDestName'] as String?,
        eveningHour: j['eveningHour'] as int?,
        eveningMinute: j['eveningMinute'] as int?,
        eveningOriginId: j['eveningOriginId'] as String?,
        eveningOriginName: j['eveningOriginName'] as String?,
        eveningDestId: j['eveningDestId'] as String?,
        eveningDestName: j['eveningDestName'] as String?,
      );

  CommuteSettings copyWith({
    bool? notificationsEnabled,
    int? morningHour,
    int? morningMinute,
    String? morningOriginId,
    String? morningOriginName,
    String? morningDestId,
    String? morningDestName,
    int? eveningHour,
    int? eveningMinute,
    String? eveningOriginId,
    String? eveningOriginName,
    String? eveningDestId,
    String? eveningDestName,
  }) =>
      CommuteSettings(
        notificationsEnabled:
            notificationsEnabled ?? this.notificationsEnabled,
        morningHour: morningHour ?? this.morningHour,
        morningMinute: morningMinute ?? this.morningMinute,
        morningOriginId: morningOriginId ?? this.morningOriginId,
        morningOriginName: morningOriginName ?? this.morningOriginName,
        morningDestId: morningDestId ?? this.morningDestId,
        morningDestName: morningDestName ?? this.morningDestName,
        eveningHour: eveningHour ?? this.eveningHour,
        eveningMinute: eveningMinute ?? this.eveningMinute,
        eveningOriginId: eveningOriginId ?? this.eveningOriginId,
        eveningOriginName: eveningOriginName ?? this.eveningOriginName,
        eveningDestId: eveningDestId ?? this.eveningDestId,
        eveningDestName: eveningDestName ?? this.eveningDestName,
      );
}
