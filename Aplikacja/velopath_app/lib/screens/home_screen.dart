import 'package:flutter/material.dart';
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

  LatLng? get _effectiveStartPoint => _useGpsAsStart ? _currentPosition : _customStartPoint;
  @override
  void initState() {
    super.initState();
    _checkInitialPermission();
  }
  @override
  void dispose() {
    _positionStream?.cancel();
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
        setState(() {
          _currentPosition = LatLng(pos.latitude, pos.longitude);
          if (pos.heading >= 0) {
            _currentHeading = pos.heading;
          }
        });
      },
    );
  }
    
  void _recenterOnUser(){
    if(_currentPosition != null){
      _mapController.move(_currentPosition!, 15.0, offset: const Offset(0, -130));
    } else{
      _requestLocationPermission();
    }
  }
  
  Future<void> _generateRoute() async {
    final startPoint = _effectiveStartPoint;
    final avoidedPayload = _avoidedPoints.map((e) => e.toJson()).toList();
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
      
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return;

      final radiusDeg = (_targetDistanceKm / 6.28) / 111.0;
      List<LatLng> arcPoints(int fromStep, int toStep) {
        return List.generate(toStep - fromStep + 1, (idx) {
          final angle = ((fromStep + idx) / 36) * 2 * math.pi;
          return LatLng(
            startPoint.latitude + radiusDeg * (1 - math.cos(angle)),
            startPoint.longitude + (radiusDeg * 1.4) * math.sin(angle),
          );
        });
      }

      final isCity = _selectedProfile == BikeProfile.city;
      final avgSpeedKmh = isCity ? 18.0 : 15.0;
      final minutes = ((_targetDistanceKm / avgSpeedKmh) * 60).round();

      final route = GeneratedRoute(
        name: 'Wyznaczona pętla',
        bounds: null,
        segments: [
          RouteSegment(
            points: arcPoints(0, 14),
            surfaceType: RoadSurfaceType.bikePath,
          ),
          RouteSegment(
            points: arcPoints(14, 26),
            surfaceType: RoadSurfaceType.forestGravel,
          ),
          RouteSegment(
            points: arcPoints(26, 36),
            surfaceType: RoadSurfaceType.generalRoad,
          ),
        ],
        distanceKm: _targetDistanceKm,
        estimatedDuration: Duration(minutes: minutes),
        elevationGainM: (_targetDistanceKm * (isCity ? 9 : 18)).round(),
        elevationProfile: const [
          182, 186, 195, 204, 198, 212, 226, 219, 208, 194, 189, 182
        ],
        bikePathPercent: isCity ? 62 : 24,
        forestGravelPercent: isCity ? 18 : 61,
        roadPercent: isCity ? 20 : 15,
      );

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 13.0,
              onTap: (tapPosition, latLng){
                if(_isGeneratingRoute) return;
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
                padding: const EdgeInsets.only(bottom: 395),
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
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
                            color: _currentPosition != null ? AppTheme.trailEmerald : Colors.red,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _currentPosition != null ? 'Lokalizacja GPS aktywna' : 'Szukanie lokalizacji GPS...',
                          style: const TextStyle(
                            color: AppTheme.deepNavy,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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

                  const Spacer(),

                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children:[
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
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          elevation: 4,
                          shadowColor: Colors.black.withValues(alpha: 0.18),
                          child: InkWell(
                            onTap: _recenterOnUser,
                            borderRadius: BorderRadius.circular(16),
                            child: const SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.my_location_rounded,
                                color: AppTheme.deepNavy,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ), 
                  ),
                  if(_isAvoidEditMode)...[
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

          if(_activeRoute!= null)
          RouteSummarySheet(
            route: _activeRoute!,
            onClose: (){
              setState(() {
                _activeRoute = null;
              });
            },
            onStartRide: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Rozpoczęto nawigację.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          
          if (!_hasLocationPermission)
            LocationPermissionCard(
              isPermanentlyDenied: _isPermanentlyDenied,
              onRequestPermission: _requestLocationPermission,
              onOpenSettings: () async {
                await Geolocator.openAppSettings();
              },
            ),
        ],
      ),
    );
  }
}