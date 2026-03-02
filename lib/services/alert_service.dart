import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../utils/proto_reader.dart';

class ServiceAlert {
  final String routeId;
  final String header;

  const ServiceAlert({required this.routeId, required this.header});
}

class AlertService {
  static const _url =
      'https://api-endpoint.mta.info/Dataservice/mtagtfsfeeds/camsys%2Fall-alerts';

  List<ServiceAlert>? _cache;
  DateTime? _cacheTime;

  Future<List<ServiceAlert>> fetchAlerts(List<String> routes) async {
    // Return cache if fresh (< 60 seconds)
    final now = DateTime.now();
    if (_cache != null &&
        _cacheTime != null &&
        now.difference(_cacheTime!).inSeconds < 60) {
      return _cache!.where((a) => routes.contains(a.routeId)).toList();
    }

    try {
      final res = await http.get(Uri.parse(_url)).timeout(
            const Duration(seconds: 10),
          );
      if (res.statusCode != 200) return [];
      final alerts = _parseAlerts(res.bodyBytes);
      _cache = alerts;
      _cacheTime = now;
      return alerts.where((a) => routes.contains(a.routeId)).toList();
    } catch (_) {
      return [];
    }
  }

  List<ServiceAlert> _parseAlerts(Uint8List bytes) {
    final alerts = <ServiceAlert>[];
    final feed = ProtoReader(bytes);
    while (feed.hasMore) {
      final tag = feed.nextTag();
      if (tag == null) break;
      if (tag.field == 2 && tag.wire == 2) {
        // FeedEntity
        final entity = feed.readEmbedded();
        final alert = _parseEntity(entity);
        if (alert != null) alerts.add(alert);
      } else {
        feed.skip(tag.wire);
      }
    }
    return alerts;
  }

  ServiceAlert? _parseEntity(ProtoReader entity) {
    String? header;
    final routeIds = <String>[];

    while (entity.hasMore) {
      final tag = entity.nextTag();
      if (tag == null) break;
      // field 5 = Alert
      if (tag.field == 5 && tag.wire == 2) {
        final alert = entity.readEmbedded();
        while (alert.hasMore) {
          final atag = alert.nextTag();
          if (atag == null) break;
          // field 1 = informed_entity (repeated)
          if (atag.field == 1 && atag.wire == 2) {
            final ie = alert.readEmbedded();
            String? rid;
            while (ie.hasMore) {
              final itag = ie.nextTag();
              if (itag == null) break;
              // field 5 = route_id
              if (itag.field == 5 && itag.wire == 2) {
                rid = ie.readString();
              } else {
                ie.skip(itag.wire);
              }
            }
            if (rid != null && rid.isNotEmpty) routeIds.add(rid);
          }
          // field 2 = header_text (TranslatedString)
          else if (atag.field == 2 && atag.wire == 2) {
            final ts = alert.readEmbedded();
            while (ts.hasMore) {
              final ttag = ts.nextTag();
              if (ttag == null) break;
              // field 1 = Translation
              if (ttag.field == 1 && ttag.wire == 2) {
                final trans = ts.readEmbedded();
                while (trans.hasMore) {
                  final vtag = trans.nextTag();
                  if (vtag == null) break;
                  // field 1 = text
                  if (vtag.field == 1 && vtag.wire == 2) {
                    header ??= trans.readString();
                  } else {
                    trans.skip(vtag.wire);
                  }
                }
              } else {
                ts.skip(ttag.wire);
              }
            }
          } else {
            alert.skip(atag.wire);
          }
        }
      } else {
        entity.skip(tag.wire);
      }
    }

    if (header == null || routeIds.isEmpty) return null;
    // Return one alert per route
    return ServiceAlert(routeId: routeIds.first, header: header);
  }
}
