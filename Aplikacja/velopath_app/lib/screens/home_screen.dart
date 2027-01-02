import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../widgets/location_permission_card.dart';
import '../theme/app_theme.dart';
import 'dart:async';
import '../widgets/user_location_marker.dart';
import '../widgets/bike_profile_selector.dart';
import '../widgets/distance_slider.dart';
import '../widgets/route_action_section.dart';
import '../widgets/start_point_selector.dart';
import '../models/generated_route.dart';
import '../widgets/route_summary_sheet.dart';
import '../widgets/route_map_overlay.dart';
import 'dart:math' as math;
import '../models/route_generation_error.dart';
import '../widgets/route_error_card.dart';
import '../models/avoided_point.dart';
import '../widgets/avoided_map_overlay.dart';
import '../services/routing_api_service.dart';
import '../widgets/active_ride_panel.dart';
import '../services/gpx_export_service.dart';
import 'about_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/welcome_legal_overlay.dart';

class HomeScreen extends StatefulWidget{
    const HomeScreen({super.key});

    @override
    State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MapController _mapController = MapController();
  BikeProfile _selectedProfile = BikeProfile.city;
  static const LatLng _initialCenter = LatLng(50.3497, 18.2261);
  static const String _mapTilerApiKey = String.fromEnvironment('MAPTILER_API_KEY');
  LatLng? _currentPosition;
  double _currentHeading = 0.0;
  bool _hasLocationPermission = false;
  bool _isPermanentlyDenied = false;
  StreamSubscription<Position>? _positionStream;
  double _targetDistanceKm = 15.0;
  bool _isGeneratingRoute = false;
  RouteGenerationError? _routeError;
  bool _useGpsAsStart = true;
  LatLng? _customStartPoint;
  String _startPointLabel = 'Bieżąca lokalizacja GPS';
  GeneratedRoute? _activeRoute;
  bool _isAvoidEditMode = false;
  final List<AvoidedPoint> _avoidedPoints = [];
  double _selectedAvoidDiameterMeters = 100.0;
  final RoutingApiService _routingApi = RoutingApiService();
  bool _isRiding = false;
  bool _followUser = true;
  bool _gpsStreamError = false;
  LatLng? _rideStartPoint; 
  final Distance _distanceCalc = const Distance();
  LatLng? _lastAcceptedRidePos;
  double _traveledKm = 0.0;
  double _remainingKm = 0.0;
  List<LatLng> _rideRoutePoints = const [];
  List<double> _rideCumDistM = const [];
  int _rideProgressIdx = 0;
  Timer? _rideTimer;
  DateTime? _rideStartedAt;
  Duration _elapsedRideTime = Duration.zero;
  bool _isReturnRoute = false;
  LatLng? _returnStartPoint;
  static const String _legalAcceptedKey = 'legal_disclaimer_accepted_v1';
  bool _legalLoaded = false;
  bool _hasAcceptedLegal = false;
  final List<LatLng> _drivenPoints = [];
  final GpxExportService _gpxExportService = GpxExportService();
  bool _isExportingGpx = false;
  String get _rideGpsStatusText {
    if (!_hasLocationPermission) return 'Brak uprawnień do GPS';
    if (_gpsStreamError) return 'Problem z odczytem GPS';
    if (_currentPosition != null) return 'Śledzenie GPS aktywne';
    return 'Szukanie sygnału GPS...';
  }

  Color get _rideGpsStatusColor {
    if (!_hasLocationPermission || _gpsStreamError) {
      return AppTheme.dangerRed;
    }
    if (_currentPosition != null) return AppTheme.trailEmerald;
    return AppTheme.basicRoad;
  }

  LatLng? get _effectiveStartPoint => _useGpsAsStart ? _currentPosition : _customStartPoint;

