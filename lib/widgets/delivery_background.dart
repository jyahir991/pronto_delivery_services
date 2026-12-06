import 'package:flutter/material.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart';

class DeliveryBackground extends StatelessWidget {
  final Widget child;
  const DeliveryBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF1E1E1E),
            Color(0xFF242424),
            Color(0xFF2A2A2A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          // Círculos difusos
          Positioned(
            top: -40,
            left: -30,
            child: _blurCircle(160, AppColors.accent.withValues(alpha: 0.14)),
          ),
          Positioned(
            bottom: -50,
            right: -40,
            child: _blurCircle(190, Colors.orange.withValues(alpha: 0.11)),
          ),
            Positioned(
              top: 120,
              right: -60,
              child: _blurCircle(150, Colors.red.withValues(alpha: 0.09)),
            ),
          Positioned(
            top: 300,
            left: -70,
            child: _blurCircle(170, Colors.blue.withValues(alpha: 0.08)),
          ),
          // Capa de íconos decorativos
          ..._iconSpecs.map(_positionedIcon),
          // Contenido
          child,
        ],
      ),
    );
  }

  // Lista de especificaciones de íconos (ajusta posiciones según necesidad)
  List<_IconSpec> get _iconSpecs => const [
        _IconSpec(icon: Icons.delivery_dining, top: 90, left: 24, size: 110, alpha: 0.05),
        _IconSpec(icon: Icons.local_shipping, bottom: 150, right: 28, size: 100, alpha: 0.05),
        _IconSpec(icon: Icons.shopping_bag, bottom: 48, left: 60, size: 90, alpha: 0.05),
        _IconSpec(icon: Icons.fastfood, top: 40, right: 40, size: 80, alpha: 0.045),
        _IconSpec(icon: Icons.storefront, top: 240, left: 30, size: 95, alpha: 0.05),
        _IconSpec(icon: Icons.map, top: 180, right: 25, size: 85, alpha: 0.045),
        _IconSpec(icon: Icons.receipt_long, bottom: 220, left: 32, size: 78, alpha: 0.04),
        _IconSpec(icon: Icons.shopping_cart, bottom: 310, right: 50, size: 88, alpha: 0.045),
        _IconSpec(icon: Icons.motorcycle, top: 330, right: 70, size: 82, alpha: 0.05),
        _IconSpec(icon: Icons.location_on, bottom: 95, right: 110, size: 70, alpha: 0.04),
        _IconSpec(icon: Icons.payments, top: 430, left: 90, size: 76, alpha: 0.04),
      ];

  Widget _positionedIcon(_IconSpec s) {
    return Positioned(
      top: s.top,
      left: s.left,
      right: s.right,
      bottom: s.bottom,
      child: Transform.rotate(
        angle: -0.1, // Rotación ligera para un efecto dinámico
        child: Icon(
          s.icon,
          size: s.size,
          color: Colors.white.withValues(alpha: s.alpha),
        ),
      ),
    );
  }

  Widget _blurCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
    );
  }
}

class _IconSpec {
  final IconData icon;
  final double? top;
  final double? left;
  final double? right;
  final double? bottom;
  final double size;
  final double alpha;


  const _IconSpec({
    required this.icon,
    this.top,
    this.left,
    this.right,
    this.bottom,
    required this.size,
    required this.alpha,
  });
}