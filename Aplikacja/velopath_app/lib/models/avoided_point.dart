import 'dart:ffi';

import 'package:latlong2/latlong.dart';

enum AvoidReason{
  avoid,
  roadblock,
  noBike,
  warning,
}
extension AvoidReasonX on AvoidReason{
  String get label{
    switch (this){
      case AvoidReason.avoid:
      return 'Wyklucz';
      case AvoidReason.roadblock:
      return 'Blokada';
      case AvoidReason.noBike:
      return 'Zakaz roweru';
      case AvoidReason.warning:
      return 'Niebezpiecznie';
    }
  }

  String get assetPath{
    switch (this){
      case AvoidReason.avoid:
      return 'assets/icons/pin_avoid.png';
      case AvoidReason.roadblock:
      return 'assets/icons/pin_roadblock.png';
      case AvoidReason.noBike:
      return 'assets/icons/pin_no_bike.png';
      case AvoidReason.warning:
      return 'assets/icons/pin_warning.png';
    }
  }
  String get backendCode{
    switch (this){
      case AvoidReason.avoid:
      return 'avoid';
      case AvoidReason.roadblock:
      return 'roadblock';
      case AvoidReason.noBike:
      return 'no_bike';
      case AvoidReason.warning:
      return 'warning';
    }
  }
}
class AvoidedPoint{
  final String id;
  final LatLng point;
  final double radiusMeters;
  const AvoidedPoint({
    required this.id,
    required this.point,
    this.radiusMeters = 45.0,
  });
  static const String assetPath = 'assets/icons/pin_avoid.png';
  Map<String,dynamic> toJson(){
    return{
      'lat': point.latitude,
      'lon' : point.longitude,
      'radius_m' : radiusMeters,
    };
  }
}