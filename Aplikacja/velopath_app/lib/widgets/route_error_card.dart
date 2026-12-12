import 'package:flutter/material.dart';
import '../models/route_generation_error.dart';
import '../theme/app_theme.dart';

class RouteErrorCard extends StatelessWidget{
  final RouteGenerationError error;
  final VoidCallback onDismiss;
  final ValueChanged<double>? onApplySuggestedDistance;
  final VoidCallback? onSwitchProfile;

  const RouteErrorCard({
    super.key,
    required this.error,
    required this.onDismiss,
    this.onApplySuggestedDistance,
    this.onSwitchProfile,
  });

  Color get _accentColor {
    switch (error.type) {
      case RouteErrorType.isolatedStartPoint:
      case RouteErrorType.connectionError:
        return AppTheme.dangerRed; 
      case RouteErrorType.cannotCloseLoop:
      case RouteErrorType.noAlternativePath:
        return AppTheme.basicRoad; 
    }
  }

  Color get _softBgColor {
    switch (error.type) {
      case RouteErrorType.isolatedStartPoint:
      case RouteErrorType.connectionError:
      case RouteErrorType.cannotCloseLoop:
      case RouteErrorType.noAlternativePath:
        return AppTheme.surfaceLight;
    }
  }

  IconData get _icon {
    switch (error.type) {
      case RouteErrorType.isolatedStartPoint:
        return Icons.wrong_location_rounded;
      case RouteErrorType.cannotCloseLoop:
        return Icons.alt_route_rounded;
      case RouteErrorType.noAlternativePath:
        return Icons.directions_bike_rounded;
      case RouteErrorType.connectionError:
        return Icons.wifi_off_rounded;
    }
  }

  @override
  Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _accentColor.withValues(alpha: 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha:0.14),
            blurRadius: 16,
            offset: const Offset(0,4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children:[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _softBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon, color: _accentColor, size: 22),
              ),
              const SizedBox(width:10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children:[
                    Text(
                      error.title,
                      style: const TextStyle(
                        color:AppTheme.deepNavy,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height:3),
                    Text(
                      error.message,
                      style: const TextStyle(
                        color:AppTheme.textSecondary,
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onDismiss,
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    color: AppTheme.textSecondary,
                    size:18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height:10),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal:10,vertical:8),
            decoration: BoxDecoration(
              color: _softBgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: _accentColor,
                  size:16
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    error.tip,
                    style: TextStyle(
                      color: _accentColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if(error.suggestedDistanceKm != null || error.suggestChangingProfile) ...[
            const SizedBox(height:10),
            Wrap(
              spacing:8,
              runSpacing:6,
              children:[
                if(error.suggestedDistanceKm!=null && onApplySuggestedDistance != null)
                ActionChip(
                  avatar: const Icon(
                    Icons.straighten_rounded,
                    size: 16,
                    color: AppTheme.deepNavy,
                  ),
                  label: Text(
                    'Zmniejsz do ${error.suggestedDistanceKm!.toStringAsFixed(0)} km',
                    style: const TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: const Color(0xFFF1F5F9),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  onPressed: () =>
                    onApplySuggestedDistance!(error.suggestedDistanceKm!),
                ),
                if(error.suggestChangingProfile && onSwitchProfile != null)
                ActionChip(
                  avatar: const Icon(
                    Icons.swap_horiz_rounded,
                    size: 16,
                    color: AppTheme.deepNavy,
                  ),
                  label: const Text(
                    'Zmień profil trasy',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: const Color(0xFFF1F5F9),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  onPressed: onSwitchProfile,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}