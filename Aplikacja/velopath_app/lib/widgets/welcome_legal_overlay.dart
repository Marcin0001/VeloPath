import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class WelcomeLegalOverlay extends StatefulWidget{
  final VoidCallback onAccepted;
  final VoidCallback onOpenAbout;

  const WelcomeLegalOverlay({
    super.key,
    required this.onAccepted,
    required this.onOpenAbout,
  });

  @override
  State<WelcomeLegalOverlay> createState() => _WelcomeLegalOverlayState();
}

class _WelcomeLegalOverlayState extends State<WelcomeLegalOverlay>{
  bool _isChecked = false;

  @override
  Widget build(BuildContext context){
    final maxHeight = MediaQuery.of(context).size.height * 0.86;
    return Positioned.fill(
      child:ColoredBox(
        color:Colors.black.withValues(alpha:0.55),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:420,
                  maxHeight: maxHeight,
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  elevation: 12,
                  shadowColor: Colors.black.withValues(alpha: 0.28),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20,20,20,14),
                        child: Column(
                          children: [
                            Container(
                              width: 58,
                              height: 58,
                              decoration: BoxDecoration(
                                color: AppTheme.deepNavy.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.all(10),
                              child: Image.asset(
                                'assets/icons/app_icon_foreground.png'
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Witaj w VeloPath',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.deepNavy,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Zanim ruszysz w trasę, zapoznaj się z ważnymi informacjami i zasadami korzystania z aplikacji.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 13,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                          child: Column(
                            children: [
                              const _LegalInfoTile(
                                icon: Icons.gavel_rounded,
                                iconColor: Color(0xFF2563EB),
                                iconBgColor: Color(0xFFDBEAFE),
                                title: 'Nadrzędność przepisów prawa',
                                description:
                                    'Proponowane trasy mają charakter wyłącznie pomocniczy. '
                                    'Obowiązujące przepisy ruchu drogowego, znaki oraz '
                                    'sygnalizacja świetlna mają zawsze bezwzględne pierwszeństwo '
                                    'przed wskazaniami aplikacji.',
                              ),
                              const SizedBox(height: 10),
                              const _LegalInfoTile(
                                icon: Icons.warning_amber_rounded,
                                iconColor: AppTheme.basicRoad,
                                iconBgColor: Color(0xFFFEF3C7),
                                title: 'Brak odpowiedzialności za stan dróg',
                                description:
                                    'Dane mapowe pochodzą z otwartych źródeł (OpenStreetMap) '
                                    'i mogą nie uwzględniać remontów, objazdów, przeszkód '
                                    'ani aktualnego stanu nawierzchni. Twórcy aplikacji nie '
                                    'ponoszą odpowiedzialności za stan techniczny dróg, '
                                    'przejezdność szlaków ani szkody powstałe podczas jazdy.',
                              ),
                              const SizedBox(height: 10),
                              const _LegalInfoTile(
                                icon: Icons.privacy_tip_outlined,
                                iconColor: AppTheme.trailEmerald,
                                iconBgColor: Color(0xFFD1FAE5),
                                title: 'Prywatność i dane (RODO)',
                                description:
                                    'Współrzędne GPS służą wyłącznie do wyznaczania tras '
                                    'na serwerze routingu oraz bieżącego śledzenia przejazdu. '
                                    'Podkład mapowy i wyszukiwanie adresów realizuje MapTiler. '
                                    'Aplikacja nie wymaga zakładania konta, nie profiluje '
                                    'użytkowników ani nie udostępnia danych w celach '
                                    'marketingowych. Zgoda zapisywana jest lokalnie na urządzeniu.',
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: widget.onOpenAbout,
                                  icon: const Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Zobacz licencje i prawa autorskie map',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.deepNavy,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: Color(0xFFE2E8F0)),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () =>
                                  setState(() => _isChecked = !_isChecked),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Checkbox(
                                      value: _isChecked,
                                      activeColor: AppTheme.trailEmerald,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      onChanged: (value) {
                                        setState(
                                          () => _isChecked = value ?? false,
                                        );
                                      },
                                    ),
                                    const Expanded(
                                      child: Text(
                                        'Zapoznałem/am się z powyższymi informacjami i akceptuję warunki korzystania z aplikacji.',
                                        style: TextStyle(
                                          color: AppTheme.deepNavy,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton(
                                onPressed:
                                    _isChecked ? widget.onAccepted : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.trailEmerald,
                                  disabledBackgroundColor:
                                      const Color(0xFFE2E8F0),
                                  foregroundColor: Colors.white,
                                  disabledForegroundColor:
                                      const Color(0xFF94A3B8),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  'Akceptuję i kontynuuj',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
class _LegalInfoTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String title;
  final String description;

  const _LegalInfoTile({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.deepNavy,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}