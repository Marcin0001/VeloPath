import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ActiveRidePanel extends StatelessWidget{
  final double traveledKm;
  final double remainingKm;
  final Duration elapsed;
  final String gpsStatus;
  final Color gpsStatusColor;
  final bool followUser;
  final VoidCallback onEndRide;
  final VoidCallback? onEmergencyReturn;

  const ActiveRidePanel({
    super.key,
    required this.traveledKm,
    required this.remainingKm,
    required this.elapsed,
    required this.gpsStatus,
    required this.gpsStatusColor,
    required this.followUser,
    required this.onEndRide,
    this.onEmergencyReturn,
  });

  String _formatDistance(double km) {
    if (km < 1.0) {
      return '${(km * 1000).round()} m';
    }
    return '${km.toStringAsFixed(1)} km';
  }
  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }
  @override
  Widget build(BuildContext context){
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha:0.14),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom:12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children:[
                  Container(
                    width:8,
                    height:8,
                    decoration: BoxDecoration(
                      color: gpsStatusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width:6),
                  Expanded(
                    child: Text(
                      gpsStatus,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    followUser
                        ? Icons.gps_fixed_rounded
                        : Icons.gps_not_fixed_rounded,
                    size: 16,
                    color: followUser
                        ? AppTheme.trailEmerald
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    followUser ? 'Śledzenie' : 'Mapa ręczna',
                    style: TextStyle(
                      color: followUser
                          ? AppTheme.trailEmerald
                          : AppTheme.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _RideMetricCard(
                      label: 'Przebyto',
                      value: _formatDistance(traveledKm),
                      valueColor: AppTheme.trailEmerald,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _RideMetricCard(
                      label: 'Pozostało',
                      value: _formatDistance(remainingKm),
                      valueColor: AppTheme.deepNavy,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _RideMetricCard(
                      label: 'Czas',
                      value: _formatDuration(elapsed),
                      valueColor: AppTheme.deepNavy,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (onEmergencyReturn != null) ...[
                    Expanded(
                      flex: 4,
                      child: SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: onEmergencyReturn,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Image.asset(
                                'assets/icons/early_return.png',
                                width: 22,
                                height: 22,
                                color: Colors.white,
                                errorBuilder: (context, error, stackTrace) =>
                                    const Icon(
                                  Icons.u_turn_left_rounded,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Powrót',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 5,
                    child: SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: onEndRide,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.stop_circle_outlined, size: 20),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Zakończ trasę',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RideMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _RideMetricCard({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}