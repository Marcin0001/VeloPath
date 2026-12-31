import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/avoided_point.dart';
import '../models/generated_route.dart';
import '../models/route_generation_error.dart';
import '../widgets/bike_profile_selector.dart';

class RoutingApiService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  final String baseUrl;
  final http.Client _client;
  final Duration timeout;

  RoutingApiService({
    this.baseUrl = defaultBaseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 1000),
  }) : _client = client ?? http.Client();

  Future<GeneratedRoute> generateLoop({
    required LatLng startPoint,
    required double distanceKm,
    required BikeProfile profile,
    List<AvoidedPoint> avoidedPoints = const [],
    int nWaypoints = 3,
  }) {
    return _postForRoute(
      path: '/api/route/loop',
      payload: {
        'start_lat': startPoint.latitude,
        'start_lon': startPoint.longitude,
        'distance_km': distanceKm,
        'profile': _mapProfile(profile),
        'n_waypoints': nWaypoints,
        'avoided_points': _serializeAvoidedPoints(avoidedPoints),
      },
    );
  }

  Future<GeneratedRoute> generateReturnRoute({
    required LatLng startPoint,
    required LatLng currentPosition,
    required BikeProfile profile,
    List<LatLng> drivenPoints = const [],
    List<AvoidedPoint> avoidedPoints = const [],
  }) {
    return _postForRoute(
      path: '/api/route/return',
      isReturnRoute: true,
      payload: {
        'start_lat': startPoint.latitude,
        'start_lon': startPoint.longitude,
        'current_lat': currentPosition.latitude,
        'current_lon': currentPosition.longitude,
        'profile': _mapProfile(profile),
        'driven_points': drivenPoints
            .map((p) => {'lat': p.latitude, 'lon': p.longitude})
            .toList(),
        'avoided_points': _serializeAvoidedPoints(avoidedPoints),
      },
    );
  }

  String _mapProfile(BikeProfile profile) =>
      profile == BikeProfile.city ? 'city' : 'mountain';

  List _serializeAvoidedPoints(
    List<AvoidedPoint> avoidedPoints,
  ) {
    return avoidedPoints
        .map(
          (p) => {
            'lat': p.point.latitude,
            'lon': p.point.longitude,
            'radius_m': p.radiusMeters,
          },
        )
        .toList();
  }

  Future<GeneratedRoute> _postForRoute({
    required String path,
    required Map<String, dynamic> payload,
    bool isReturnRoute = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final body = jsonEncode(payload);

    try {
      final response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(timeout);

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw RouteGenerationError.network();
      }

      if (response.statusCode == 200) {
        return _parseRoute(decoded);
      }

      throw _parseApiError(decoded, isReturnRoute: isReturnRoute);
    } on RouteGenerationError {
      rethrow;
    } on TimeoutException {
      throw const RouteGenerationError(
        type: RouteErrorType.isolatedStartPoint,
        title: 'Przekroczono czas oczekiwania',
        message: 'Serwer zbyt długo wyznaczał trasę lub pobierał dane mapy.',
        tip: 'Spróbuj mniejszego dystansu albo ponów próbę za chwilę.',
      );
    } on http.ClientException {
      throw RouteGenerationError.network();
    } on FormatException {
      throw RouteGenerationError.network();
    }
  }

  GeneratedRoute _parseRoute(Map<String, dynamic> json) {
    final rawSegments = json['segments'] as List<dynamic>? ?? const [];
    final segments = <RouteSegment>[];

    for (final rawSeg in rawSegments) {
      if (rawSeg is! Map<String, dynamic>) continue;
      final rawPoints = rawSeg['points'] as List<dynamic>? ?? const [];
      final points = rawPoints
          .whereType()
          .map(
            (p) => LatLng(
              (p['lat'] as num).toDouble(),
              (p['lon'] as num).toDouble(),
            ),
          )
          .toList();

      if (points.length < 2) continue;

      segments.add(
        RouteSegment(
          points: points,
          surfaceType: _parseSurfaceType(rawSeg['surface_type'] as String?),
        ),
      );
    }

    final rawElevation = json['elevation_profile'] as List<dynamic>? ?? const [];
    final elevationProfile =
        rawElevation.map((e) => (e as num).toDouble()).toList();

    return GeneratedRoute(
      name: (json['name'] as String?) ?? 'Wyznaczona pętla',
      bounds: null,
      segments: segments,
      distanceKm: (json['distance_km'] as num? ?? 0).toDouble(),
      estimatedDuration: Duration(
        minutes: (json['estimated_duration_min'] as num? ?? 0).round(),
      ),
      elevationGainM: (json['elevation_gain_m'] as num? ?? 0).round(),
      elevationProfile: elevationProfile,
      bikePathPercent: (json['bike_path_percent'] as num? ?? 0).round(),
      forestGravelPercent: (json['forest_gravel_percent'] as num? ?? 0).round(),
      roadPercent: (json['road_percent'] as num? ?? 0).round(),
    );
  }

  RoadSurfaceType _parseSurfaceType(String? raw) {
    switch (raw) {
      case 'bike_path':
        return RoadSurfaceType.bikePath;
      case 'forest_gravel':
        return RoadSurfaceType.forestGravel;
      default:
        return RoadSurfaceType.generalRoad;
    }
  }

  RouteGenerationError _parseApiError(
    Map<String, dynamic> json, {
    bool isReturnRoute = false,
  }) {
    final code = json['error_code'] as String?;
    final message = (json['message'] as String?) ??
        'Nie udało się wyznaczyć trasy dla podanych parametrów.';

    switch (code) {
      case 'NO_ROAD_NEARBY':
        return RouteGenerationError(
          type: RouteErrorType.isolatedStartPoint,
          title: 'Brak drogi w pobliżu',
          message: message,
          tip: isReturnRoute
              ? 'Upewnij się, że bieżąca pozycja i start znajdują się blisko drogi.'
              : 'Przesuń punkt startu bliżej ulicy lub ścieżki rowerowej.',
        );
      case 'AVOID_BLOCKS_START':
        return RouteGenerationError(
          type: RouteErrorType.isolatedStartPoint,
          title: 'Wykluczenie blokuje start',
          message: message,
          tip: 'Usuń lub zmniejsz strefę wykluczenia obok punktu startowego.',
        );
      case 'CANNOT_CLOSE_LOOP':
        return RouteGenerationError(
          type: RouteErrorType.isolatedStartPoint,
          title: isReturnRoute
              ? 'Nie udało się wyznaczyć powrotu'
              : 'Nie udało się zamknąć pętli',
          message: message,
          tip: isReturnRoute
              ? 'Zmień profil roweru albo usuń część wykluczeń na trasie powrotnej.'
              : 'Zmniejsz dystans, zmień profil roweru albo usuń część wykluczeń.',
        );
      case 'MAP_DATA_UNAVAILABLE':
        return RouteGenerationError(
          type: RouteErrorType.isolatedStartPoint,
          title: 'Brak danych mapy',
          message: message,
          tip: 'Spróbuj ponownie za chwilę lub sprawdź połączenie serwera z internetem.',
        );
      default:
        return RouteGenerationError(
          type: RouteErrorType.isolatedStartPoint,
          title: 'Błąd generowania trasy',
          message: message,
          tip: 'Sprawdź, czy serwer API działa i spróbuj ponownie.',
        );
    }
  }

  void dispose() {
    _client.close();
  }
}