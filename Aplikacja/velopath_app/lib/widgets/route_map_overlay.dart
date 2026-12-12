import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/generated_route.dart';
import '../theme/app_theme.dart';

class RouteMapLayers{
  static Color colorForSurface(RoadSurfaceType type){
    switch(type){
      case RoadSurfaceType.bikePath:
      return AppTheme.trailEmerald;
      case RoadSurfaceType.forestGravel:
      return AppTheme.forestRoad;
      case RoadSurfaceType.generalRoad:
      return AppTheme.basicRoad;
    }
  }

  static PolylineLayer buildPolyLines(GeneratedRoute route){
    return PolylineLayer(
      polylines: route.segments.map((segment){
        return Polyline(
          points: segment.points,
          strokeWidth: 6.0,
          color: colorForSurface(segment.surfaceType),
          borderStrokeWidth: 2.0,
          borderColor: Colors.white,
        );
      }).toList(),
    );
  }

  static MarkerLayer buildMarkers(GeneratedRoute route){
    final points = route.allPoints;
    if(points.length<2){
      return const MarkerLayer(markers: []);
    }

    const distanceCalc = Distance();
    final markers = <Marker>[];

    const arrowCount = 8;
    final step = math.max(1,(points.length/arrowCount).floor());

    for(int i = step; i < points.length -1 ; i+=step){
      final p1 = points[i];
      final p2 = points[i+1];
      if(p1==p2) continue;

      final bearingDeg = distanceCalc.bearing(p1, p2);
      final angleRad = bearingDeg * (math.pi / 180.0);
      markers.add(
        Marker(
          point:p1,
          width:24,
          height:24,
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.skyBlue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 4,
                ),
              ],
            ),
            child: Transform.rotate(
              angle : angleRad,
              child: const Icon(
              Icons.navigation_rounded,
              color: Colors.white,
              size:13,
            ),
            ),
          ),
        ),
      );
    }


    final startPoint = points.first;
    final endPoint = points.last;
    final isClosedLoop = distanceCalc.as(LengthUnit.Meter, startPoint, endPoint) < 20.0;

    if(isClosedLoop){
      markers.add(
        Marker(
          point:startPoint,
          width: 48,
          height: 48,
          alignment: Alignment.topCenter,
          child:  Image.asset(
            'assets/icons/pin_loop.png',
            width:48,
            height:48,
            fit: BoxFit.contain,
          )
        ),
      );
    } else {
        markers.add(
          Marker(
            point:startPoint,
            width: 48,
            height: 48,
            alignment: Alignment.topCenter,
            child:  Image.asset(
              'assets/icons/pin_start.png',
              width:48,
              height:48,
              fit: BoxFit.contain,
            )
          ),
        );
        markers.add(
          Marker(
            point:endPoint,
            width: 48,
            height: 48,
            alignment: Alignment.topCenter,
            child:  Image.asset(
              'assets/icons/pin_meta.png',
              width:48,
              height:48,
              fit: BoxFit.contain,
            )
          ),
        );
    }
    return MarkerLayer(markers: markers);
  }

  static Marker _buildEndpointBadge({
    required LatLng point,
    required String label,
    required IconData icon,
    required Color accentColor,
  }){
    return Marker(
      point:point,
      width: 118,
      height: 44,
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children:[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8,vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.deepNavy,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha:0.25),
                  blurRadius: 6,
                  offset: const Offset(0,2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: accentColor, size:14),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width:3,
            height:8,
            color:AppTheme.deepNavy,
          ),
        ],
      ),
    );
  }
}

class RouteMapLegend extends StatelessWidget{
  const RouteMapLegend({super.key});

  @override
  Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12,vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha:0.96),
        borderRadius:BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha:0.1),
            blurRadius:8,
            offset: const Offset(0,2),
          ),
        ],
      ),
      child: const Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _LegendItem(
            color: AppTheme.trailEmerald,
            label: 'Droga rowerowa',
          ),
          _LegendItem(
            color: AppTheme.forestRoad,
            label: 'Leśna / szuter',
          ),
          _LegendItem(
            color: AppTheme.basicRoad,
            label: 'Ruch ogólny',
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget{
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context){
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 5,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.deepNavy,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}