  (List<LatLng>, List<double>) _extractRouteProgress(GeneratedRoute route){
    final pts = <LatLng>[];
    for(final seg in route.segments){
      if(seg.points.isEmpty) continue;
      if(pts.isEmpty){
        pts.addAll(seg.points);
      } else{
        pts.addAll(seg.points.skip(1));
      }
    }
    final distancesFromStartM = pts.length >= 2 ? List<double>.filled(pts.length, 0.0) : const<double>[];
    for(int i = 1; i<pts.length; i++){
      distancesFromStartM[i] = distancesFromStartM[i-1] + _distanceCalc.as(LengthUnit.Meter, pts[i-1], pts[i]);
    }
    return (pts, distancesFromStartM);
  }
  @override
  void initState() {
    super.initState();
    _loadLegalAcceptance();
  }

  Future<void> _loadLegalAcceptance() async {
    bool accepted = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      accepted = prefs.getBool(_legalAcceptedKey) ?? false;
    } catch (_) {
      accepted = false;
    }
    if (!mounted) return;
    setState(() {
      _hasAcceptedLegal = accepted;
      _legalLoaded = true;
    });
    if (accepted) {
      await _checkInitialPermission();
    }
  }

Future<void> _acceptLegalNotice() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_legalAcceptedKey, true);
  } catch (_) {
    // Pozwól przejść dalej w bieżącej sesji, nawet jeśli zapis zawiedzie
  }
  if (!mounted) return;
  setState(() => _hasAcceptedLegal = true);
  await _checkInitialPermission();
}
  @override
  void dispose() {
    _positionStream?.cancel();
    _routingApi.dispose();
    _rideTimer?.cancel();
    super.dispose();
  }
  Future<void> _checkInitialPermission() async {
    final permission = await Geolocator.checkPermission();
    if(!mounted) return;
    if(permission == LocationPermission.always || permission == LocationPermission.whileInUse){
      setState(() {
        _hasLocationPermission = true;
        _isPermanentlyDenied = false;
      });
      _startTrackingPosition();
    } else{
      setState(() {
        _hasLocationPermission = false;
        _isPermanentlyDenied = permission == LocationPermission.deniedForever;
      });
    }
    
  }
  Future<void> _requestLocationPermission() async{
    final permission = await Geolocator.requestPermission();
    if(!mounted) return;
    if(permission == LocationPermission.always || permission == LocationPermission.whileInUse){
      setState(() {
        _hasLocationPermission = true;
        _isPermanentlyDenied = false;
      });
      _startTrackingPosition();
    } else if (permission == LocationPermission.deniedForever){
      setState(() {
        _hasLocationPermission = false;
        _isPermanentlyDenied = true;
      });
    }
  }

  Future<void> _startTrackingPosition() async {
    try {
      final initialPos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final latLng = LatLng(initialPos.latitude, initialPos.longitude);
      setState(() {
        _currentPosition = latLng;
        _currentHeading = initialPos.heading;
      });
      _mapController.move(latLng, 15.0);
    } catch (_) {
      // Ignoruj jeśli brak pierwszego fixa GPS
    }

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 3,
    );

    _positionStream =
        Geolocator.getPositionStream(locationSettings: settings).listen(
      (Position pos) {
        if (!mounted) return;
        final newPos = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _currentPosition = newPos;
          _gpsStreamError = false;
          if (pos.heading >= 0) {
            _currentHeading = pos.heading;
          }
          if (_isRiding) {
            _updateRideProgress(pos, newPos);
          }
        });
        if (_isRiding && _followUser) {
          _mapController.move(newPos, _mapController.camera.zoom);
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _gpsStreamError = true);
      },
    );
  }
    
  void _recenterOnUser() {
    if (_isRiding) {
      final target = _currentPosition ?? _rideStartPoint;
      if (target != null) {
        setState(() => _followUser = true);
        _mapController.move(target, math.max(_mapController.camera.zoom, 16.0));
        return;
      }
    }
    if (_currentPosition != null) {
      _mapController.move(_currentPosition!, 15.0, offset: const Offset(0, -130));
    } else {
      _requestLocationPermission();
    }
  }
  
  Future<void> _generateRoute() async {
    final startPoint = _effectiveStartPoint;
    if (startPoint == null) {
      setState(() {
        _routeError = const RouteGenerationError(
          type: RouteErrorType.isolatedStartPoint,
          title: 'Brak punktu startowego',
          message:
              'Wybierz punkt startu na mapie, wpisz adres lub poczekaj na sygnał GPS.',
          tip: 'Stuknij w mapę przy drodze lub użyj wyszukiwarki u góry ekranu.',
        );
      });
      return;
    }

    setState(() {
      _isGeneratingRoute = true;
      _routeError = null;
    });

    try {
      

      final route = await _routingApi.generateLoop(
        startPoint: startPoint,
        distanceKm: _targetDistanceKm,
        profile: _selectedProfile,
        avoidedPoints: _avoidedPoints
      );
      if(!mounted) return;

     setState(() {
        _activeRoute = route;
      });

      
      final bounds = route.effectiveBounds;
      if (bounds != null) {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(36, 175, 36, 310),
          ),
        );
      }
    } on RouteGenerationError catch (e) {
      if (!mounted) return;
      setState(() {
        _routeError = e;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _routeError = RouteGenerationError.network();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGeneratingRoute = false;
        });
      }
    }
  }
  

  void _setCustomStartPoint(LatLng point, {String? label, bool moveCamera = false}){
    setState(() {
      _useGpsAsStart = false;
      _customStartPoint = point;
      _startPointLabel = label ?? 'Wybrany punkt (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})';
      _routeError = null;
    });
    if(moveCamera){
      _mapController.move(point, 15.0, offset: const Offset(0, -130));
    }
  }

  void _resetStartToGps(){
    setState(() {
      _useGpsAsStart = true;
      _customStartPoint = null;
      _startPointLabel = 'Bieżąca lokalizacja GPS';
      _routeError = null;
    });
    if(_currentPosition != null){
      _mapController.move(_currentPosition!,15.0, offset: const Offset (0, -130));
    } else {
      _requestLocationPermission();
    }
  }
  void _startRide() {
    final route = _activeRoute;
    final start = _effectiveStartPoint ?? _currentPosition;
    
    if (route == null || start == null) return;

    final (pts, distancesFromStartM) = _extractRouteProgress(route);

    setState(() {
    _isRiding = true;
    _isAvoidEditMode = false;
    _followUser = true;
    _rideStartPoint = start;
    _isReturnRoute = false;
    _returnStartPoint = null;
    _drivenPoints
      ..clear()
      ..add(_currentPosition ?? start);
    _rideRoutePoints = pts;
    _rideCumDistM = distancesFromStartM;
    _rideProgressIdx = 0;
    _traveledKm = 0.0;
    _rideStartedAt = DateTime.now();
    _elapsedRideTime = Duration.zero;
    _remainingKm = distancesFromStartM.isNotEmpty && distancesFromStartM.last > 0
        ? distancesFromStartM.last / 1000.0
        : route.distanceKm;
    _lastAcceptedRidePos = null;
  });

    _mapController.move(_currentPosition ?? start, 16.0);
    _rideTimer?.cancel();
    _rideTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isRiding || _rideStartedAt == null) return;
      setState(() {
        _elapsedRideTime = DateTime.now().difference(_rideStartedAt!);
      });
    });
  }
  

  void _updateRideProgress(Position pos, LatLng newPos) {
    if (_lastAcceptedRidePos == null) {
      if (pos.accuracy <= 35.0) {
        _lastAcceptedRidePos = newPos;
      }
    } else if (pos.accuracy <= 30.0) {
      final stepM = _distanceCalc.as(
        LengthUnit.Meter,
        _lastAcceptedRidePos!,
        newPos,
      );
      if (stepM >= 3.0) {
        _traveledKm += stepM / 1000.0;
        _lastAcceptedRidePos = newPos;
      }
    }

    if (pos.accuracy <= 50.0) {
      _updateRemainingDistance(newPos);
    }

    if(pos.accuracy <= 35.0){
      if(_drivenPoints.isEmpty || _distanceCalc.as(LengthUnit.Meter, _drivenPoints.last,newPos) >= 15.0){
        _drivenPoints.add(newPos);
      }
    }
  }

  void _updateRemainingDistance(LatLng currentPos) {
    if (_rideRoutePoints.length < 2 ||
        _rideCumDistM.isEmpty ||
        _rideCumDistM.last <= 0) {
      final totalKm = _activeRoute?.distanceKm ?? 0.0;
      _remainingKm = (totalKm - _traveledKm).clamp(0.0, totalKm);
      return;
    }

    final totalM = _rideCumDistM.last;
    final maxLookaheadM = math.min(400.0, totalM * 0.25);

    int bestIdx = _rideProgressIdx;
    double bestDistM = _distanceCalc.as(
      LengthUnit.Meter,
      currentPos,
      _rideRoutePoints[_rideProgressIdx],
    );

    for (int i = _rideProgressIdx + 1; i < _rideRoutePoints.length; i++) {
      final aheadM = _rideCumDistM[i] - _rideCumDistM[_rideProgressIdx];
      if (aheadM > maxLookaheadM && i > _rideProgressIdx + 1) break;
      final d = _distanceCalc.as(LengthUnit.Meter, currentPos, _rideRoutePoints[i]);
      if (d < bestDistM) {
        bestDistM = d;
        bestIdx = i;
      }
    }

    if (bestDistM <= 80.0 && bestIdx > _rideProgressIdx) {
      _rideProgressIdx = bestIdx;
    }

    _remainingKm = math.max(0.0, (totalM - _rideCumDistM[_rideProgressIdx]) / 1000.0);
  }

  Future<void> _confirmEndRide() async {
    final distText = _traveledKm < 1.0
        ? '${(_traveledKm * 1000).round()} m'
        : '${_traveledKm.toStringAsFixed(1)} km';

    final shouldEnd = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Zakończyć jazdę?',
          style: TextStyle(
            color: AppTheme.deepNavy,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Przebyto $distText. Wrócisz do podsumowania trasy.',
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerRed,
              foregroundColor: AppTheme.cardLight,
              elevation: 0,
            ),
            child: const Text('Zakończ'),
          ),
        ],
      ),
    );

    if (shouldEnd == true && mounted) {
      _rideTimer?.cancel();
      _rideTimer = null;
      setState(() {
        _isRiding = false;
        _followUser = true;
        _rideStartPoint = null;
        _rideStartedAt = null;
        _elapsedRideTime = Duration.zero;
        _isReturnRoute = false;
        _returnStartPoint = null;
        _drivenPoints.clear();
      });
      final bounds = _activeRoute?.effectiveBounds;
      if (bounds != null) {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(36, 175, 36, 310),
          ),
        );
      }
    }
  }

  Future<void> _confirmEmergencyReturn() async{
    final shouldReturn = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Container(  
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEF3C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.basicRoad,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Powrót do startu?',
                  style: TextStyle(
                    color: AppTheme.deepNavy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        content: const Text(
          'Czy chcesz przerwać obecną pętlę i wyznaczyć drogę powrotną do punktu startu z Twojej bieżącej pozycji?',
          style: TextStyle(
            color: AppTheme.textSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.basicRoad,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Tak, wróć'),
          ),
        ],
      ),
    );

    if(shouldReturn == true && mounted){
      await _executeEmergencyReturn();
    }

  }
  Future<LatLng?> _captureCurrentPositionForReturn() async{
    try{
      final freshPos = await Geolocator.getCurrentPosition().timeout(const Duration(seconds: 6));
      final latLng = LatLng(freshPos.latitude, freshPos.longitude);
      if(mounted) {
        setState(() {
          _currentPosition = latLng;
          if(freshPos.heading >= 0){
            _currentHeading = freshPos.heading;
          }
        });
      }
      return latLng;
    } catch (_) {
      return _currentPosition;
    }
  }

  Future<void> _executeEmergencyReturn() async {
    if (_isGeneratingRoute) return;

    final destinationStart = _rideStartPoint ?? _effectiveStartPoint;
    if (destinationStart == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Brak zapisanego punktu startu pętli.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isGeneratingRoute = true);

    try {
      final currentStart = await _captureCurrentPositionForReturn();
      if (!mounted) return;
      if (currentStart == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Brak sygnału GPS — nie udało się pobrać bieżącej pozycji.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final returnRoute = await _routingApi.generateReturnRoute(
        startPoint: destinationStart,
        currentPosition: currentStart,
        profile: _selectedProfile,
        drivenPoints: List<LatLng>.from(_drivenPoints),
        avoidedPoints: _avoidedPoints,
      );
      if (!mounted) return;

      final (pts, distancesFromStartM) = _extractRouteProgress(returnRoute);

      setState(() {
        _activeRoute = returnRoute;
        _isReturnRoute = true;
        _returnStartPoint = currentStart;
        _rideRoutePoints = pts;
        _rideCumDistM = distancesFromStartM;
        _rideProgressIdx = 0;
        _remainingKm = distancesFromStartM.isNotEmpty && distancesFromStartM.last > 0
            ? distancesFromStartM.last / 1000.0
            : returnRoute.distanceKm;
        _lastAcceptedRidePos = currentStart;
        _followUser = false; 
        _routeError = null;
      });

      final bounds = returnRoute.effectiveBounds;
      if (bounds != null) {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(36, 90, 36, 230),
          ),
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Wyznaczono powrót do startu (${returnRoute.distanceKm.toStringAsFixed(1)} km).',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on RouteGenerationError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(RouteGenerationError.network().message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isGeneratingRoute = false);
      }
    }
  }
  Future<void> _exportRouteToGpx() async {
    final route = _activeRoute;
    if (route == null || _isExportingGpx) return;

    setState(() => _isExportingGpx = true);
    try {
      await _gpxExportService.exportAndShare(route);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nie udało się wyeksportować trasy do pliku GPX.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingGpx = false);
      }
    }
  }
  

  void _openAboutScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AboutScreen()),
    );
  }


  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isRiding,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _isRiding) _confirmEndRide();
  },
  child:
    Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 13.0,
              onPositionChanged: (_, hasGesture) {
                if (_isRiding && hasGesture && _followUser) {
                  setState(() => _followUser = false);
                }
              },
              onTap: (tapPosition, latLng){
                if (_isGeneratingRoute || _isRiding) return;
                if(_isAvoidEditMode){
                  setState(() {
                    _avoidedPoints.add(
                      AvoidedPoint(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        point: latLng,
                        radiusMeters: _selectedAvoidDiameterMeters / 2.0,
                      ),
                    );
                  });
                  return;
                }
                if(_activeRoute != null) return;
                _setCustomStartPoint(latLng);
              }
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://api.maptiler.com/maps/basic-v2/256/{z}/{x}/{y}.png?key=$_mapTilerApiKey',
                userAgentPackageName: 'com.velopath.app',
              ),
              if(_activeRoute!= null)...[
                RouteMapLayers.buildPolyLines(_activeRoute!),
                RouteMapLayers.buildMarkers(_activeRoute!),
              ],
              if(_avoidedPoints.isNotEmpty) ...[
                AvoidedMapLayers.buildCircles(_avoidedPoints),
                AvoidedMapLayers.buildMarkers(
                  _avoidedPoints,
                  isEditMode: _isAvoidEditMode,
                  onRemovePoint: (pointToRemove){
                    setState(() {
                      _avoidedPoints.removeWhere((p)=> p.id == pointToRemove.id);
                    });
                  }
                )
              ],
              if (_currentPosition != null)
                MarkerLayer(
                  markers: [
                    if(_currentPosition != null)
                      Marker(
                      point: _currentPosition!,
                      width: 64,
                      height: 64,
                      child: UserLocationMarker(heading: _currentHeading),
                    ), 
                    if(!_useGpsAsStart && _customStartPoint != null)
                    Marker(
                      point: _customStartPoint!,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_pin,
                        color: AppTheme.trailEmerald,
                        size: 44,
                      ),
                    ),
                  ],
                ),
              Padding(
                padding: EdgeInsets.only(
                  bottom: _isRiding ? 210 : (_activeRoute != null ? 300 : 365),
                ),
                child: RichAttributionWidget(
                  alignment: AttributionAlignment.bottomLeft,
                  attributions: [
                    TextSourceAttribution('MapTiler', onTap: () {}),
                    TextSourceAttribution('OpenStreetMap contributors',
                        onTap: () {}),
                  ],
                ),
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if(!_isRiding)...[
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _currentPosition != null
                                      ? AppTheme.trailEmerald
                                      : Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _currentPosition != null
                                    ? 'Lokalizacja GPS aktywna'
                                    : 'Szukanie lokalizacji GPS...',
                                style: const TextStyle(
                                  color: AppTheme.deepNavy,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (_activeRoute != null) ...[
                          Material(
                            color: Colors.white.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(14),
                            elevation: 3,
                            shadowColor: Colors.black.withValues(alpha: 0.14),
                            child: InkWell(
                              onTap: _isExportingGpx ? null : _exportRouteToGpx,
                              borderRadius: BorderRadius.circular(14),
                              child: Tooltip(
                                message: 'Eksportuj trasę do GPX',
                                child: SizedBox(
                                  width: 40,
                                  height: 40,
                                  child: Center(
                                    child: _isExportingGpx
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppTheme.deepNavy,
                                            ),
                                          )
                                        : Image.asset(
                                            'assets/icons/gpx_export.png',
                                            width: 21,
                                            height: 21,
                                            color: AppTheme.deepNavy,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.file_download_outlined,
                                              color: AppTheme.deepNavy,
                                              size: 21,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Material(
                          color: Colors.white.withValues(alpha: 0.95),
                          borderRadius: BorderRadius.circular(14),
                          elevation: 3,
                          shadowColor: Colors.black.withValues(alpha: 0.14),
                          child: PopupMenuButton<String>(
                            tooltip: 'Więcej opcji',
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            onSelected: (value) {
                              if (value == 'about') {
                                _openAboutScreen();
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem<String>(
                                value: 'about',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 20,
                                      color: AppTheme.deepNavy,
                                    ),
                                    SizedBox(width: 10),
                                    Text('O aplikacji i licencjach'),
                                  ],
                                ),
                              ),
                            ],
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.more_vert_rounded,
                                color: AppTheme.deepNavy,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    StartPointSelector(
                      label: _startPointLabel,
                      isUsingGps: _useGpsAsStart,
                      hasGpsFix: _currentPosition != null,
                      mapTilerApiKey: _mapTilerApiKey,
                      onUseGpsPressed: _resetStartToGps,
                      onLocationSelected: (point,placeName){
                        _setCustomStartPoint(point, label: placeName, moveCamera: true);
                      },
                    ),
                    if(_activeRoute!=null)...[
                      const SizedBox(height:8),
                      const RouteMapLegend(),
                    ],
                  ],
                  const Spacer(),
                  if (_isRiding && _isGeneratingRoute)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Wyznaczanie powrotu do startu...',
                            style: TextStyle(
                              color: AppTheme.deepNavy,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children:[
                        if(!_isRiding)...[
                          AvoidModeToggleButton(
                            isEditMode: _isAvoidEditMode,
                            excludedCount: _avoidedPoints.length,
                            onToggle: () {
                              setState(() {
                                _isAvoidEditMode = !_isAvoidEditMode;
                              });
                            },
                          ),
                          const SizedBox(height:10),
                        ],
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          elevation: 4,
                          shadowColor: Colors.black.withValues(alpha: 0.18),
                          child: InkWell(
                            onTap: _recenterOnUser,
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.my_location_rounded,
                                color: _isRiding && _followUser
                                    ? AppTheme.trailEmerald
                                    : AppTheme.deepNavy,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ), 
                  ),
                  if (_isRiding)
                    const SizedBox(height: 196)
                  else if(_isAvoidEditMode)...[
                    const SizedBox(height: 12),
                    AvoidEditPanel(
                      excludedCount: _avoidedPoints.length,
                      hasActiveRoute: _activeRoute != null,
                      selectedDiameterMeters: _selectedAvoidDiameterMeters,
                      onDiameterChanged: (value) {
                        setState(() {
                          _selectedAvoidDiameterMeters = value;
                        });
                      },
                      onClearAll: (){
                        setState(() {
                          _avoidedPoints.clear();
                        });
                      },
                      onDone: () {
                        setState(() {
                          _isAvoidEditMode = false;
                        });
                      },
                      onRecalculateRoute: (){
                        setState(() {
                          _isAvoidEditMode = false;
                        });
                        _generateRoute();
                      },
                    ),
                    if(_activeRoute != null)
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.24,
                      ),
                  ] else if(_activeRoute == null) ...[
                    if (_routeError != null) ...[
                      const SizedBox(height: 12),
                      RouteErrorCard(
                        error: _routeError!,
                        onDismiss: () {
                          setState(() {
                            _routeError = null;
                          });
                        },
                        onApplySuggestedDistance: (newDistanceKm) {
                          setState(() {
                            _targetDistanceKm = newDistanceKm;
                            _routeError = null;
                          });
                          _generateRoute();
                        },
                        onSwitchProfile: () {
                          setState(() {
                            final nextIndex = (_selectedProfile.index + 1) % BikeProfile.values.length;
                            _selectedProfile = BikeProfile.values[nextIndex];
                            _routeError = null;
                          });
                          _generateRoute();
                        },
                      ),
                    ],
                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children:[
                          DistanceSlider(
                            distanceKm: _targetDistanceKm,
                            onChanged: (value){
                              setState(() {
                                _targetDistanceKm = value;
                              });
                            },
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(
                              color: Color(0xFFE2E8F0),
                              height: 1,
                            ),
                          ),
                          BikeProfileSelector(
                            selectedProfile: _selectedProfile,
                            onChanged: (profile){
                              setState(() {
                                _selectedProfile = profile;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
                          RouteActionSection(
                            isLoading: _isGeneratingRoute,
                            errorMessage: null,
                            onGeneratePressed: _generateRoute,
                            onDismissError: (){
                              setState(() {
                                _routeError = null;
                              });
                            },
                          ),
                        ],
                      )
                    ),
                  ] else SizedBox(
                    height: MediaQuery.of(context).size.height * 0.34
                  ),
                ],
              ),
            ),
          ),

          if (_isRiding)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ActiveRidePanel(
                traveledKm: _traveledKm,
                remainingKm: _remainingKm,
                elapsed: _elapsedRideTime,
                gpsStatus: _rideGpsStatusText,
                gpsStatusColor: _rideGpsStatusColor,
                followUser: _followUser,
                onEndRide: _confirmEndRide,
                onEmergencyReturn: _confirmEmergencyReturn,
              ),
            )
          else if (_activeRoute != null)
            RouteSummarySheet(
              route: _activeRoute!,
              onClose: () {
                setState(() {
                  _activeRoute = null;
                });
              },
              onStartRide: _startRide,
            ),
          
          if (_legalLoaded && _hasAcceptedLegal && !_hasLocationPermission)
          LocationPermissionCard(
            isPermanentlyDenied: _isPermanentlyDenied,
            onRequestPermission: _requestLocationPermission,
            onOpenSettings: () async {
              await Geolocator.openAppSettings();
            },
          ),

          if (_legalLoaded && !_hasAcceptedLegal)
          WelcomeLegalOverlay(
            onAccepted: _acceptLegalNotice,
            onOpenAbout: _openAboutScreen,
          ),
        ],
      ),
    ),
    );
  }
}