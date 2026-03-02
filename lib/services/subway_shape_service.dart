import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Fetches NYC subway route geometry from the NYC Open Data GeoJSON endpoint.
/// Results are cached in memory for the app session.
///
/// Falls back to an empty map (no shapes) if the fetch fails — the map screen
/// already has station-to-station straight-line polylines as a fallback.
class SubwayShapeService {
  SubwayShapeService._();
  static final SubwayShapeService _instance = SubwayShapeService._();
  static SubwayShapeService get instance => _instance;

  // Cache: single-letter routeId → list of shape segments (one per GeoJSON feature)
  Map<String, List<List<LatLng>>>? _cache;
  bool _loading = false;

  // NYC Open Data — Subway Lines GeoJSON
  // Dataset: https://data.cityofnewyork.us/Transportation/Subway-Lines/3qem-6v3v
  static const _url =
      'https://data.cityofnewyork.us/api/geospatial/3qem-6v3v'
      '?method=export&type=GeoJSON';

  /// Returns cached segments map, fetching if needed. Never throws — returns
  /// empty map on failure so callers can fall back to station polylines.
  Future<Map<String, List<List<LatLng>>>> getRoutes() async {
    if (_cache != null) return _cache!;
    if (_loading) {
      // Wait for in-progress fetch
      while (_loading) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      return _cache ?? {};
    }
    _loading = true;
    try {
      final response = await http
          .get(Uri.parse(_url))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        _cache = _parseGeoJson(response.body);
      }
    } catch (_) {
      // Silently fail — fallback to station polylines
    } finally {
      _loading = false;
    }
    return _cache ?? {};
  }

  Map<String, List<List<LatLng>>> _parseGeoJson(String body) {
    final result = <String, List<List<LatLng>>>{};
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final features = json['features'] as List<dynamic>;

      for (final feature in features) {
        final props = feature['properties'] as Map<String, dynamic>? ?? {};
        final geom = feature['geometry'] as Map<String, dynamic>? ?? {};

        final rawId = (props['rt_symbol'] ??
                props['name'] ??
                props['route_id'] ??
                props['line'])
            ?.toString();
        if (rawId == null || rawId.isEmpty) continue;

        // Split combined symbols like "NQR" or "A C E" into individual letters.
        final routeLetters = rawId
            .replaceAll(RegExp(r'\s'), '')
            .split('')
            .where((c) => RegExp(r'[A-Z0-9]').hasMatch(c))
            .toList();
        if (routeLetters.isEmpty) continue;

        final type = geom['type'] as String? ?? '';
        final coords = geom['coordinates'];
        if (coords == null) continue;

        // Each GeoJSON feature becomes one segment (or one per LineString in
        // a MultiLineString). Keeping them separate avoids cross-branch jumps.
        final segments = <List<LatLng>>[];

        if (type == 'LineString') {
          final pts = _coordsToLatLng(coords as List);
          if (pts.length >= 2) segments.add(pts);
        } else if (type == 'MultiLineString') {
          for (final line in coords as List) {
            final pts = _coordsToLatLng(line as List);
            if (pts.length >= 2) segments.add(pts);
          }
        }

        for (final letter in routeLetters) {
          result.update(
            letter,
            (existing) => existing..addAll(segments),
            ifAbsent: () => List.from(segments),
          );
        }
      }
    } catch (_) {
      // Malformed JSON — return empty
    }
    return result;
  }

  static List<LatLng> _coordsToLatLng(List coords) {
    final pts = <LatLng>[];
    for (final c in coords) {
      pts.add(LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()));
    }
    return pts;
  }

  /// Finds the best matching segment for [from]→[to] among all shape segments
  /// for a route, then extracts the contiguous portion between those endpoints.
  ///
  /// "Best" = the segment where the combined squared-distance from both
  /// [from] and [to] to their nearest point on the segment is minimised.
  /// This correctly handles routes stored as multiple disconnected features
  /// (e.g. a Bay Ridge branch + shared trunk for the R train).
  static List<LatLng> extractBestSegment(
    List<List<LatLng>> segments,
    double fromLat,
    double fromLng,
    double toLat,
    double toLng,
  ) {
    List<LatLng>? best;
    double bestScore = double.infinity;

    for (final seg in segments) {
      if (seg.length < 2) continue;

      final fi = _closestIdx(seg, fromLat, fromLng);
      final ti = _closestIdx(seg, toLat, toLng);
      if (fi == ti) continue; // degenerate — skip

      // Score = sum of squared distances; lower = better match
      final score = _sqDist(seg[fi].latitude, seg[fi].longitude, fromLat, fromLng) +
          _sqDist(seg[ti].latitude, seg[ti].longitude, toLat, toLng);

      if (score < bestScore) {
        bestScore = score;
        final lo = fi < ti ? fi : ti;
        final hi = fi < ti ? ti : fi;
        final slice = seg.sublist(lo, hi + 1);
        best = fi <= ti ? slice : slice.reversed.toList();
      }
    }

    return best ?? [];
  }

  static int _closestIdx(List<LatLng> pts, double lat, double lng) {
    var best = 0;
    var bestD = _sqDist(pts[0].latitude, pts[0].longitude, lat, lng);
    for (var i = 1; i < pts.length; i++) {
      final d = _sqDist(pts[i].latitude, pts[i].longitude, lat, lng);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  static double _sqDist(double lat1, double lng1, double lat2, double lng2) {
    final dl = lat1 - lat2;
    final dn = lng1 - lng2;
    return dl * dl + dn * dn;
  }
}
