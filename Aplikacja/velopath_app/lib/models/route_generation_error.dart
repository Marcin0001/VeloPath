import 'package:flutter/material.dart';

enum RouteErrorType{
  isolatedStartPoint,
  cannotCloseLoop,
  noAlternativePath,
  connectionError,
}

class RouteGenerationError {
  final RouteErrorType type;
  final String title;
  final String message;
  final String tip;
  final double? suggestedDistanceKm;
  final bool suggestChangingProfile;

  const RouteGenerationError({
    required this.type,
    required this.title,
    required this.message,
    required this.tip,
    this.suggestedDistanceKm,
    this.suggestChangingProfile = false,
  });

  factory RouteGenerationError.isolatedStart(){
    return const RouteGenerationError(
      type: RouteErrorType.isolatedStartPoint,
      title: 'Odcięty punkt startowy',
      message: 'W pobliżu zaznaczonego miejsca nie ma żadnych przejezdnych dróg ani ścieżek rowerowych.',
      tip: 'Stuknij w mapę w bliżej widocznej drogi lub użyj wyszukiwarki adresu.'
    );
  }

  factory RouteGenerationError.cannotCloseLoop(double currentDistanceKm){
    final shorter = (currentDistanceKm * 0.6).clamp(5.0,50.0).roundToDouble();
    final showShorterAction = shorter < currentDistanceKm - 2.0;

   return RouteGenerationError(
      type: RouteErrorType.cannotCloseLoop,
      title: 'Nie można zmaknąć pętli',
      message: 'Układ dróg w tej okolicy uniemożliwia powrót inną trasą o długości ${currentDistanceKm.toStringAsFixed(0)} km.',
      tip: 'Przesuń punkt startu bliżej gęstszej sieci dróg lub zmień dystans pętli.',
      suggestedDistanceKm: showShorterAction ? shorter : null,
      suggestChangingProfile: true,
    );
  }
  factory RouteGenerationError.noAlternativeForProfile(){
   return const RouteGenerationError(
      type: RouteErrorType.noAlternativePath,
      title: 'Brak alternatywnych dróg dla profilu',
      message: 'W tej okolicy brakuje wystarczającej liczby odseparowanych dróg rowerowych, aby utworzyć pełną pętlę.',
      tip: 'Zmień profil trasy, aby dopuścić drogi lokalne lub leśne.',
      suggestChangingProfile: true,
    );
  }

  factory RouteGenerationError.network() {
    return const RouteGenerationError(
      type: RouteErrorType.connectionError,
      title: 'Błąd połączenia z serwerem',
      message: 'Nie udało się połączyć z silnikiem wyznaczania tras. Sprawdź dostęp do internetu i spróbuj ponownie.',
      tip: 'Upewnij się, że masz zasięg sieci komórkowej lub Wi-Fi.',
    );
  }
  factory RouteGenerationError.fromBackendCode(
    String? errorCode, {
    required double currentDistanceKm,
  }) {
    switch (errorCode) {
      case 'NO_ROAD_NEARBY':
      case 'START_NODE_ISOLATED':
        return RouteGenerationError.isolatedStart();
      case 'NO_ALTERNATIVE_ROUTE':
        return RouteGenerationError.noAlternativeForProfile();
      case 'LOOP_NOT_FOUND':
      case 'CANNOT_CLOSE_LOOP':
      default:
        return RouteGenerationError.cannotCloseLoop(currentDistanceKm);
    }
  }
}