import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

enum RoadSurfaceType{
  bikePath,
  forestGravel,
  generalRoad,
}

class RouteSegment{
  final List<LatLng> points;
  final RoadSurfaceType surfaceType;
  const RouteSegment({
    required this.points,
    required this.surfaceType,
  });
}

class GeneratedRoute{
  final String name;
  final List<RouteSegment> segments;
  final LatLngBounds? bounds;
  final double distanceKm;
  final Duration estimatedDuration;
  final int elevationGainM;
  final List<double> elevationProfile;
  final int bikePathPercent;
  final int forestGravelPercent;
  final int roadPercent;

  const GeneratedRoute({
    required this.name,
    required this.segments,
    required this.bounds,
    required this.distanceKm,
    required this.estimatedDuration,
    required this.elevationGainM,
    required this.elevationProfile,
    required this.bikePathPercent,
    required this.forestGravelPercent,
    required this.roadPercent,
  });
  List<LatLng> get allPoints => segments.expand((segment) => segment.points).toList();

  LatLngBounds? get effectiveBounds{
    if(bounds!=null) return bounds;
    final pts = allPoints;
    if(pts.isEmpty) return null;
    return LatLngBounds.fromPoints(pts);
  }

  String get formattedDuration{
    final hours = estimatedDuration.inHours;
    final minutes = estimatedDuration.inMinutes.remainder(60);
    if (hours == 0) return '$minutes min';
    return '${hours}h ${minutes.toString().padLeft(2,'0')} min';
  }

  static RoadSurfaceType _parseSurface(String? raw){
    switch(raw){
      case 'bike_path':
      case 'cycleway':
      return RoadSurfaceType.bikePath;
      case 'forest':
      case 'gravel':
      case 'track':
      case 'path':
      return RoadSurfaceType.forestGravel;
      default:
      return RoadSurfaceType.generalRoad;
    }
  }

  factory GeneratedRoute.fromJson(Map<String, dynamic> json){
    final rawPoints = (json['points'] as List? ?? []);
    final elevations = <double>[];

    LatLng parseLatLng(Map<String, dynamic> p){
      if(p['elevation'] != null){
        elevations.add((p['elevation'] as num).toDouble());
      }
      return LatLng(
        (p['lat'] as num).toDouble(),
        (p['lon'] as num).toDouble()
      );
    }

    final parsedSegments = <RouteSegment>[];

    if(json['segments'] is List && (json['segments'] as List).isNotEmpty){
      for(final seg in (json['segments'] as List)){
        final segMap = seg as Map<String,dynamic>;
        final segPoints = (segMap['points'] as List? ?? []).map((p)=>parseLatLng(p as Map<String,dynamic>)).toList();
        if (segPoints.length >= 2){
          parsedSegments.add(
            RouteSegment(
              points: segPoints,
              surfaceType: _parseSurface(segMap['surface'] as String?),
            ),
          );
        }
      }
    } else if (rawPoints.isNotEmpty){
      final pts = rawPoints.map((p)=>parseLatLng(p as Map<String,dynamic>)).toList();
      parsedSegments.add(RouteSegment(points: pts, surfaceType: RoadSurfaceType.bikePath));
    }

    LatLngBounds? parsedBounds;
    if (json['bounds'] is Map <String,dynamic>){
      final b = json['bounds'] as Map<String, dynamic>;
        parsedBounds = LatLngBounds(
          LatLng((b['minLat'] as num).toDouble(), (b['minLon'] as num).toDouble()),
          LatLng((b['maxLat'] as num).toDouble(), (b['maxLon'] as num).toDouble()),
        );
    }

    final stats = (json['stats'] as Map<String, dynamic>?) ?? {};
    final distanceKm = (stats['distanceKm'] as num?)?.toDouble() ?? 0.0;
    final durationMin = (stats['durationMinutes'] as num?)?.toInt() ?? ((distanceKm / 17.0) * 60).round();

    return GeneratedRoute(
      name: (json['name'] as String?) ?? 'Wyznaczona pętla',
      segments: parsedSegments,
      bounds: parsedBounds,
      distanceKm: distanceKm,
      estimatedDuration: Duration(minutes: durationMin),
      elevationGainM: (stats['elevationGainM'] as num?)?.toInt() ?? 0,
      elevationProfile: elevations,
      bikePathPercent: (stats['bikePathPercent'] as num?)?.toInt() ?? 60,
      forestGravelPercent: (stats['forestGravelPercent'] as num?)?.toInt() ?? 20,
      roadPercent: (stats['roadPercent'] as num?)?.toInt() ?? 20,
    );
  }
}