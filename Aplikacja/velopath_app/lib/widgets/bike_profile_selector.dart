import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum BikeProfile { city,mountain}

class BikeProfileSelector extends StatelessWidget{
  final BikeProfile selectedProfile;
  final ValueChanged<BikeProfile> onChanged;

  const BikeProfileSelector({
    super.key,
    required this.selectedProfile,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isCity = selectedProfile == BikeProfile.city;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Profil roweru',
          style: TextStyle(
            color: AppTheme.deepNavy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppTheme.deepNavy.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children:[
              Expanded(
                child: _SegmentOption(
                  label: 'Miejski',
                  isSelected: isCity,
                  onTap: () => onChanged(BikeProfile.city),
                  activeAccent: AppTheme.skyBlue,
                  assetPath: 'assets/icons/icon_city.png',
                ),
              ),
              SizedBox(width: 4),
              Expanded(
                child: _SegmentOption(
                  label: 'Górski',
                  isSelected: !isCity,
                  onTap: () => onChanged(BikeProfile.mountain),
                  activeAccent: AppTheme.trailEmerald,
                  assetPath: 'assets/icons/icon_mountain.png',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isCity
                ? AppTheme.skyBlue.withValues(alpha: 0.08)
                : AppTheme.trailEmerald.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isCity
                  ? AppTheme.skyBlue.withValues(alpha: 0.28)
                  : AppTheme.trailEmerald.withValues(alpha: 0.28),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isCity ? Icons.alt_route_rounded : Icons.terrain_rounded,
                size:20,
                color: isCity ? AppTheme.skyBlue : AppTheme.trailEmerald,
              ),
              const SizedBox(width: 10),
              Expanded(
                child:Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children:[
                    Text(
                      isCity ? 'Nawierzchnia: asfalt i drogi rowerowe' : 'Nawierzchnia: szutry, ścieżki leśne i teren',
                      style: const TextStyle(
                        color: AppTheme.deepNavy,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height:2),
                    Text(
                      isCity
                          ? 'Przewyższenia: minimalne, trasa omija strome podjazdy.'
                          : 'Przewyższenia: podwyższona tolerancja na podjazdy i zjazdy.',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SegmentOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color activeAccent;
  final String assetPath;

  const _SegmentOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.activeAccent,
    required this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      elevation: isSelected ? 1.5 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      child: InkWell(
        onTap:onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal:12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children:[
              Image.asset(
                assetPath,
                width: 28,
                height: 28,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? AppTheme.deepNavy : AppTheme.textSecondary,
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}