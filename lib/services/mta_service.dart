import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../data/subway_stations.dart';
import '../models/train_arrival.dart';
import '../utils/proto_reader.dart';

// GTFS-RT feed for N, Q, R, W trains (no API key required as of v2)
const _feedUrl =
    'https://api-endpoint.mta.info/Dataservice/mtagtfsfeeds/nyct%2Fgtfs-nqrw';

// Minimum minutes at transfer stop to make the transfer feasible
const _transferBufferMinutes = 1;

class MtaService {
  Future<List<RouteRecommendation>> fetchRecommendations({
    required SubwayStation origin,
    required SubwayStation destination,
  }) async {
    final bytes = await _fetchFeed();
    final isNorthbound = destination.sortIndex > origin.sortIndex;

    final originStopId =
        isNorthbound ? origin.northboundId : origin.southboundId;
    final destStopId =
        isNorthbound ? destination.northboundId : destination.southboundId;

    // Find ALL intermediate transfer stations
    final allTransferStations =
        _findAllTransferStations(origin, destination, isNorthbound);

    final transferStopIds = allTransferStations
        .map((s) => isNorthbound ? s.northboundId : s.southboundId)
        .toSet();

    // Watch all needed stops
    final watchedStopIds = <String>{
      originStopId,
      destStopId,
      ...transferStopIds,
    };

    final primaryLines = origin.lines.toSet();
    final destLines = destination.lines.toSet();
    final connectingLines = destLines.difference(primaryLines);
    final allowedRoutes = {...primaryLines, ...connectingLines};

    final arrivals = _parseFeed(bytes, watchedStopIds, allowedRoutes);

    return _buildRecommendations(
      arrivals: arrivals,
      origin: origin,
      destination: destination,
      allTransferStations: allTransferStations,
      isNorthbound: isNorthbound,
      originStopId: originStopId,
      destStopId: destStopId,
      primaryLines: primaryLines,
      connectingLines: connectingLines,
    );
  }

  // ── Transfer station discovery ────────────────────────────────────────────

  /// Returns ALL intermediate stations served by BOTH a primary line AND a
  /// connecting line that also serves the destination.
  List<SubwayStation> _findAllTransferStations(
    SubwayStation origin,
    SubwayStation destination,
    bool isNorthbound,
  ) {
    final primaryLines = origin.lines.toSet();
    final destLines = destination.lines.toSet();
    final connectingLines = destLines.difference(primaryLines);

    if (connectingLines.isEmpty) return [];

    final candidates = kAllStations.where((s) {
      final inRange = isNorthbound
          ? s.sortIndex > origin.sortIndex &&
              s.sortIndex < destination.sortIndex
          : s.sortIndex < origin.sortIndex &&
              s.sortIndex > destination.sortIndex;
      if (!inRange) return false;
      final sLines = s.lines.toSet();
      return sLines.intersection(primaryLines).isNotEmpty &&
          sLines.intersection(connectingLines).isNotEmpty;
    }).toList();

    candidates.sort((a, b) => isNorthbound
        ? a.sortIndex.compareTo(b.sortIndex)
        : b.sortIndex.compareTo(a.sortIndex));
    return candidates;
  }

  // ── Network ───────────────────────────────────────────────────────────────

