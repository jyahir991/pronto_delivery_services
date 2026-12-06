import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart';
import 'package:pronto_delivery_services/services/location_storage_service.dart';
import 'carrito.dart';
import 'productos.dart';
import 'package:provider/provider.dart';
import 'package:pronto_delivery_services/models/cart_provider.dart'
    as cart_model;
import 'package:pronto_delivery_services/models/ubicacion.dart';
import 'dart:math';

class MerchantDetailScreen extends StatefulWidget {
  final String merchantId;
  final String merchantName;
  final String merchantHours;
  final String merchantImage;
  final String merchantCalle;
  final String merchantColonia;
  final Ubicacion? ubicacionEntrega;

  const MerchantDetailScreen({
    Key? key,
    required this.merchantId,
    required this.merchantName,
    required this.merchantHours,
    required this.merchantImage,
    required this.merchantCalle,
    required this.merchantColonia,
    this.ubicacionEntrega,
  }) : super(key: key);

  @override
  State<MerchantDetailScreen> createState() => _MerchantDetailScreenState();
}

class _MerchantDetailScreenState extends State<MerchantDetailScreen> {
  List<Product> _products = [];
  bool _isLoading = true;
  final Map<String, int> _selectedQuantities = {};
  bool _isAnimatingCart = false;
  int _previousItemCount = 0;
  GoogleMapController? _mapController;
  final LocationStorageService _locationStorageService =
      LocationStorageService();
  Ubicacion? _loadedDeliveryLocation;
  BitmapDescriptor? _customMarkerIcon;
  BitmapDescriptor? _deliveryMarkerIcon;
  Map<String, String> _horariosDetallados = {};
  bool _merchantIsOpen = true;

  // Mapping de días de la semana
  static const Map<int, String> _diasSemana = {
    1: 'LUNES',
    2: 'MARTES',
    3: 'MIÉRCOLES',
    4: 'JUEVES',
    5: 'VIERNES',
    6: 'SÁBADO',
    7: 'DOMINGO'
  };

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _loadDeliveryLocation();
    _loadCustomMarkerIcon();
    _loadDeliveryMarkerIcon();
    _loadHorarios();
    
