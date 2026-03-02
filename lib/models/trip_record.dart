/// A recorded subway trip with actual GPS-measured duration.
class TripRecord {
  final String id;               // Milliseconds timestamp as unique ID
  final DateTime startTime;
  final DateTime endTime;
  final String originId;
  final String originName;
  final String destinationId;
  final String destinationName;
  final String primaryRoute;     // e.g. 'R', 'N'
  final bool usedTransfer;
  final String? transferStationName;
  final int? plannedMinutes;     // GTFS-RT predicted duration (may be null)
  final int actualMinutes;       // Wall-clock measured duration

  const TripRecord({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.originId,
    required this.originName,
    required this.destinationId,
    required this.destinationName,
    required this.primaryRoute,
    required this.usedTransfer,
    required this.actualMinutes,
    this.transferStationName,
    this.plannedMinutes,
  });

  /// Positive = finished faster than planned. Negative = slower.
  int? get savedMinutes =>
      plannedMinutes != null ? plannedMinutes! - actualMinutes : null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'startTime': startTime.millisecondsSinceEpoch,
        'endTime': endTime.millisecondsSinceEpoch,
        'originId': originId,
        'originName': originName,
        'destinationId': destinationId,
        'destinationName': destinationName,
        'primaryRoute': primaryRoute,
        'usedTransfer': usedTransfer,
        'transferStationName': transferStationName,
        'plannedMinutes': plannedMinutes,
        'actualMinutes': actualMinutes,
      };

  factory TripRecord.fromJson(Map<String, dynamic> j) => TripRecord(
        id: j['id'] as String,
        startTime: DateTime.fromMillisecondsSinceEpoch(j['startTime'] as int),
        endTime: DateTime.fromMillisecondsSinceEpoch(j['endTime'] as int),
        originId: j['originId'] as String,
        originName: j['originName'] as String,
        destinationId: j['destinationId'] as String,
        destinationName: j['destinationName'] as String,
        primaryRoute: j['primaryRoute'] as String,
        usedTransfer: j['usedTransfer'] as bool,
        transferStationName: j['transferStationName'] as String?,
        plannedMinutes: j['plannedMinutes'] as int?,
        actualMinutes: j['actualMinutes'] as int,
      );
}
