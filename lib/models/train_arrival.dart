import '../data/subway_stations.dart';

/// One possible transfer option for a journey.
class TransferOption {
  final SubwayStation station;
  final TrainArrival connecting;
  final String connectingStopId; // directional stop ID at transfer station
  final String destinationStopId;
  final Duration timeSaved;

  const TransferOption({
    required this.station,
    required this.connecting,
    required this.connectingStopId,
    required this.destinationStopId,
    required this.timeSaved,
  });

  DateTime? get arrivalAtTransfer => connecting.arrivalAt(connectingStopId);
  DateTime? get arrivalAtDestination => connecting.arrivalAt(destinationStopId);
}

/// Represents a single train trip's arrival times at relevant stops.
class TrainArrival {
  final String routeId; // e.g. 'R', 'N', 'Q', 'W'
  final String tripId;

  /// Keys are GTFS directional stop IDs (e.g. 'R42N', 'R41N', 'R31N').
  /// Values are the predicted/scheduled arrival time at that stop.
  final Map<String, DateTime> stopArrivals;

  const TrainArrival({
    required this.routeId,
    required this.tripId,
    required this.stopArrivals,
  });

  DateTime? arrivalAt(String stopId) => stopArrivals[stopId];
}

/// A recommended journey from [origin] to [destination].
///
/// If [transferStation] is non-null, a [connectingTrain] was found that
/// arrives at the destination faster by transferring at [transferStation].
class RouteRecommendation {
  final TrainArrival primaryTrain;
  final TrainArrival? connectingTrain;
  final SubwayStation origin;
  final SubwayStation destination;
  final SubwayStation? transferStation;
  final bool isNorthbound;

  /// All valid transfer options (may be empty). Best one is reflected in
  /// [connectingTrain] / [transferStation] / [shouldTransfer].
  final List<TransferOption> allTransferOptions;

  const RouteRecommendation({
    required this.primaryTrain,
    required this.origin,
    required this.destination,
    required this.isNorthbound,
    this.connectingTrain,
    this.transferStation,
    this.allTransferOptions = const [],
  });

  // ── Computed stop IDs ──────────────────────────────────────────────────

  String get originStopId =>
      isNorthbound ? origin.northboundId : origin.southboundId;
  String get destinationStopId =>
      isNorthbound ? destination.northboundId : destination.southboundId;
  String? get transferStopId => transferStation == null
      ? null
      : (isNorthbound
          ? transferStation!.northboundId
          : transferStation!.southboundId);

  // ── Arrival time accessors ─────────────────────────────────────────────

  DateTime? get primaryArrivalAtOrigin => primaryTrain.arrivalAt(originStopId);
  DateTime? get primaryArrivalAtDestination =>
      primaryTrain.arrivalAt(destinationStopId);
  DateTime? get connectingArrivalAtDestination =>
      connectingTrain?.arrivalAt(destinationStopId);
  DateTime? get connectingArrivalAtTransfer => transferStopId == null
      ? null
      : connectingTrain?.arrivalAt(transferStopId!);

  // ── Transfer logic ─────────────────────────────────────────────────────

  /// True if the connecting train reaches the destination faster.
  bool get shouldTransfer {
    if (connectingTrain == null || connectingArrivalAtDestination == null) {
      return false;
    }
    if (primaryArrivalAtDestination == null) return true;
    return connectingArrivalAtDestination!
        .isBefore(primaryArrivalAtDestination!);
  }

  /// How much time the transfer saves (null if not faster).
  Duration? get timeSaved {
    if (!shouldTransfer) return null;
    if (primaryArrivalAtDestination == null ||
        connectingArrivalAtDestination == null) return null;
    return primaryArrivalAtDestination!
        .difference(connectingArrivalAtDestination!);
  }

  // ── Backward-compatible aliases used by _RecommendationCard ───────────

  TrainArrival get rTrain => primaryTrain;
  TrainArrival? get connectingNTrain => connectingTrain;
  DateTime? get rArrivalAtlantic => primaryArrivalAtDestination;
}
