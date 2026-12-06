import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pronto_delivery_services/models/cart_provider.dart';
import 'package:pronto_delivery_services/screen/carrito.dart' as carrito_screen;
import 'package:pronto_delivery_services/screen/merchant_detail.dart';
import 'package:pronto_delivery_services/screen/buscar_direccion_screen.dart';
import 'package:pronto_delivery_services/models/ubicacion.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart';
import 'package:pronto_delivery_services/widgets/delivery_background.dart';
import 'package:provider/provider.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class Merchant {
  final String id;
  final String name;
  final String hours; // Formato antiguo: "HH:MM - HH:MM"
  final Map<String, String>
  horasPorDia; // Nuevos: {LUNES: "12:00 - 23:00", ...}
  final String imageUrl;
  final String calle;
  final String colonia;

  Merchant({
    required this.id,
    required this.name,
    required this.hours,
    required this.imageUrl,
    this.calle = '',
    this.colonia = '',
    this.horasPorDia = const {},
  });
}

class _MenuScreenState extends State<MenuScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<Merchant> _allMerchants = [];
  late List<Merchant> _filtered;
  late PageController _pageController;
  int _currentPage = 0;
  Ubicacion? _ubicacionSeleccionada;
  bool _isAnimatingCart = false;
  int _previousItemCount = 0;

  final List<String> _adImages = [
    'https://images.unsplash.com/photo-1607082348824-0a96f2a4b9da?w=800',
    'https://images.unsplash.com/photo-1513104890138-7c749659a591?w=800',
    'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=800',
    'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=800',
    'https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?w=800',
  ];

  // Mapping de días de la semana en español
  static const Map<int, String> _diasSemana = {
    1: 'LUNES',
    2: 'MARTES',
    3: 'MIÉRCOLES',
    4: 'JUEVES',
    5: 'VIERNES',
    6: 'SÁBADO',
    7: 'DOMINGO',
  };

  // Función para obtener el día actual en español
  String _getDiaActual() {
    return _diasSemana[DateTime.now().weekday] ?? 'LUNES';
  }

  // Función para parsear una hora en formato "HH:MM" a minutos
  int _parseHora(String hora) {
    try {
      final partes = hora.trim().split(':');
      final h = int.parse(partes[0]);
      final m = partes.length > 1 ? int.parse(partes[1]) : 0;
      return h * 60 + m;
    } catch (e) {
      return 0;
    }
  }

  // Función para obtener el rango de horario de hoy: "HH:MM - HH:MM"
  String _getHorarioHoy(Map<String, String> horasPorDia) {
    final diaActual = _getDiaActual();
    return horasPorDia[diaActual] ?? '';
  }

  // Función mejorada para verificar si el comercio está abierto
  bool _isOpen(Merchant merchant) {
    try {
      final now = DateTime.now();
      final horarioHoy = _getHorarioHoy(merchant.horasPorDia);

      // Si hay horarios por día, usar esos; si no, usar el formato antiguo
      final horarioAUsar = horarioHoy.isNotEmpty ? horarioHoy : merchant.hours;

      if (horarioAUsar.isEmpty)
        return true; // Si no hay horario definido, está abierto

      // Verificar si está explícitamente marcado como CERRADO
      if (horarioAUsar.toUpperCase().contains('CERRADO')) {
        return false;
      }

      final partes = horarioAUsar.split('-');
      if (partes.length != 2) return true;

      final horaApertura = _parseHora(partes[0]);
      final horaCierre = _parseHora(partes[1]);
      final horaActual = now.hour * 60 + now.minute;

      // Si horaCierre < horaApertura (ej: 00:00 - 23:20), hay cruce de medianoche
      if (horaCierre < horaApertura) {
        return horaActual >= horaApertura || horaActual <= horaCierre;
      }

      return horaActual >= horaApertura && horaActual <= horaCierre;
    } catch (e) {
      print('Error al verificar horario: $e');
      return true;
    }
  }

  // Función para obtener la hora de apertura de hoy
  String _getHoraApertura(Merchant merchant) {
    try {
      final horarioHoy = _getHorarioHoy(merchant.horasPorDia);
      final horarioAUsar = horarioHoy.isNotEmpty ? horarioHoy : merchant.hours;

      if (horarioAUsar.isEmpty) return '---';

      final partes = horarioAUsar.split('-');
      return partes.isNotEmpty ? partes[0].trim() : '---';
    } catch (e) {
      return '---';
    }
  }

  // Función para obtener la hora de cierre de hoy
  String _getHoraCierre(Merchant merchant) {
    try {
      final horarioHoy = _getHorarioHoy(merchant.horasPorDia);
      final horarioAUsar = horarioHoy.isNotEmpty ? horarioHoy : merchant.hours;

      if (horarioAUsar.isEmpty) return '---';

      final partes = horarioAUsar.split('-');
      return partes.length > 1 ? partes[1].trim() : '---';
    } catch (e) {
      return '---';
    }
  }

  // Método para obtener comercios de Firebase
  Future<void> _fetchMerchants() async {
    try {
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('merchants')
          .get();

      final List<Merchant> firebaseMerchants = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;

        // Extraer horarios por día de semana
        final Map<String, String> horasPorDia = {};
        final diasSemana = [
          'LUNES',
          'MARTES',
          'MIÉRCOLES',
          'JUEVES',
          'VIERNES',
          'SÁBADO',
          'DOMINGO',
        ];

        // Primero: intentar cargar desde campos directos (LUNES, MARTES, etc.)
        for (final dia in diasSemana) {
          if (data.containsKey(dia) && data[dia] is String) {
            horasPorDia[dia] = data[dia];
          }
        }

        // Segundo: si no hay horarios directos, intentar desde la estructura 'Horarios'
        if (horasPorDia.isEmpty && data.containsKey('Horarios')) {
          final horarios = data['Horarios'];
          if (horarios is Map<String, dynamic>) {
            for (final dia in diasSemana) {
              if (horarios.containsKey(dia)) {
                final valorDia = horarios[dia];
                if (valorDia is String) {
                  horasPorDia[dia] = valorDia;
                } else if (valorDia is Map<String, dynamic> &&
                    valorDia.containsKey('inicio') &&
                    valorDia.containsKey('fin')) {
                  // Si es un objeto con 'inicio' y 'fin'
                  horasPorDia[dia] =
                      '${valorDia['inicio']} - ${valorDia['fin']}';
                } else if (valorDia != null) {
                  horasPorDia[dia] = valorDia.toString();
                }
              }
            }
          }
        }

        return Merchant(
          id: data['id'] ?? doc.id,
          name: data['name'] ?? '',
          hours: data['hours'] ?? '',
          imageUrl: data['imageUrl'] ?? '',
          calle: data['calle'] ?? '',
          colonia: data['colonia'] ?? '',
          horasPorDia: horasPorDia,
        );
      }).toList();

      setState(() {
        _allMerchants = [..._allMerchants, ...firebaseMerchants];
        _filtered = List.from(_allMerchants);
      });
    } catch (e) {
      print('Error al obtener comercios: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _allMerchants = [];
    _filtered = List.from(_allMerchants);
    _searchCtrl.addListener(_onSearchChanged);
    _fetchMerchants();
    _pageController = PageController(initialPage: 0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAutoScroll();
    });

    _cargarUbicacionGuardada();
  }

  Future<void> _cargarUbicacionGuardada() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final savedLocation = snapshot.data()?['ubicacionEntrega'];

      if (savedLocation is Map && mounted) {
        final ubicacion = Ubicacion.fromJson(
          Map<String, dynamic>.from(savedLocation),
        );
        setState(() {
          _ubicacionSeleccionada = ubicacion;
        });
      }
    } catch (error) {
      debugPrint('Error al cargar ubicación guardada: $error');
    }
  }

  void _startAutoScroll() {
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted || !_pageController.hasClients) return;

      final nextPage = (_currentPage + 1) % _adImages.length;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );

      _startAutoScroll();
    });
  }

  void _onSearchChanged() {
    final q = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      if (q.isEmpty) {
        _filtered = List.from(_allMerchants);
      } else {
        _filtered = _allMerchants
            .where((m) => m.name.toLowerCase().contains(q))
            .toList();
      }
    });
  }

  Future<void> _abrirBuscadorDireccion() async {
    final resultado = await Navigator.push<Ubicacion>(
      context,
      MaterialPageRoute(
        builder: (context) => BuscarDireccionScreen(
          ubicacionInicial: _ubicacionSeleccionada,
          onDeliveryLocationChanged: (ubicacion) {
            if (!mounted) return;
            setState(() => _ubicacionSeleccionada = ubicacion);
          },
        ),
      ),
    );

    if (resultado != null) {
      setState(() {
        _ubicacionSeleccionada = resultado;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Dirección actualizada: ${resultado.direccion}',
            style: TextStyle(color: AppColors.darkGrey),
          ),
          backgroundColor: AppColors.accent,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Widget _buildAdCarousel() {
    return SizedBox(
      height: 180,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: _adImages.length,
            itemBuilder: (context, index) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(0),
                  child: Image.network(
                    _adImages[index],
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey[300],
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    },
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey[300],
                      child: const Icon(Icons.image, size: 64),
                    ),
                  ),
                ),
              );
            },
          ),
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _adImages.length,
                (index) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentPage == index ? 10 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _currentPage == index
                        ? AppColors.accent
                        : Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMerchantCard(Merchant m) {
    final isOpen = _isOpen(m);
    final openingTime = _getHoraApertura(m);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isOpen
              ? () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MerchantDetailScreen(
                        merchantId: m.id,
                        merchantName: m.name,
                        merchantHours: m.hours,
                        merchantImage: m.imageUrl,
                        merchantCalle: m.calle,
                        merchantColonia: m.colonia,
                        ubicacionEntrega: _ubicacionSeleccionada,
                      ),
                    ),
                  );
                }
              : null,
          borderRadius: BorderRadius.circular(16),
          child: Opacity(
            opacity: isOpen ? 1.0 : 0.6,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      // Imagen del comercio
                      Hero(
                        tag: 'merchant_${m.id}',
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  m.imageUrl,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                  errorBuilder: (c, e, s) => Container(
                                    width: 80,
                                    height: 80,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          AppColors.accent.withValues(
                                            alpha: 0.3,
                                          ),
                                          AppColors.accent.withValues(
                                            alpha: 0.1,
                                          ),
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.store,
                                      size: 40,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ),
                              ),
                              if (!isOpen)
                                Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.lock,
                                      color: Colors.white,
                                      size: 30,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Información del comercio
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Nombre del comercio
                            Text(
                              m.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF212121),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),

                            // Estado y Horario
                            if (!isOpen)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.schedule,
                                      size: 14,
                                      color: Colors.red,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Cerrado • Abre a las $openingTime',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.red,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 14,
                                      color: Colors.green,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Abierto • Cierra a las ${_getHoraCierre(m)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.green,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // Dirección
                            if (m.calle.isNotEmpty || m.colonia.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 14,
                                    color: Colors.grey[600],
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${m.calle}${m.calle.isNotEmpty && m.colonia.isNotEmpty ? ', ' : ''}${m.colonia}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Icono de flecha o candado
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isOpen
                              ? AppColors.darkGrey.withValues(alpha: 0.1)
                              : Colors.red.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isOpen ? Icons.arrow_forward_ios : Icons.lock,
                          size: 16,
                          color: isOpen ? AppColors.darkGrey : Colors.red,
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
    );
  }

  void _onQuantityChanged(String productId, int newQuantity) {
    // Callback vacío o implementa lógica si es necesario
  }

  void _mostrarInformacionUsuario() {
    final user = FirebaseAuth.instance.currentUser;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.darkGrey,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          child: Builder(
            builder: (context) {
              if (user == null) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.accent,
                        child: Icon(
                          Icons.person_outline,
                          size: 38,
                          color: AppColors.darkGrey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No hay usuario registrado',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Inicia sesión para consultar tu información.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                );
              }

              return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .get(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.accent,
                        ),
                      ),
                    );
                  }

                  final data = snapshot.data?.data();
                  final nombreFirestore = data?['nombreCompleto']
                      ?.toString()
                      .trim();
                  final nombre = nombreFirestore?.isNotEmpty == true
                      ? nombreFirestore!
                      : (user.displayName?.trim().isNotEmpty == true
                            ? user.displayName!.trim()
                            : 'Usuario');
                  final correoFirestore = data?['email']?.toString().trim();
                  final correo = correoFirestore?.isNotEmpty == true
                      ? correoFirestore!
                      : user.email?.trim();
                  final telefonoFirestore = data?['telefono']
                      ?.toString()
                      .trim();
                  final telefono = telefonoFirestore?.isNotEmpty == true
                      ? telefonoFirestore!
                      : user.phoneNumber?.trim();

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Información del usuario',
                          style: TextStyle(
                            color: AppColors.accent,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: AppColors.accent,
                          child: Text(
                            nombre.isNotEmpty ? nombre[0].toUpperCase() : 'U',
                            style: const TextStyle(
                              color: AppColors.darkGrey,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildUserInfoRow(
                          Icons.person_outline,
                          'Nombre',
                          nombre,
                        ),
                        if (correo != null && correo.isNotEmpty)
                          _buildUserInfoRow(
                            Icons.email_outlined,
                            'Correo',
                            correo,
                          ),
                        if (telefono != null && telefono.isNotEmpty)
                          _buildUserInfoRow(
                            Icons.phone_outlined,
                            'Teléfono',
                            telefono,
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildUserInfoRow(IconData icon, String label, String value) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final totalItems = cartProvider.items.values.fold<int>(
      0,
      (sum, item) => sum + (item.quantity),
    );

    // Trigger animación si totalItems cambió
    if (totalItems != _previousItemCount) {
      _previousItemCount = totalItems;
      if (totalItems > 0) {
        setState(() => _isAnimatingCart = true);
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            setState(() => _isAnimatingCart = false);
          }
        });
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DeliveryBackground(
        child: Column(
          children: [
            // Carrusel de publicidad
            _buildAdCarousel(),

            // Dirección (puedes cambiar para usar una dirección global si prefieres)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18.0,
                vertical: 10.0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 0),
                          child: Row(
                            children: [
                              const SizedBox(width: 35),
                              Text(
                                '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w400,
                                  color: Color.fromARGB(220, 255, 213, 0),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            InkWell(
                              onTap: _abrirBuscadorDireccion,
                              child: const Icon(
                                Icons.location_on,
                                color: Colors.red, // Icono ubicación
                              ),
                            ),
                            const SizedBox(width: 5),
                            Tooltip(
                              message: 'Cambiar dirección de entrega',
                              verticalOffset: 10,
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: Container(
                                  constraints: const BoxConstraints(
                                    maxWidth: 200,
                                  ),
                                  child: InkWell(
                                    onTap: _abrirBuscadorDireccion,
                                    child: Text(
                                      _ubicacionSeleccionada?.direccion ??
                                          'Selecciona tu ubicación',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.all(0),
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: InkWell(
                                onTap: _abrirBuscadorDireccion,
                                child: const Icon(
                                  Icons
                                      .keyboard_arrow_down, //Boton para cambiar dirección
                                  color: AppColors.darkGrey,
                                  size: 22,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Tooltip(
                              message: 'Información del usuario',
                              child: InkWell(
                                onTap: _mostrarInformacionUsuario,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.person,
                                    color: AppColors.darkGrey,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () {
                                final cartProvider = Provider.of<CartProvider>(
                                  context,
                                  listen: false,
                                );
                                if (cartProvider.items.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('El carrito está vacío'),
                                      backgroundColor: AppColors.darkGrey,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                  return;
                                }

                                final List<carrito_screen.CartItem> items =
                                    cartProvider.items.entries.map((entry) {
                                      final cartItem = entry.value;
                                      return carrito_screen.CartItem(
                                        id: cartItem.id,
                                        name: cartItem.name,
                                        price: cartItem.price,
                                        quantity: cartItem.quantity,
                                        imageUrl: cartItem.imageUrl,
                                        storeId: cartItem.storeId,
                                        storeName: cartItem.storeName,
                                        instructions: cartItem.instructions,
                                        cantidadDisponible:
                                            cartItem.cantidadDisponible,
                                      );
                                    }).toList();

                                print(
                                  '🛒 Abriendo carrito con ${items.length} items (header)',
                                );

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        carrito_screen.CarritoScreen(
                                          items: items,
                                          onQuantityChanged: _onQuantityChanged,
                                        ),
                                  ),
                                );
                              },
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.shopping_cart,
                                      color: AppColors.darkGrey,
                                      size: 26,
                                    ),
                                  ),
                                  if (totalItems > 0)
                                    Positioned(
                                      right: -6,
                                      top: -6,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.red,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        constraints: const BoxConstraints(
                                          minWidth: 25,
                                          minHeight: 20,
                                        ),
                                        child: AnimatedScale(
                                          scale: _isAnimatingCart ? 1.3 : 1.0,
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          curve: Curves.easeInOut,
                                          child: Text(
                                            '$totalItems',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Buscador
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 18.0,
                vertical: 20.0,
              ),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Buscar comercio por nombre',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            FocusScope.of(context).unfocus();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // Lista de comercios
            Expanded(
              child: _filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No se encontraron comercios',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 12),
                      itemCount: _filtered.length,
                      itemBuilder: (context, index) {
                        final m = _filtered[index];
                        return _buildMerchantCard(m);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