  Future<Uint8List> _fetchFeed() async {
    final response = await http
        .get(Uri.parse(_feedUrl))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('MTA API error: HTTP ${response.statusCode}');
    }
    return response.bodyBytes;
  }

  // ── Protobuf parsing ──────────────────────────────────────────────────────

  List<TrainArrival> _parseFeed(
    Uint8List bytes,
    Set<String> watchedStopIds,
    Set<String> allowedRoutes,
  ) {
    final reader = ProtoReader(bytes);
    final arrivals = <TrainArrival>[];
    final now = DateTime.now();

    while (reader.hasMore) {
      final tag = reader.nextTag();
      if (tag == null) break;
      if (tag.field == 2 && tag.wire == 2) {
        // FeedMessage.entity (repeated FeedEntity)
        final arrival = _parseEntity(
            reader.readEmbedded(), now, watchedStopIds, allowedRoutes);
        if (arrival != null) arrivals.add(arrival);
      } else {
        reader.skip(tag.wire);
      }
    }

    return arrivals;
  }

  TrainArrival? _parseEntity(
    ProtoReader reader,
    DateTime now,
    Set<String> watchedStopIds,
    Set<String> allowedRoutes,
  ) {
    while (reader.hasMore) {
      final tag = reader.nextTag();
      if (tag == null) break;
      // NYCT uses field 3 for trip_update (non-standard); the spec says field 5
      if ((tag.field == 3 || tag.field == 5) && tag.wire == 2) {
        return _parseTripUpdate(
            reader.readEmbedded(), now, watchedStopIds, allowedRoutes);
      }
      reader.skip(tag.wire);
    }
    return null;
  }

  TrainArrival? _parseTripUpdate(
    ProtoReader reader,
    DateTime now,
    Set<String> watchedStopIds,
    Set<String> allowedRoutes,
  ) {
    String? routeId, tripId;
    final stopArrivals = <String, DateTime>{};

    while (reader.hasMore) {
      final tag = reader.nextTag();
      if (tag == null) break;

      if (tag.field == 1 && tag.wire == 2) {
        // TripUpdate.trip (TripDescriptor)
        (tripId, routeId) = _parseTripDescriptor(reader.readEmbedded());
      } else if (tag.field == 2 && tag.wire == 2) {
        // TripUpdate.stop_time_update (repeated StopTimeUpdate)
        final (stopId, time) = _parseStopTimeUpdate(reader.readEmbedded());
        if (stopId != null && time != null && watchedStopIds.contains(stopId)) {
          // Only record the first (earliest) arrival time per stop
          stopArrivals[stopId] ??= time;
        }
      } else {
        reader.skip(tag.wire);
      }
    }

    // NYCT often omits route_id from TripDescriptor; extract from trip_id instead.
    // Trip IDs follow the pattern "HHMMSS_X..{N|S}##R" where X is the route letter.
    if (routeId == null && tripId != null) {
      final idx = tripId.lastIndexOf('_');
      if (idx != -1 && idx + 1 < tripId.length) {
        routeId = tripId[idx + 1];
      }
    }

    if (routeId == null || !allowedRoutes.contains(routeId)) return null;
    if (stopArrivals.isEmpty) return null;

    return TrainArrival(
      routeId: routeId,
      tripId: tripId ?? '',
      stopArrivals: stopArrivals,
    );
  }

  (String? tripId, String? routeId) _parseTripDescriptor(ProtoReader reader) {
    String? tripId, routeId;
    while (reader.hasMore) {
      final tag = reader.nextTag();
      if (tag == null) break;
      if (tag.field == 1 && tag.wire == 2) {
        tripId = reader.readString();
      } else if (tag.field == 5 && tag.wire == 2) {
        routeId = reader.readString();
      } else {
        reader.skip(tag.wire);
      }
    }
    return (tripId, routeId);
  }

  (String? stopId, DateTime? time) _parseStopTimeUpdate(ProtoReader reader) {
    String? stopId;
    DateTime? time;
    while (reader.hasMore) {
      final tag = reader.nextTag();
      if (tag == null) break;
      if (tag.field == 4 && tag.wire == 2) {
        // StopTimeUpdate.stop_id
        stopId = reader.readString();
      } else if ((tag.field == 2 || tag.field == 3) && tag.wire == 2) {
        // arrival (2) or departure (3) — prefer arrival, fall back to departure
        time ??= _parseStopTimeEvent(reader.readEmbedded());
      } else {
        reader.skip(tag.wire);
      }
    }
    return (stopId, time);
  }

  DateTime? _parseStopTimeEvent(ProtoReader reader) {
    while (reader.hasMore) {
      final tag = reader.nextTag();
      if (tag == null) break;
      if (tag.field == 2 && tag.wire == 0) {
        // StopTimeEvent.time (int64 Unix seconds)
        final secs = reader.readVarint();
        return DateTime.fromMillisecondsSinceEpoch(secs * 1000);
      }
      reader.skip(tag.wire);
    }
    return null;
  }

  // ── Recommendation logic ──────────────────────────────────────────────────

  List<RouteRecommendation> _buildRecommendations({
    required List<TrainArrival> arrivals,
    required SubwayStation origin,
    required SubwayStation destination,
    required List<SubwayStation> allTransferStations,
    required bool isNorthbound,
    required String originStopId,
    required String destStopId,
    required Set<String> primaryLines,
    required Set<String> connectingLines,
  }) {
    final now = DateTime.now();

    // Primary trains: must stop at origin in the future
    final primaryTrains = arrivals
        .where((a) =>
            primaryLines.contains(a.routeId) &&
            a.stopArrivals.containsKey(originStopId) &&
            a.stopArrivals[originStopId]!.isAfter(now))
        .toList()
      ..sort((a, b) =>
          a.stopArrivals[originStopId]!.compareTo(b.stopArrivals[originStopId]!));

    // Connecting trains per transfer station
    final connectingByTransfer = <String, List<TrainArrival>>{};
    for (final ts in allTransferStations) {
      final tsStopId = isNorthbound ? ts.northboundId : ts.southboundId;
      if (connectingLines.isNotEmpty) {
        final ct = arrivals
            .where((a) =>
                connectingLines.contains(a.routeId) &&
                a.stopArrivals.containsKey(tsStopId) &&
                a.stopArrivals.containsKey(destStopId))
            .toList()
          ..sort((a, b) =>
              a.stopArrivals[tsStopId]!.compareTo(b.stopArrivals[tsStopId]!));
        connectingByTransfer[tsStopId] = ct;
      }
    }

    return primaryTrains.take(5).map((primary) {
      // Build transfer options for ALL transfer stations
      final options = <TransferOption>[];
      for (final ts in allTransferStations) {
        final tsStopId = isNorthbound ? ts.northboundId : ts.southboundId;
        if (!primary.stopArrivals.containsKey(tsStopId)) continue;
        final primaryAtTransfer = primary.stopArrivals[tsStopId]!;
        final earliest = primaryAtTransfer
            .add(const Duration(minutes: _transferBufferMinutes));
        final ct = connectingByTransfer[tsStopId] ?? [];
        final connecting = ct
            .where((c) => c.stopArrivals[tsStopId]!.isAfter(earliest))
            .firstOrNull;
        if (connecting == null) continue;
        final connectingDest = connecting.stopArrivals[destStopId];
        final primaryDest = primary.stopArrivals[destStopId];
        if (connectingDest == null) continue;
        final saved = primaryDest != null
            ? primaryDest.difference(connectingDest)
            : Duration.zero;
        if (saved.isNegative) continue; // not faster
        options.add(TransferOption(
          station: ts,
          connecting: connecting,
          connectingStopId: tsStopId,
          destinationStopId: destStopId,
          timeSaved: saved,
        ));
      }

      // Best option: most time saved
      options.sort((a, b) => b.timeSaved.compareTo(a.timeSaved));
      final best = options.firstOrNull;

      return RouteRecommendation(
        primaryTrain: primary,
        connectingTrain: best?.connecting,
        origin: origin,
        destination: destination,
        transferStation: best?.station,
        isNorthbound: isNorthbound,
        allTransferOptions: options,
      );
    }).toList();
  }
}
