import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import '../models/avoided_point.dart';
import '../theme/app_theme.dart';

class AvoidedMapLayers{
  static CircleLayer buildCircles(List<AvoidedPoint> points){
    return CircleLayer(
      circles: points.map((item){
        return CircleMarker(
          point: item.point,
          radius: item.radiusMeters,
          useRadiusInMeter: true,
          color: const Color(0xFFDC2626).withValues(alpha: 0.16),
          borderColor: const Color(0xFFDC2626).withValues(alpha:0.65),
          borderStrokeWidth: 1.5,
        );
      }).toList(),
    );
  }
  static MarkerLayer buildMarkers(
    List<AvoidedPoint> points,{
      required bool isEditMode,
      required ValueChanged<AvoidedPoint> onRemovePoint,
    }){
      return MarkerLayer(
        markers: points.map((item){
          return Marker(
            point: item.point,
            width:44,
            height:44,
            alignment: Alignment.topCenter,
            child: GestureDetector(
              onTap: (){
                if(isEditMode){
                  onRemovePoint(item);
                }
              },
              child: Image.asset(
                AvoidedPoint.assetPath,
                width: 44,
                height: 44,
                fit: BoxFit.contain,
              ),
            ),
          );
        }).toList(),
      );
    }
}
class AvoidModeToggleButton extends StatelessWidget{
  final bool isEditMode;
  final int excludedCount;
  final VoidCallback onToggle;

  const AvoidModeToggleButton({
    super.key,
    required this.isEditMode,
    required this.excludedCount,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context){
    return Stack(
      clipBehavior: Clip.none,
      children:[
        Material(
          color: isEditMode ? const Color(0xFFDC2626) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha:0.18),
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width:48,
              height: 48,
              child: Icon(
                isEditMode ? Icons.check_rounded : Icons.block_rounded,
                color: isEditMode ? Colors.white : AppTheme.deepNavy,
                size:24,
              ),
            ),
          ),
        ),
        if(excludedCount > 0 && !isEditMode)
          Positioned(
            top: -5,
            right: -5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6,vertical:2),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width:1.5),
              ),
              child: Text(
                '$excludedCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize:10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AvoidEditPanel extends StatelessWidget{
  final int excludedCount;
  final bool hasActiveRoute;
  final double selectedDiameterMeters;
  final ValueChanged<double> onDiameterChanged;
  final VoidCallback onClearAll;
  final VoidCallback onDone;
  final VoidCallback? onRecalculateRoute;

  const AvoidEditPanel({
    super.key,
    required this.excludedCount,
    required this.hasActiveRoute,
    required this.selectedDiameterMeters,
    required this.onDiameterChanged,
    required this.onClearAll,
    required this.onDone,
    this.onRecalculateRoute,
  });
  
  @override
  Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFDC2626).withValues(alpha: 0.45),
          width: 1.5,
        ),
        boxShadow:[
          BoxShadow(
            color: Colors.black.withValues(alpha:0.14),
            blurRadius: 16,
            offset: const Offset(0,4),
          ),
        ],
      ),
      child:Column(
        mainAxisSize:MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.edit_location_alt_rounded,
                  color: Color(0xFFDC2626),
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Wykluczanie stref na mapie',
                      style: TextStyle(
                        color: AppTheme.deepNavy,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Stuknij drogę, aby wykluczyć, stuknij pinezkę, aby ją usunąć',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if(excludedCount>0)
                TextButton(
                  onPressed: onClearAll,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    padding: const EdgeInsets.symmetric(horizontal:8),
                    minimumSize: const Size(0,32),
                  ),
                  child: const Text(
                    'Wyczyść',
                    style: TextStyle(
                      fontSize:12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height:10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children:[
              const Text(
                'Średnica nowej strefy',
                style: TextStyle(
                  color:AppTheme.deepNavy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8,vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${selectedDiameterMeters.round()} m',
                  style: const TextStyle(
                    color: Color(0xFFDC2626),
                    fontSize:12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              activeTrackColor: const Color(0xFFDC2626),
              inactiveTrackColor: const Color(0xFFFEE2E2),
              thumbColor: const Color(0xFFDC2626),
            ),
            child: Slider(
              value: selectedDiameterMeters,
              min:100.0,
              max: 1000.0,
              divisions: 18,
              onChanged: onDiameterChanged,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onDone,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.deepNavy,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: Text(
                    'Gotowe ($excludedCount)',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if(hasActiveRoute && onRecalculateRoute != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: onRecalculateRoute,
                    icon: const Icon(Icons.refresh_rounded, size:17),
                    label: const Text(
                      'Przelicz z ominięciem',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.trailEmerald,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical:10),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}