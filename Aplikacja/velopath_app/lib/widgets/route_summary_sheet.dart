import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/generated_route.dart';
import '../theme/app_theme.dart';

class RouteSummarySheet extends StatefulWidget{
  final GeneratedRoute route;
  final VoidCallback onClose;
  final VoidCallback onStartRide;

  const RouteSummarySheet({
    super.key,
    required this.route,
    required this.onClose,
    required this.onStartRide,
  });

  @override
  State<RouteSummarySheet> createState() => _RouteSummarySheetState();
}
class _RouteSummarySheetState extends State<RouteSummarySheet>{
  bool _showElevationChart = true;

  @override
  Widget build(BuildContext context){
    final route = widget.route;
    return DraggableScrollableSheet(
      initialChildSize: 0.34,
      minChildSize: 0.28,
      maxChildSize: 0.68,
      snap: true,
      snapSizes: const [0.34,0.68],
      builder:(context, scrollController){
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow:[
              BoxShadow(
                color: Colors.black.withValues(alpha:0.14),
                blurRadius: 18,
                offset: const Offset(0,-4)
              ),
            ],
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(18,10,18,24),
            children:[
              Center(
                child: Container(
                  width:40,
                  height:4,
                  margin: const EdgeInsets.only(bottom:12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children:[
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Wyznaczona pętla',
                          style: TextStyle(
                            color:AppTheme.deepNavy,
                            fontSize:17,
                            fontWeight: FontWeight.w800
                          ),
                        ),
                        Text(
                          'Przeciągnij w górę, aby zobaczyć profil i nawierzchnię',
                          style: TextStyle(
                            color:AppTheme.textSecondary,
                            fontSize:11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: widget.onClose,
                    tooltip: 'Zamknij podsumowanie',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFF1F5F9)
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppTheme.deepNavy,
                      size:20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              Row(
                children:[
                  Expanded(
                    child: _MetricTile(
                      label: 'Dystans',
                      value: '${route.distanceKm.toStringAsFixed(1)} km',
                      iconWidget: Image.asset(
                        'assets/icons/trasa.png',
                        width:22,
                        height: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricTile(
                      label: 'Czas jazdy',
                      value: route.formattedDuration,
                      iconWidget: const Icon(
                        Icons.schedule_rounded,
                        size:22,
                        color: AppTheme.skyBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width:10),
                  Expanded(
                    child: _MetricTile(
                      label: 'Przewyższenia',
                      value: '+${route.elevationGainM} m',
                      iconWidget: Image.asset(
                        'assets/icons/przewyzszenie.png',
                        width:22,
                        height: 22,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: widget.onStartRide,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.trailEmerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)
                    ),
                  ),
                  icon: const Icon(Icons.navigation_rounded, size:20),
                  label: const Text(
                    'Rozpocznij jazdę',
                    style: TextStyle(
                      fontSize:15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical:16),
                child: Divider(color: Color(0xFFE2E8F0), height:1),
              ),
              const Text(
                'Struktura nawierzchni i bezpieczeństwo',
                style: TextStyle(
                  color: AppTheme.deepNavy,
                  fontSize:14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height:10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child:SizedBox(
                  height:8,
                  child: Row(
                    children:[
                      if(route.bikePathPercent > 0)
                      Expanded(
                        flex: route.bikePathPercent,
                        child: Container(color: AppTheme.trailEmerald),
                      ),
                      if(route.forestGravelPercent>0)
                      Expanded(
                        flex: route.forestGravelPercent,
                        child: Container(color: const Color(0xFF78553A)),
                      ),
                      if(route.roadPercent>0)
                      Expanded(
                        flex: route.forestGravelPercent,
                        child: Container(color: const Color(0xFF475569)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children:[
                  Expanded(
                    child: _SurfaceLegendItem(
                      assetPath: 'assets/icons/droga_rowerowa.png',
                      title: 'Droga rowerowa',
                      percent: route.bikePathPercent,
                    ),
                  ),
                  Expanded(
                    child: _SurfaceLegendItem(
                      assetPath: 'assets/icons/droga_lesna.png',
                      title: 'Leśna / szuter',
                      percent: route.forestGravelPercent,
                    ),
                  ),
                  Expanded(
                    child: _SurfaceLegendItem(
                      assetPath: 'assets/icons/droga_asfalt.png',
                      title: 'Ulica',
                      percent: route.roadPercent,
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: Color(0xFFE2E8F0), height: 1),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Profil wysokościowy',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Switch.adaptive(
                    value: _showElevationChart,
                    activeTrackColor: AppTheme.trailEmerald,
                    onChanged: (val) {
                      setState((){
                        _showElevationChart = val;
                      });
                    },
                  ),
                ],
              ),
              if(_showElevationChart && route.elevationProfile.length >= 2)
              _ElevationChartCard(
                elevations: route.elevationProfile,
              totalDistanceKm: route.distanceKm,
              ),
            ],
          ),

        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget{
  final String label;
  final String value;
  final Widget iconWidget;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.iconWidget,
  });

  @override
  Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child:Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children:[
          iconWidget,
          const SizedBox(height:6),
          Text(
            value,
            maxLines:1,
            overflow:TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.deepNavy,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height:2),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _SurfaceLegendItem extends StatelessWidget{
  final String assetPath;
  final String title;
  final int percent;

  const _SurfaceLegendItem({
    required this.assetPath,
    required this.title,
    required this.percent,
  });

  @override
  Widget build(BuildContext context){
    return Row(
      children:[
        Image.asset(assetPath, width:22,height:22),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$percent%',
                style: const TextStyle(
                  color: AppTheme.deepNavy,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ElevationChartCard extends StatelessWidget{
  final List<double> elevations;
  final double totalDistanceKm;

  const _ElevationChartCard({
    required this.elevations,
    required this.totalDistanceKm,
  });

  @override
  Widget build(BuildContext context){
    final minEle = elevations.reduce(math.min);
    final maxEle = elevations.reduce(math.max);

    return Container(
      margin: const EdgeInsets.only(top:8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0XFFE2E8F0))
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children:[
              Text(
                
                'Min: ${minEle.round()} m n.p.m.',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Max: ${maxEle.round()} m n.p.m.',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 110,
            width: double.infinity,
            child: CustomPaint(
              painter: _ElevationProfilePainter(elevations: elevations),
            ),
          ),
          const SizedBox(height:8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children:[
              const Text(
                '0 km',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 10.5),
              ),
              Text(
                '${(totalDistanceKm / 2).toStringAsFixed(1)} km',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 10.5),
              ),
              Text(
                '${(totalDistanceKm).toStringAsFixed(1)} km',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 10.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ElevationProfilePainter extends CustomPainter{
  final List<double> elevations;
  
  _ElevationProfilePainter({required this.elevations});

  @override
  void paint(Canvas canvas, Size size){
    if(elevations.length <2) return;

    final minEle = elevations.reduce(math.min);
    final maxEle = elevations.reduce(math.max);
    final range = math.max(maxEle-minEle, 10.0);

    final gridPaint = Paint()
    ..color = const Color(0xFFE2E8F0)
    ..strokeWidth=1;

    for(int i = 0; i <= 2 ;i++){
      final y = size.height * (i/2);
      canvas.drawLine(Offset(0,y),Offset(size.width,y), gridPaint);
    }

    final linePath = Path();
    final fillPath = Path();

    for(int i = 0; i < elevations.length; i++ ){
      final x = (i/(elevations.length - 1)) * size.width;
      final normalized = (elevations[i]-minEle) / range;
      final y = size.height - (normalized * (size.height - 14) + 7);

      if(i==0){
        linePath.moveTo(x,y);
        fillPath.moveTo(x,size.height);
        fillPath.lineTo(x,y);
      } else {
        linePath.lineTo(x,y);
        fillPath.lineTo(x,y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors:[
        AppTheme.trailEmerald.withValues(alpha:0.32),
        AppTheme.trailEmerald.withValues(alpha:0.02),
      ],
    ).createShader(Rect.fromLTWH(0,0,size.width,size.height));

    final linePaint = Paint()
    ..color = AppTheme.trailEmerald
    ..strokeWidth = 2.5
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(linePath,linePaint);
  }

  @override
  bool shouldRepaint(covariant _ElevationProfilePainter oldDelegate){
    return oldDelegate.elevations != elevations;
  }
}