    // Verificar si está abierto después de cargar horarios
    Future.delayed(Duration(milliseconds: 500), () {
      _checkAndShowClosedDialog();
    });
  }

  /// Carga el ícono personalizado del negocio
  Future<void> _loadCustomMarkerIcon() async {
    try {
      final icon = await BitmapDescriptor.fromAssetImage(
        const ImageConfiguration(size: Size(40, 40)),
        'assets/restaurante.png',
      );
      if (mounted) {
        setState(() {
          _customMarkerIcon = icon;
        });
      }
    } catch (e) {
      // Si hay error, usar el ícono por defecto
      debugPrint('Error al cargar ícono personalizado negocio: $e');
    }
  }

  /// Carga el ícono personalizado de entrega
  Future<void> _loadDeliveryMarkerIcon() async {
    try {
      final icon = await BitmapDescriptor.fromAssetImage(
        const ImageConfiguration(size: Size(40, 48)),
        'assets/entregafood.png',
      );
      if (mounted) {
        setState(() {
          _deliveryMarkerIcon = icon;
        });
      }
    } catch (e) {
      // Si hay error, usar el ícono amarillo por defecto
      debugPrint('Error al cargar ícono personalizado entrega: $e');
    }
  }

  /// Carga la ubicación de entrega guardada si no se proporcionó como parámetro
  Future<void> _loadDeliveryLocation() async {
    if (widget.ubicacionEntrega == null) {
      final savedLocation = await _locationStorageService.getDeliveryLocation();
      if (mounted && savedLocation != null) {
        setState(() {
          _loadedDeliveryLocation = savedLocation;
        });
      }
    }
  }

  /// Carga los horarios detallados del comercio desde Firestore
  Future<void> _loadHorarios() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('merchants')
          .doc(widget.merchantId)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        
        // Primero intentar cargar desde los campos directos (LUNES, MARTES, etc.)
        final diasSemana = ['LUNES', 'MARTES', 'MIÉRCOLES', 'JUEVES', 'VIERNES', 'SÁBADO', 'DOMINGO'];
        final Map<String, String> nuevosHorarios = {};
        
        for (final dia in diasSemana) {
          if (data.containsKey(dia) && data[dia] is String) {
            nuevosHorarios[dia] = data[dia];
          }
        }
        
        // Si no hay horarios en los campos directos, intentar cargar desde 'Horarios'
        if (nuevosHorarios.isEmpty && data.containsKey('Horarios')) {
          final horarios = data['Horarios'];
          if (horarios is Map<String, dynamic>) {
            for (final dia in diasSemana) {
              if (horarios.containsKey(dia)) {
                final valorDia = horarios[dia];
                if (valorDia is String) {
                  nuevosHorarios[dia] = valorDia;
                } else if (valorDia is Map<String, dynamic> && valorDia.containsKey('inicio') && valorDia.containsKey('fin')) {
                  // Si es un objeto con 'inicio' y 'fin'
                  nuevosHorarios[dia] = '${valorDia['inicio']} - ${valorDia['fin']}';
                } else if (valorDia != null) {
                  nuevosHorarios[dia] = valorDia.toString();
                }
              }
            }
          }
        }
        
        if (mounted) {
          setState(() {
            _horariosDetallados = nuevosHorarios;
            _merchantIsOpen = _isOpen();
          });
        }
      }
    } catch (e) {
      debugPrint('Error al cargar horarios: $e');
    }
  }

  /// Obtiene el día actual en español
  String _getDiaActual() {
    return _diasSemana[DateTime.now().weekday] ?? 'LUNES';
  }

  /// Parsea una hora en formato "HH:MM" a minutos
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

  /// Obtiene el rango de horario de hoy
  String _getHorarioHoy() {
    final diaActual = _getDiaActual();
    return _horariosDetallados[diaActual] ?? widget.merchantHours;
  }

  /// Verifica si el comercio está abierto según el horario de hoy
  bool _isOpen() {
    try {
      final now = DateTime.now();
      final horarioHoy = _getHorarioHoy();
      
      if (horarioHoy.isEmpty) return true;

      // Verificar si está explícitamente marcado como CERRADO
      if (horarioHoy.toUpperCase().contains('CERRADO')) {
        return false;
      }

      final partes = horarioHoy.split('-');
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
      debugPrint('Error al verificar si está abierto: $e');
      return true;
    }
  }

  /// Obtiene la hora de apertura de hoy
  String _getHoraApertura() {
    try {
      final horarioHoy = _getHorarioHoy();
      if (horarioHoy.isEmpty) return '---';
      
      final partes = horarioHoy.split('-');
      return partes.isNotEmpty ? partes[0].trim() : '---';
    } catch (e) {
      return '---';
    }
  }

  /// Obtiene el próximo día disponible cuando está marcado como CERRADO
  String _getNextAvailableDay() {
    final diaActual = DateTime.now().weekday; // 1=LUNES, 7=DOMINGO
    
    for (int i = 1; i <= 7; i++) {
      final proxDia = ((diaActual - 1 + i) % 7) + 1;
      final nombreDia = _diasSemana[proxDia] ?? 'LUNES';
      final horarioDia = _horariosDetallados[nombreDia] ?? '';
      
      if (horarioDia.isNotEmpty && !horarioDia.toUpperCase().contains('CERRADO')) {
        return '$nombreDia: ${horarioDia.split('-')[0].trim()}';
      }
    }
    
    return 'Próxima reapertura disponible';
  }

  /// Genera puntos para crear una curva suave entre dos ubicaciones
  List<LatLng> _getCurvedPolylinePoints(LatLng start, LatLng end) {
    // Retornar los dos puntos para una línea recta
    return [start, end];
  }

  /// Muestra un diálogo si el comercio está cerrado
  void _checkAndShowClosedDialog() {
    if (!_merchantIsOpen && mounted) {
      final horarioHoy = _getHorarioHoy();
      final esCerradoCompleto = horarioHoy.toUpperCase().contains('CERRADO');
      
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 64,
                  color: Colors.red,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Comercio Cerrado',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF212121),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  esCerradoCompleto
                      ? 'Este comercio está cerrado hoy'
                      : 'Este comercio está cerrado en este momento.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  esCerradoCompleto
                      ? _getNextAvailableDay()
                      : 'Reabre a las ${_getHoraApertura()}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Volver',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGrey,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  Future<void> _loadProducts() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('productos')
          .doc(widget.merchantId)
          .get();

      if (!doc.exists || doc.data() == null) {
        setState(() {
          _products = [];
          _isLoading = false;
        });
        return;
      }

      final data = doc.data()!;
      final List<Product> products = [];

      data.forEach((prodId, prodValue) {
        if (prodValue is Map<String, dynamic>) {
          final nombre = prodValue['nombre']?.toString() ?? prodId;
          final cantidad = prodValue['cantidad'] != null
              ? int.tryParse(prodValue['cantidad']?.toString() ?? '')
              : null;
          final precio =
              double.tryParse(prodValue['precio']?.toString() ?? '') ?? 0.0;
          final imageUrl = prodValue['imageUrl']?.toString() ?? '';

          products.add(
            Product(
              id: prodId,
              name: nombre,
              cantidad: cantidad,
              precio: precio,
              imageUrl: imageUrl,
            ),
          );
        }
      });

      final Map<String, int> initialSelected = {};
      for (final p in products) {
        initialSelected[p.id] = 1;
      }

      setState(() {
        _products = products;
        _isLoading = false;
        _selectedQuantities
          ..clear()
          ..addAll(initialSelected);
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  void _openCart() async {
    final cartProvider = Provider.of<cart_model.CartProvider>(
      context,
      listen: false,
    );

    for (var entry in cartProvider.items.entries) {
      final productId = entry.key;
      if (_products.any((p) => p.id == productId)) {
        cartProvider.updateStoreInfo(
          productId,
          widget.merchantId,
          widget.merchantName,
        );
      }
    }

    final itemsForScreen = cartProvider.items.values.map((it) {
      return CartItem(
        id: it.id,
        name: it.name,
        price: it.price,
        quantity: it.quantity,
        imageUrl: it.imageUrl,
        storeId: it.storeId,
        storeName: it.storeName,
        instructions: it.instructions,
      );
    }).toList();

    await Navigator.push<Map<String, int>>(
      context,
      MaterialPageRoute(
        builder: (context) => CarritoScreen(
          items: itemsForScreen,
          onQuantityChanged: (id, newQty) {},
        ),
      ),
    );
  }

  void _onProductsUpdated(List<Product> products, Map<String, int> quantities) {
    setState(() {
      _products = products;
      _selectedQuantities.clear();
      _selectedQuantities.addAll(quantities);
    });
  }

  void _showMerchantInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: FutureBuilder<LatLng?>(
          future: _obtenerUbicacionDelComercio(),
          builder: (context, snapshot) {
            final ubicacionComercio =
                snapshot.data ?? const LatLng(19.4326, -99.1332);
            // Usar la ubicación del parámetro o la cargada del almacenamiento
            final ubicacionEntrega =
                widget.ubicacionEntrega ?? _loadedDeliveryLocation;

            // Calcular distancia si existe ubicación de entrega
            String distanciaText = '';
            double costoEnvio = 0.0;
            if (ubicacionEntrega != null) {
              final distancia = _calcularDistancia(
                ubicacionComercio,
                LatLng(ubicacionEntrega.latitud, ubicacionEntrega.longitud),
              );
              // Aplicar multiplicador 1.50 para aproximar la ruta real por calles
              final distanciaReal = distancia * 1.5;
              costoEnvio = distanciaReal * 6;  // Ejemplo: $10 por km
              distanciaText = ' ${distanciaReal.toStringAsFixed(2)} km';
            }

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header + Información del comercio (sin separación)
                  Container(
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header con nombre
                        Container(
                          clipBehavior: Clip.hardEdge,
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(16),
                              topRight: Radius.circular(16),
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [AppColors.darkGrey, AppColors.darkGrey],
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.merchantName,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                      Text(
                                        '${widget.merchantCalle}, ${widget.merchantColonia}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white70,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => Navigator.pop(context),
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      color: AppColors.darkGrey,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Información del comercio
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.darkGrey.withOpacity(0.9),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.transparent],
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Horario
                                Row(
                                  children: [
                                    // Container(
                                    //   padding: const EdgeInsets.all(8),
                                    //   decoration: BoxDecoration(
                                    //     color: AppColors.accent,
                                    //     borderRadius: BorderRadius.circular(8),
                                    //   ),
                                    //   child: const Icon(
                                    //     Icons.access_time,
                                    //     color: AppColors.darkGrey,
                                    //     size: 20,
                                    //   ),
                                    // ),
                                    // const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // const Text(
                                        //   'Horario',
                                        //   style: TextStyle(
                                        //     fontSize: 12,
                                        //     color: Colors.blueGrey,
                                        //     fontWeight: FontWeight.w500,
                                        //   ),
                                        // ),
                                        // Text(
                                        //   _getHorarioHoy(),
                                        //   style: const TextStyle(
                                        //     fontSize: 14,
                                        //     fontWeight: FontWeight.w600,
                                        //     color: AppColors.darkGrey,
                                        //   ),
                                        // ),
                                      ],
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.route,
                                        color: AppColors.darkGrey,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          ' Distancia',
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.blueGrey,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          distanciaText != '' ? distanciaText : 'No disponible',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.darkGrey,
                                          ),
                                        ),
                                      ],
                                    ),
                                   const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.accent,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.local_shipping_outlined,
                                        color: AppColors.darkGrey,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          ' Costo de envío',
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.blueGrey,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          ' \$${costoEnvio.toStringAsFixed(2)} MXN', // COSTO DE ENVIO
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.darkGrey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Mapa
                  Container(
                    height: 250,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.hardEdge,
                    child: snapshot.connectionState == ConnectionState.waiting
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.accent,
                            ),
                          )
                        : GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: ubicacionComercio,
                              zoom: 15,
                            ),
                            onMapCreated: (controller) {
                              _mapController = controller;
                              // Ajustar zoom si existe ubicación de entrega
                              if (ubicacionEntrega != null) {
                                Future.delayed(
                                  const Duration(milliseconds: 500),
                                  () {
                                    _ajustarZoomMapa(
                                      ubicacionComercio,
                                      LatLng(
                                        ubicacionEntrega.latitud,
                                        ubicacionEntrega.longitud,
                                      ),
                                    );
                                  },
                                );
                              }
                            },
                            markers: {
                              Marker(
                                markerId: const MarkerId('merchant'),
                                position: ubicacionComercio,
                                icon: _customMarkerIcon ??
                                    BitmapDescriptor.defaultMarker,
                              ),
                              if (ubicacionEntrega != null)
                                Marker(
                                  markerId: const MarkerId('delivery'),
                                  position: LatLng(
                                    ubicacionEntrega.latitud,
                                    ubicacionEntrega.longitud,
                                  ),
                                  icon: _deliveryMarkerIcon ??
                                      BitmapDescriptor.defaultMarkerWithHue(
                                        BitmapDescriptor.hueYellow,
                                      ),
                                ),
                            },
                            polylines: ubicacionEntrega != null
                                ? {
                                    Polyline(
                                      polylineId: const PolylineId('route'),
                                      points: _getCurvedPolylinePoints(
                                        ubicacionComercio,
                                        LatLng(
                                          ubicacionEntrega.latitud,
                                          ubicacionEntrega.longitud,
                                        ),
                                      ),
                                      color: Colors.green,
                                      width: 3,
                                      geodesic: true,
                                    ),
                                  }
                                : {},
                            zoomControlsEnabled: false,
                            mapToolbarEnabled: false,
                            compassEnabled: false,
                          ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<LatLng?> _obtenerUbicacionDelComercio() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('merchants')
          .doc(widget.merchantId)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final ubicacionString = data['ubicacion']?.toString() ?? '';

        if (ubicacionString.isNotEmpty) {
          final parts = ubicacionString.split(',');
          if (parts.length == 2) {
            final latitud = double.tryParse(parts[0].trim());
            final longitud = double.tryParse(parts[1].trim());

            if (latitud != null && longitud != null) {
              return LatLng(latitud, longitud);
            }
          }
        }
      }
    } catch (e) {}

    return null;
  }

  // Calcular distancia entre dos puntos usando Haversine
  double _calcularDistancia(LatLng origen, LatLng destino) {
    const double R = 6371; // Radio de la Tierra en km

    final double lat1 = origen.latitude * (3.141592653589793 / 180);
    final double lat2 = destino.latitude * (3.141592653589793 / 180);
    final double deltaLat =
        (destino.latitude - origen.latitude) * (3.141592653589793 / 180);
    final double deltaLng =
        (destino.longitude - origen.longitude) * (3.141592653589793 / 180);

    final double a =
        (sin(deltaLat / 2) * sin(deltaLat / 2)) +
        cos(lat1) * cos(lat2) * (sin(deltaLng / 2) * sin(deltaLng / 2));
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return R * c;
  }

  // Ajustar zoom del mapa para mostrar ambos marcadores
  void _ajustarZoomMapa(LatLng ubicacionComercio, LatLng ubicacionEntrega) {
    if (_mapController == null) return;

    // Calcular los límites entre los dos puntos
    final double minLat = ubicacionComercio.latitude < ubicacionEntrega.latitude
        ? ubicacionComercio.latitude
        : ubicacionEntrega.latitude;
    final double maxLat = ubicacionComercio.latitude > ubicacionEntrega.latitude
        ? ubicacionComercio.latitude
        : ubicacionEntrega.latitude;
    final double minLng =
        ubicacionComercio.longitude < ubicacionEntrega.longitude
        ? ubicacionComercio.longitude
        : ubicacionEntrega.longitude;
    final double maxLng =
        ubicacionComercio.longitude > ubicacionEntrega.longitude
        ? ubicacionComercio.longitude
        : ubicacionEntrega.longitude;

    // Crear bounds
    final LatLngBounds bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );

    // Animar cámara para mostrar ambos puntos con mínimo padding (máximo zoom)
    _mapController!.animateCamera(
      CameraUpdate.newLatLngBounds(
        bounds,
        30,
      ), // 30 es el padding mínimo para máximo zoom
    );
  }


  /// Muestra un diálogo con los horarios detallados del comercio
  void _showHorariosDialog() {
    final diasOrdenados = [
      'LUNES',
      'MARTES',
      'MIÉRCOLES',
      'JUEVES',
      'VIERNES',
      'SÁBADO',
      'DOMINGO'
    ];

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.darkGrey,
                      AppColors.darkGrey,
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.access_time, color: AppColors.accent, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.merchantName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.accent,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Text(
                            'Horarios de atención',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.close,
                          color: AppColors.darkGrey,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Lista de horarios
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: diasOrdenados.map((dia) {
                    final horario =
                        _horariosDetallados[dia] ?? 'No disponible';
                    final esCerrado = horario.toUpperCase().contains('CERRADO');

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: Colors.grey[300]!,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              dia,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                            Text(
                              horario,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: esCerrado
                                    ? Colors.redAccent
                                    : AppColors.darkGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<cart_model.CartProvider>(context);
    final totalItems = cartProvider.totalQuantity;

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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.darkGrey,
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
              )
            : Column(
                children: [
                  // ✅ Header con imagen del comercio (similar al carrusel)
                  Stack(
                    fit: StackFit.passthrough,
                    children: [
                      // Imagen del comercio
                      widget.merchantImage.isNotEmpty
                          ? Image.network(
                              widget.merchantImage,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: 250,
                              errorBuilder: (_, __, ___) => Container(
                                height: 250,
                                color: Colors.grey[300],
                                child: const Icon(
                                  Icons.store,
                                  size: 80,
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          : Container(
                              height: 250,
                              color: Colors.grey[300],
                              child: const Icon(
                                Icons.store,
                                size: 80,
                                color: Colors.grey,
                              ),
                            ),

                      // Overlay oscuro sutil
                      Container(
                        height: 250,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.darkGrey.withOpacity(0.2),
                              AppColors.darkGrey.withOpacity(0.7),
                            ],
                          ),
                        ),
                      ),

                      // Botones flotantes
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              // Botón back
                              InkWell(
                                onTap: () => Navigator.of(context).pop(),
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(
                                      alpha: .9,
                                    ), // ← mismo color que carrito de menú
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.arrow_back,
                                    color:
                                        AppColors.darkGrey, // ← ícono en accent
                                    size: 26,
                                  ),
                                ),
                              ),
                              Spacer(),
                              // Botón info
                              Tooltip(
                                message: 'Información del comercio',
                                child: InkWell(
                                  onTap: _showMerchantInfoDialog,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent.withValues(
                                        alpha: .9,
                                      ), // ← mismo color que carrito de menú
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      FontAwesomeIcons.mapPin,
                                      color: AppColors
                                          .darkGrey, // ← ícono en accent
                                      size: 26,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              // Botón carrito
                              InkWell(
                                onTap: () {
                                  final cartProvider =
                                      Provider.of<cart_model.CartProvider>(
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
                                  _openCart();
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
                                      child: Icon(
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
                        ),
                      ),

                      // Info del comercio en la parte inferior de la imagen
                      Positioned(
                        bottom: -2,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.only(
                            left: 16,
                            right: 16,
                            bottom: 16,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                AppColors.darkGrey.withOpacity(0.6),
                              ],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.merchantName,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.yellow,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.merchantCalle,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                widget.merchantColonia,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: _showHorariosDialog,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.access_time,
                                      color: Colors.greenAccent,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _getHorarioHoy(),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Colors.greenAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  // ✅ Lista de productos
                  Expanded(
                    child: ProductosScreen(
                      products: _products,
                      selectedQuantities: _selectedQuantities,
                      onProductsUpdated: _onProductsUpdated,
                      merchantId: widget.merchantId,
                      merchantName: widget.merchantName,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
