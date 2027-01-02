import 'dart:io';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/generated_route.dart';

class GpxExportService {
  Future<void> exportAndShare(GeneratedRoute route) async {
    final gpxContent = buildGpxContent(route);
    final tempDir = await getTemporaryDirectory();
    final fileName = _buildFileName();
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsString(gpxContent);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'application/gpx+xml',
            name: fileName,
          ),
        ],
        subject: route.name,
        text:
            'Trasa z aplikacji VeloPath (${route.distanceKm.toStringAsFixed(1)} km)',
      ),
    );
  }

  String buildGpxContent(GeneratedRoute route) {
    final points = <LatLng>[];
    for (final seg in route.segments) {
      if (seg.points.isEmpty) continue;
      if (points.isEmpty) {
        points.addAll(seg.points);
      } else {
        points.addAll(seg.points.skip(1));
      }
    }

    if (points.isEmpty) {
      throw StateError('Trasa nie zawiera punktów do wyeksportowania.');
    }

    final hasMatchingElevation = route.elevationProfile.length == points.length;
    final escapedName = _escapeXml(route.name);
    final timestamp = DateTime.now().toUtc().toIso8601String();

    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<gpx version="1.1" creator="VeloPath" '
        'xmlns="http://www.topografix.com/GPX/1/1">',
      )
      ..writeln('  <metadata>')
      ..writeln('    <name>$escapedName</name>')
      ..writeln('    <time>$timestamp</time>')
      ..writeln('  </metadata>')
      ..writeln('  <trk>')
      ..writeln('    <name>$escapedName</name>')
      ..writeln('    <trkseg>');

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final lat = p.latitude.toStringAsFixed(6);
      final lon = p.longitude.toStringAsFixed(6);
      if (hasMatchingElevation) {
        final ele = route.elevationProfile[i].toStringAsFixed(1);
        buffer.writeln(
          '      <trkpt lat="$lat" lon="$lon"><ele>$ele</ele></trkpt>',
        );
      } else {
        buffer.writeln('      <trkpt lat="$lat" lon="$lon" />');
      }
    }

    buffer
      ..writeln('    </trkseg>')
      ..writeln('  </trk>')
      ..writeln('</gpx>');

    return buffer.toString();
  }

  String _buildFileName() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return 'velopath_$y-$m-${d}_$hh-$mm.gpx';
  }

  String _escapeXml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}