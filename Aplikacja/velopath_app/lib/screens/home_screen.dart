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
  bool _isCheckingPermission = true;
  bool _hasLocationPermission = false;
  bool _isPermanentlyDenied = false;
  StreamSubscription<Position>? _positionStream;
  double _targetDistanceKm = 15.0;
  bool _isGeneratingRoute = false;
  String? _routeError;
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
        _isCheckingPermission = false;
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
      _mapController.move(_currentPosition!, 15.5);
    } else{
      _requestLocationPermission();
    }
  }
  
  Future<void> _generateRoute() async{
    if (_currentPosition == null){
      setState(() {
        _routeError = 'Brak sygnału GPS. Poczekaj na ustalenie pozycji lub włącz lokalizację.';
      });
      return;
    }
    setState((){
      _isGeneratingRoute = true;
      _routeError = null;
    });

    try {
    
      await Future.delayed(const Duration(seconds: 2));

      if (!mounted) return;
    
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _routeError =
          'Nie udało się wyznaczyć trasy. Sprawdź połączenie z internetem lub zmień parametry pętli.';
    });
  } finally {
    if (mounted) {
      setState(() {
        _isGeneratingRoute = false;
      });
    }
  }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 13.0,
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://api.maptiler.com/maps/basic-v2/256/{z}/{x}/{y}.png?key=$_mapTilerApiKey',
                userAgentPackageName: 'com.velopath.app',
              ),
              if (_currentPosition != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _currentPosition!,
                      width: 64,
                      height: 64,
                      child: UserLocationMarker(heading: _currentHeading),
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

                  Align(
                    alignment: Alignment.centerRight,
                    child: Material(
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
                  ),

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
                          errorMessage: _routeError,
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
                ],
              ),
            ),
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

  Widget _buildRecenterButton() {
    return Material(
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
    );
  }
}