import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DistanceSlider extends StatelessWidget{
  final double distanceKm;
  final ValueChanged<double> onChanged;
  final double minKm;
  final double maxKm;

  const DistanceSlider({
    super.key,
    required this.distanceKm,
    required this.onChanged,
    this.minKm = 0.0,
    this.maxKm = 100.0,
  });

  @override
  Widget build(BuildContext context){
    final activeColor = AppTheme.skyBlue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children:[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children:[
            const Text(
              'Docelowa długość pętli',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.deepNavy,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal:10,vertical:4),
              decoration: BoxDecoration(
                color: activeColor.withValues(alpha:0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${distanceKm.round()} km',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: activeColor,
                ),
              )
            )
          ],
        ),
        const SizedBox(height:4),

        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: activeColor,
            inactiveTrackColor: const Color(0xFFE2E8F0),
            thumbColor: activeColor,
            overlayColor: activeColor.withValues(alpha:0.16),
            trackHeight: 5,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
          ),
          child: Slider(
            value: distanceKm,
            min: minKm,
            max: maxKm,
            divisions: (maxKm - minKm).round(),
            onChanged: onChanged,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${minKm.round()} km',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
              Text(
                '${maxKm.round()} km',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}