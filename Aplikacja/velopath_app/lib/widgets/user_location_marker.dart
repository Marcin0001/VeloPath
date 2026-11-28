import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class UserLocationMarker extends StatelessWidget {
  final double heading;

  const UserLocationMarker({super.key, required this.heading});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      child: Container(
        width: 40,
        height: 40,
        child: Stack(
          alignment: Alignment.center,
          children:[
            Transform.rotate(
              angle: heading * (math.pi / 180),
              child: Image.asset(
                'assets/icons/gps_marker.png',
                width: 64,
                height: 64,             
                ),
            ),
          ],
        ),
      ),
    );
  }
}
