import 'package:flutter/material.dart';

/// Uygulama simgesi: her ekranın üst köşesinde küçük olarak hep görünür.
/// Dokunmaları engellemez; üst çubuk düğmeleri için yer bırakılır
/// (bkz. tema: AppBarTheme.actionsPadding).
class CornerLogo extends StatelessWidget {
  const CornerLogo({super.key});

  /// Logonun kapladığı genişlik (kenar boşluğu dahil).
  static const reserved = 46.0;
  static const size = 30.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return PositionedDirectional(
      top: top + (68 - size) / 2,
      end: 8,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white70, width: 1.2),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 3),
              ],
              image: const DecorationImage(
                image: AssetImage('assets/img/logo.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
