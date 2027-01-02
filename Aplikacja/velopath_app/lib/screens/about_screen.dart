import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String _appVersion = '1.0.0';
  static const String _osmCopyrightUrl = 'https://www.openstreetmap.org/copyright';
  static const String _mapTilerCopyrightUrl = 'https://www.maptiler.com/copyright/';

  Future<void> _openUrl(BuildContext context, String rawUrl) async{
    final uri = Uri.parse(rawUrl);
    try{
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && context.mounted){
        _showLinkError(context);
      }
    } catch(_){
      if (context.mounted){
        _showLinkError(context);
      }
    }
  }

  void _showLinkError(BuildContext context){
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Nie udało się otworzyć linku w przeglądarce.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context){
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'O aplikacji i licencjach',
          style: TextStyle(
            color: AppTheme.deepNavy,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.deepNavy,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children:[
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children:[
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppTheme.deepNavy.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Image.asset(
                    'assets/icons/app_icon_foreground.png'
                  ),
                ),
                const SizedBox(height:12),
                const Text(
                  'VeloPath',
                  style: TextStyle(
                    color: AppTheme.deepNavy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height:4),
                const Text(
                  'Wersja $_appVersion',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Generator pętli rowerowych dopasowanych do dystansu, profilu jazdy i stref wykluczeń.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.description_outlined,
                    color: AppTheme.deepNavy,
                  ),
                  title: const Text(
                    'Licencje open source',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Biblioteki Flutter (BSD / MIT i inne)',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                  ),
                  onTap: () {
                    showLicensePage(
                      context: context,
                      applicationName: 'VeloPath',
                      applicationVersion: _appVersion,
                      applicationIcon: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Image.asset(
                        'assets/icons/app_icon_foreground.png',
                        width: 40,
                        height: 40,
                      ),
                    ),
                      applicationLegalese:
                          '© ${DateTime.now().year} VeloPath\n'
                          'Dane mapowe: © OpenStreetMap contributors (ODbL)',
                    );
                  },
                ),
                const Divider(height: 1, indent: 56, color: Color(0xFFE2E8F0)),
                ListTile(
                  leading: const Icon(
                    Icons.map_outlined,
                    color: AppTheme.trailEmerald,
                  ),
                  title: const Text(
                    'Prawa autorskie OpenStreetMap',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    '© OpenStreetMap contributors (licencja ODbL)',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  trailing: const Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                  onTap: () => _openUrl(context, _osmCopyrightUrl),
                ),
                const Divider(height: 1, indent: 56, color: Color(0xFFE2E8F0)),
                ListTile(
                  leading: const Icon(
                    Icons.layers_outlined,
                    color: AppTheme.deepNavy,
                  ),
                  title: const Text(
                    'MapTiler',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Podkład mapowy i geokodowanie',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  trailing: const Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                  onTap: () => _openUrl(context, _mapTilerCopyrightUrl),
                ),
              ],
            ),
          )
        ]
      )
    );
  }
}