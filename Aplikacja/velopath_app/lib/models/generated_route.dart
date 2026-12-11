import 'package:latlong2/latlong.dart';

class GeneratedRoute{
  final List<LatLng> points;
  final double distanceKm;
  final Duration estimatedDuration;
  final int elevationGainM;
  final List<double> elevationProfile;
  final int bikePathPercent;
  final int forestGravelPercent;
  final int roadPercent;

  const GeneratedRoute({
    required this.points,
    required this.distanceKm,
    required this.estimatedDuration,
    required this.elevationGainM,
    required this.elevationProfile,
    required this.bikePathPercent,
    required this.forestGravelPercent,
    required this.roadPercent,
  });

  String get formattedDuration{
    final hours = estimatedDuration.inHours;
    final minutes = estimatedDuration.inMinutes.remainder(60);
    if (hours == 0) return '$minutes min';
    return '${hours}h ${minutes.toString().padLeft(2,'0')} min';
  }
}