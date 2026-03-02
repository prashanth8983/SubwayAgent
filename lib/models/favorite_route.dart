import 'dart:convert';

class FavoriteRoute {
  final String id;
  final String originId;
  final String originName;
  final String destinationId;
  final String destinationName;

  const FavoriteRoute({
    required this.id,
    required this.originId,
    required this.originName,
    required this.destinationId,
    required this.destinationName,
  });

  String get label => '$originName → $destinationName';

  Map<String, dynamic> toJson() => {
        'id': id,
        'originId': originId,
        'originName': originName,
        'destinationId': destinationId,
        'destinationName': destinationName,
      };

  factory FavoriteRoute.fromJson(Map<String, dynamic> json) => FavoriteRoute(
        id: json['id'] as String,
        originId: json['originId'] as String,
        originName: json['originName'] as String,
        destinationId: json['destinationId'] as String,
        destinationName: json['destinationName'] as String,
      );

  static FavoriteRoute? tryParse(String raw) {
    try {
      return FavoriteRoute.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
