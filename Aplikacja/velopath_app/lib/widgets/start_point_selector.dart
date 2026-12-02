import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:latlong2/latlong.dart';
import '../theme/app_theme.dart';

class StartPointSelector extends StatelessWidget{
  final String label;
  final bool isUsingGps;
  final bool hasGpsFix;
  final String mapTilerApiKey;
  final VoidCallback onUseGpsPressed;
  final void Function(LatLng point, String placeName) onLocationSelected;

  const StartPointSelector({
    super.key,
    required this.label,
    required this.isUsingGps,
    required this.hasGpsFix,
    required this.mapTilerApiKey,
    required this.onUseGpsPressed,
    required this.onLocationSelected,
  });


  void _openSearchSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _AddressSearchSheet(
        mapTilerApiKey: mapTilerApiKey,
        hasGpsFix: hasGpsFix,
        onUseGps: () {
          Navigator.pop(ctx);
          onUseGpsPressed();
        },
        onSelectResult: (point, name) {
          Navigator.pop(ctx);
          onLocationSelected(point, name);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ), 
        ],
      ),
      child: Row(
        children:[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: (isUsingGps? AppTheme.skyBlue : AppTheme.trailEmerald).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isUsingGps ? Icons.my_location_rounded : Icons.flag_rounded,
              color: isUsingGps ? AppTheme.skyBlue : AppTheme.trailEmerald,
              size: 18,
            )
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap:() => _openSearchSheet(context),
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children:[
                  const Text(
                    'Punkt startu (lub stuknij w mapę)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: () => _openSearchSheet(context),
            icon: const Icon(
              Icons.search_rounded,
              color: AppTheme.deepNavy,
              size: 20,
            ),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
          if(!isUsingGps) IconButton(
            onPressed: onUseGpsPressed,
            tooltip: 'Użyj mojej lokalizacji GPS',
            icon: const Icon(
              Icons.my_location_rounded,
              color: AppTheme.skyBlue,
              size: 20,
            ),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
        ],
      )
    );
  }
}
class _AddressSearchSheet extends StatefulWidget{
  final String mapTilerApiKey;
  final bool hasGpsFix;
  final VoidCallback onUseGps;
  final void Function(LatLng point, String placeName) onSelectResult;

  const _AddressSearchSheet({
    required this.mapTilerApiKey,
    required this.hasGpsFix,
    required this.onUseGps,
    required this.onSelectResult,
  });

  @override
  State<_AddressSearchSheet> createState() => _AddressSearchSheetState();
}

class _AddressSearchSheetState extends State<_AddressSearchSheet>{
  final TextEditingController _searchController = TextEditingController();
  List _results = [];
  bool _isSearching = false;
  String? _searchError;

  @override
  void dispose(){
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchAddress(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) {
      setState(() {
        _results = [];
        _searchError = null;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    final client = HttpClient();
    try{
      final encoded = Uri.encodeComponent(trimmed);
      
      final uri = Uri.parse('https://api.maptiler.com/geocoding/$encoded.json?key=${widget.mapTilerApiKey}&language=pl&limit=5');
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'com.velopath.app');
      final response = await request.close();

      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body) as Map <String,dynamic>;
        final features = (data['features'] as List<dynamic>? ?? []);

        if (!mounted) return;
        setState((){
          _results
          ..clear()
          ..addAll(features.map((f){
            final coords = f['center'] as List<dynamic>;
            return{
              'name': f['place_name_pl'] ?? f['place_name'] ?? trimmed,
              'latLng' : LatLng(
                (coords[1] as num).toDouble(),
                (coords[0] as num).toDouble(),
              ),
            };
          }));
        });
      } else {
        if(!mounted) return;
        setState((){
          _searchError = 'Błąd wyszukiwania (kod ${response.statusCode}).';
        });
      }
    } catch (e){
      if (!mounted) return;
      setState((){
        _searchError = 'Błąd połączenia: $e';
      });
    } finally {
      client.close();
      if(mounted){
        setState((){
          _isSearching = false;
        });
      }
    }
  }
  @override
  Widget build(BuildContext context){
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight:maxSheetHeight),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom:14),
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            TextField(
              controller: _searchController,
              autofocus:true,
              textInputAction: TextInputAction.search,
              onChanged: _searchAddress,
              decoration: InputDecoration(
                hintText: 'Wpisz ulicę, miasto lub punkt orientacyjny...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty ? IconButton(
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: (){
                    _searchController.clear();
                    _searchAddress('');
                  },

                )
                : null,
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height:10),
            ListTile(
              contentPadding:const EdgeInsets.symmetric(horizontal:8),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE0F2FE),
                child: Icon(Icons.my_location_rounded, color: AppTheme.skyBlue),
              ),
              title: const Text(
                'Użyj bieżącej lokalizacji GPS',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize:14),
              ),
              subtitle: Text(
                widget.hasGpsFix ? 'Punkt startu podąża za twoją pozycją' : 'Oczekiwanie na sygnał GPS',
                style: const TextStyle(fontSize: 12),
              ),
              onTap: widget.onUseGps,
            ),
            if(_isSearching)
              const Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else if (_searchError != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _searchError!,
                  style:
                    const TextStyle(color: Color(0xFFDC2626), fontSize: 13),

                ),
              )
            else
              ..._results.map(
                (item) => Column (
                  mainAxisSize: MainAxisSize.min,
                  children:[
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                      leading: const Icon(
                        Icons.location_on_outlined,
                        color: AppTheme.deepNavy,
                      ),
                      title: Text(
                        item['name'] as String,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:const TextStyle(fontSize: 13.5),
                      ),
                      onTap: () => widget.onSelectResult(
                        item['latLng'] as LatLng,
                        item['name'] as String,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}