import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class LocationPermissionCard extends StatelessWidget {
  final bool isPermanentlyDenied;
  final VoidCallback onRequestPermission;
  final VoidCallback onOpenSettings;

  const LocationPermissionCard({
    super.key,
    required this.isPermanentlyDenied,
    required this.onRequestPermission,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.deepNavy.withValues(alpha: 0.55),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppTheme.skyBlue.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_on_rounded,
                color: AppTheme.skyBlue,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Dostęp do lokalizacji GPS',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.deepNavy,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'VeloPath potrzebuje dostępu do Twojej lokalizacji, aby wyświetlić aktualną pozycję na mapie oraz wyznaczać pętle rowerowe.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.trailEmerald.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.trailEmerald.withValues(alpha: 0.35),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: AppTheme.trailEmerald,
                    size: 22,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Dane GPS są przetwarzane wyłącznie lokalnie na Twoim urządzeniu i nigdy nie są wysyłane na zewnętrzne serwery.',
                      style: TextStyle(
                        color: AppTheme.deepNavy,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: isPermanentlyDenied ? onOpenSettings : onRequestPermission,
              child: Text(
                isPermanentlyDenied ? 'Otwórz ustawienia aplikacji' : 'Zezwól na lokalizację',
              ),
            ),
          ],
        ),
      ),
    );
  }
}