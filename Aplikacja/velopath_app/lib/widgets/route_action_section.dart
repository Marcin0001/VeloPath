import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class RouteActionSection extends StatelessWidget {
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onGeneratePressed;
  final VoidCallback onDismissError;

  const RouteActionSection({
    super.key,
    required this.isLoading,
    required this.errorMessage,
    required this.onGeneratePressed,
    required this.onDismissError,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children:[
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          child: errorMessage == null ? const SizedBox.shrink() : Container(
            margin: const EdgeInsets.only(bottom:12),
            padding: const EdgeInsets.symmetric(horizontal:12, vertical:10),
            decoration: BoxDecoration(
              color: const Color (0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFDC2626),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF991B1B),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: onDismissError,
                  child: const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.close_rounded,
                      color: Color(0xFF991B1B),
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: isLoading? null : onGeneratePressed,
            style: ElevatedButton.styleFrom(
              backgroundColor:AppTheme.skyBlue,
              disabledBackgroundColor: AppTheme.skyBlue.withValues(alpha: 0.75),
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white,
              elevation: isLoading ? 0 : 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: isLoading ? const Row(
                key: ValueKey('loading'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Wyznaczanie trasy...',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
              : const Row(
                key: ValueKey('idle'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Wyznacz trasę',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}