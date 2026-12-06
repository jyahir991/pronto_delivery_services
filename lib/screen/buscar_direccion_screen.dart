import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pronto_delivery_services/config/google_maps_config.dart';
import 'package:pronto_delivery_services/models/ubicacion.dart';
import 'package:pronto_delivery_services/services/google_maps_service.dart';
import 'package:pronto_delivery_services/services/location_storage_service.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart';

class _MaxUbicacionesReachedException implements Exception {
  const _MaxUbicacionesReachedException();
}

class _AliasLocationDialog extends StatefulWidget {
  const _AliasLocationDialog();

  @override
  State<_AliasLocationDialog> createState() => _AliasLocationDialogState();
}

class _AliasLocationDialogState extends State<_AliasLocationDialog> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _formKey = GlobalKey<FormState>();
  bool _isClosing = false;

  void _close(String? result) {
    if (_isClosing) return;
    _isClosing = true;
    FocusScope.of(context).unfocus();
    _focusNode.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.darkGrey,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text(
        'Guardar ubicación',
        style: TextStyle(
          color: AppColors.accent,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          focusNode: _focusNode,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(color: Colors.white),
          cursorColor: AppColors.accent,
          decoration: InputDecoration(
            labelText: 'Alias',
            labelStyle: const TextStyle(color: AppColors.accent),
            hintText: 'Ej. Casa de mamá',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
            counterStyle: const TextStyle(color: Colors.white70),
            errorStyle: const TextStyle(color: Colors.redAccent),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: Colors.white.withValues(alpha: 0.4),
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: const BorderSide(color: AppColors.accent),
              borderRadius: BorderRadius.circular(10),
            ),
            errorBorder: OutlineInputBorder(
              borderSide: const BorderSide(color: Colors.redAccent),
              borderRadius: BorderRadius.circular(10),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderSide: const BorderSide(color: Colors.redAccent),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          validator: (value) => value == null || value.trim().isEmpty
              ? 'Escribe un alias para la ubicación'
              : null,
          onFieldSubmitted: (_) {
            if (_formKey.currentState!.validate()) {
              _close(_controller.text.trim());
            }
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _close(null),
          style: TextButton.styleFrom(foregroundColor: AppColors.accent),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              _close(_controller.text.trim());
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.darkGrey,
          ),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class BuscarDireccionScreen extends StatefulWidget {
  final Ubicacion? ubicacionInicial;
  final ValueChanged<Ubicacion>? onDeliveryLocationChanged;

  const BuscarDireccionScreen({
    Key? key,
    this.ubicacionInicial,
    this.onDeliveryLocationChanged,
  }) : super(key: key);

  @override
  State<BuscarDireccionScreen> createState() => _BuscarDireccionScreenState();
}

class _BuscarDireccionScreenState extends State<BuscarDireccionScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _savedLocationsScrollController = ScrollController();
  final GoogleMapsService _mapsService = GoogleMapsService();
  final LocationStorageService _locationStorageService =
      LocationStorageService();

  GoogleMapController? _mapController;
  List<Ubicacion> _resultados = [];
  List<Ubicacion> _ubicacionesGuardadas = [];
  bool _buscando = false;
  bool _isSavingLocation = false;
  bool _isInteractingWithSavedLocations = false;
  bool _isDraggingSavedLocations = false;
  double? _savedLocationsDragStartX;
  double? _savedLocationsDragStartY;
  double? _savedLocationsDragStartOffset;
  String _currentMapStyle = GoogleMapsConfig.mapStyleNormal;

  // Posición por defecto (Ciudad de México) mientras se obtiene la ubicación actual
  LatLng? _initialPosition;

  // Nueva variable para trackear la posición del centro del mapa
  LatLng? _currentMapCenter;
  Ubicacion? _ubicacionActual;
  Ubicacion? _ubicacionEntregaActual;

  bool _isLoadingLocation = true;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _ubicacionEntregaActual = widget.ubicacionInicial;
    _inicializarUbicacion();
    _cargarUbicacionesGuardadas();
  }

  Future<void> _cargarUbicacionesGuardadas() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = snapshot.data();
      final saved = data?['ubicacionesGuardadas'];
      final locations = <Ubicacion>[];

      if (saved is List) {
        for (final item in saved) {
          if (item is Map) {
            locations.add(Ubicacion.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }

      if (saved is! List && data?['ubicacionEntrega'] is Map) {
        locations.add(
          Ubicacion.fromJson(
            Map<String, dynamic>.from(data!['ubicacionEntrega'] as Map),
          ),
        );
      }

      final savedDeliveryLocation = data?['ubicacionEntrega'];
      final deliveryLocation = savedDeliveryLocation is Map
          ? Ubicacion.fromJson(Map<String, dynamic>.from(savedDeliveryLocation))
          : widget.ubicacionInicial;

      if (mounted) {
        setState(() {
          _ubicacionEntregaActual = deliveryLocation;
          _ubicacionesGuardadas = _ordenarUbicacionesGuardadas(
            locations,
            deliveryLocation,
          );
        });
      }
    } catch (error) {
      debugPrint('Error al cargar ubicaciones guardadas: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudieron cargar las ubicaciones guardadas'),
          ),
        );
      }
    }
  }

  Future<void> _inicializarUbicacion() async {
    final ubicacionGuardada = widget.ubicacionInicial;
    if (ubicacionGuardada != null) {
      final position = LatLng(
        ubicacionGuardada.latitud,
        ubicacionGuardada.longitud,
      );
      setState(() {
        _initialPosition = position;
        _currentMapCenter = position;
        _ubicacionActual = ubicacionGuardada;
        _searchController.text = ubicacionGuardada.direccion;
        _isLoadingLocation = false;
      });
      return;
    }

    // Primero intentar obtener la ubicación actual
    final position = await _mapsService.obtenerUbicacionActual();

    if (position != null && mounted) {
      final currentPosition = LatLng(position.latitude, position.longitude);

      setState(() {
        _initialPosition = currentPosition;
        _currentMapCenter = currentPosition;
        _isLoadingLocation = false;
      });

      // Mover la cámara a la ubicación actual
      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: currentPosition, zoom: 16),
        ),
      );

      // Obtener la dirección de la ubicación actual
      final ubicacion = await _mapsService.obtenerDireccionDesdeCoordenadas(
        position.latitude,
        position.longitude,
      );

      if (ubicacion != null &&
          mounted &&
          _currentMapCenter != null &&
          _coordenadasCoinciden(ubicacion, _currentMapCenter!)) {
        setState(() {
          _ubicacionActual = ubicacion;
          _searchController.text = ubicacion.direccion;
        });
      }
    } else {
      // Si no se puede obtener la ubicación, usar la posición por defecto
      setState(() {
        _currentMapCenter = _initialPosition;
        _isLoadingLocation = false;
      });
    }
  }

  Future<void> _obtenerUbicacionActual() async {
    final position = await _mapsService.obtenerUbicacionActual();

    if (position != null && mounted) {
      final newPosition = LatLng(position.latitude, position.longitude);

      setState(() {
        _currentMapCenter = newPosition;
        _ubicacionActual = null;
      });

      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: newPosition, zoom: 16),
        ),
      );

      // Obtener dirección de la nueva posición
      final ubicacion = await _mapsService.obtenerDireccionDesdeCoordenadas(
        position.latitude,
        position.longitude,
      );

      if (ubicacion != null &&
          mounted &&
          _currentMapCenter != null &&
          _coordenadasCoinciden(ubicacion, _currentMapCenter!)) {
        setState(() {
          _ubicacionActual = ubicacion;
          _searchController.text = ubicacion.direccion;
        });
      }
    }
  }

  Future<void> _buscarDirecciones(String query) async {
    setState(() {
      _buscando = true;
    });

    final resultados = await _mapsService.buscarDirecciones(
      query,
      latitud: _currentMapCenter?.latitude,
      longitud: _currentMapCenter?.longitude,
    );

    if (mounted) {
      setState(() {
        _resultados = resultados;
        _buscando = false;
      });
    }
  }

  // Remover método _agregarMarcador ya que no lo usaremos

  void _seleccionarUbicacion(Ubicacion ubicacion) {
    setState(() {
      _searchController.text = ubicacion.direccion;
      _resultados = [];
      _currentMapCenter = LatLng(ubicacion.latitud, ubicacion.longitud);
      _ubicacionActual = ubicacion;
    });

    final position = LatLng(ubicacion.latitud, ubicacion.longitud);

    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: position, zoom: 20),
      ),
    );
  }

  bool _coordenadasCoinciden(Ubicacion ubicacion, LatLng position) {
    return (ubicacion.latitud - position.latitude).abs() < 0.00001 &&
        (ubicacion.longitud - position.longitude).abs() < 0.00001;
  }

  bool _esMismaUbicacion(Ubicacion first, Ubicacion second) {
    return _coordenadasCoinciden(
      first,
      LatLng(second.latitud, second.longitud),
    );
  }

  List<Ubicacion> _ordenarUbicacionesGuardadas(
    List<Ubicacion> ubicaciones,
    Ubicacion? ubicacionActiva,
  ) {
    final orderedLocations = List<Ubicacion>.of(ubicaciones);
    if (ubicacionActiva == null) return orderedLocations;

    final activeIndex = orderedLocations.indexWhere(
      (ubicacion) => _esMismaUbicacion(ubicacion, ubicacionActiva),
    );
    if (activeIndex > 0) {
      final activeLocation = orderedLocations.removeAt(activeIndex);
      orderedLocations.insert(0, activeLocation);
    }

    return orderedLocations;
  }

  Future<bool> _confirmarEliminacionUbicacion(Ubicacion ubicacion) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: AppColors.darkGrey,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Eliminar ubicación',
              style: TextStyle(
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            content: Text(
              '¿Quieres eliminar "${ubicacion.alias ?? 'Ubicación guardada'}"?',
              style: const TextStyle(color: Colors.white),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _eliminarUbicacion(Ubicacion ubicacion) async {
    final confirmar = await _confirmarEliminacionUbicacion(ubicacion);
    if (!confirmar || !mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userDocument = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);

    try {
      await FirebaseFirestore.instance.runTransaction<void>((
        transaction,
      ) async {
        final snapshot = await transaction.get(userDocument);
        final data = snapshot.data();
        final saved = data?['ubicacionesGuardadas'];
        final locations = <Map<String, dynamic>>[];

        if (saved is List) {
          for (final item in saved) {
            if (item is Map) {
              locations.add(Map<String, dynamic>.from(item));
            }
          }
        } else if (data?['ubicacionEntrega'] is Map) {
          final legacyLocation = Map<String, dynamic>.from(
            data!['ubicacionEntrega'] as Map,
          );
          legacyLocation.putIfAbsent('alias', () => 'Ubicación guardada');
          locations.add(legacyLocation);
        }

        locations.removeWhere((savedLocation) {
          final latitude = savedLocation['latitud'];
          final longitude = savedLocation['longitud'];
          return latitude is num &&
              longitude is num &&
              _coordenadasCoinciden(
                ubicacion,
                LatLng(latitude.toDouble(), longitude.toDouble()),
              );
        });

        transaction.set(userDocument, {
          'ubicacionesGuardadas': locations,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      if (mounted) {
        setState(() {
          _ubicacionesGuardadas.removeWhere(
            (saved) => _esMismaUbicacion(saved, ubicacion),
          );
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ubicación eliminada')));
      }
    } catch (error) {
      debugPrint('Error al eliminar ubicación guardada: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo eliminar la ubicación'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onSavedLocationsPointerDown(PointerDownEvent event) {
    _savedLocationsDragStartX = event.position.dx;
    _savedLocationsDragStartY = event.position.dy;
    _savedLocationsDragStartOffset = _savedLocationsScrollController.hasClients
        ? _savedLocationsScrollController.offset
        : 0;
    _isDraggingSavedLocations = false;
    if (!_isInteractingWithSavedLocations) {
      setState(() => _isInteractingWithSavedLocations = true);
    }
  }

  void _onSavedLocationsPointerMove(PointerMoveEvent event) {
    final startX = _savedLocationsDragStartX;
    final startY = _savedLocationsDragStartY;
    final startOffset = _savedLocationsDragStartOffset;
    if (startX == null || startY == null || startOffset == null) return;

    final deltaX = event.position.dx - startX;
    final deltaY = event.position.dy - startY;
    if (!_isDraggingSavedLocations &&
        deltaX.abs() > 8 &&
        deltaX.abs() > deltaY.abs()) {
      _isDraggingSavedLocations = true;
    }

    if (_isDraggingSavedLocations &&
        _savedLocationsScrollController.hasClients) {
      final position = _savedLocationsScrollController.position;
      final targetOffset = (startOffset - deltaX)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble();
      _savedLocationsScrollController.jumpTo(targetOffset);
    }
  }

  void _onSavedLocationsPointerEnd(PointerEvent event) {
    _savedLocationsDragStartX = null;
    _savedLocationsDragStartY = null;
    _savedLocationsDragStartOffset = null;
    _isDraggingSavedLocations = false;
    if (_isInteractingWithSavedLocations && mounted) {
      setState(() => _isInteractingWithSavedLocations = false);
    }
  }

  Future<String?> _pedirAlias() async {
    return showDialog<String>(
      context: context,
      builder: (_) => const _AliasLocationDialog(),
    );
  }

  Future<void> _seleccionarUbicacionGuardada(Ubicacion ubicacion) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'ubicacionEntrega': ubicacion.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await _locationStorageService.saveDeliveryLocation(ubicacion);

      if (mounted) {
        Navigator.of(context).pop(ubicacion);
      }
    } catch (error) {
      debugPrint('Error al seleccionar ubicación guardada: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo seleccionar la ubicación guardada'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmarUbicacion() async {
    if (_currentMapCenter == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor selecciona una ubicación en el mapa'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inicia sesión para guardar tu ubicación'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final alias = await _pedirAlias();
    if (alias == null || !mounted) return;

    setState(() => _isSavingLocation = true);
    try {
      final targetPosition = _currentMapCenter!;
      var ubicacion = _ubicacionActual;
      if (ubicacion == null ||
          !_coordenadasCoinciden(ubicacion, targetPosition)) {
        ubicacion = await _mapsService.obtenerDireccionDesdeCoordenadas(
          targetPosition.latitude,
          targetPosition.longitude,
        );
      }

      if (ubicacion == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo obtener la dirección'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final ubicacionConAlias = ubicacion.copyWith(alias: alias);
      final userDocument = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      await FirebaseFirestore.instance.runTransaction<void>((
        transaction,
      ) async {
        final snapshot = await transaction.get(userDocument);
        final data = snapshot.data();
        final rawLocations = data?['ubicacionesGuardadas'];
        final locations = <Map<String, dynamic>>[];

        if (rawLocations is List) {
          for (final item in rawLocations) {
            if (item is Map) {
              locations.add(Map<String, dynamic>.from(item));
            }
          }
        }

        if (rawLocations is! List && data?['ubicacionEntrega'] is Map) {
          final previousLocation = Map<String, dynamic>.from(
            data!['ubicacionEntrega'] as Map,
          );
          previousLocation.putIfAbsent('alias', () => 'Ubicación guardada');
          locations.add(previousLocation);
        }

        final duplicateIndex = locations.indexWhere((saved) {
          final latitude = saved['latitud'];
          final longitude = saved['longitud'];
          return latitude is num &&
              longitude is num &&
              (latitude.toDouble() - ubicacionConAlias.latitud).abs() <
                  0.00001 &&
              (longitude.toDouble() - ubicacionConAlias.longitud).abs() <
                  0.00001;
        });

        if (duplicateIndex >= 0) {
          locations[duplicateIndex] = ubicacionConAlias.toJson();
        } else {
          if (locations.length >= 5) {
            throw const _MaxUbicacionesReachedException();
          }
          locations.add(ubicacionConAlias.toJson());
        }

        transaction.set(userDocument, {
          'ubicacionesGuardadas': locations,
          'ubicacionEntrega': ubicacionConAlias.toJson(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      await _locationStorageService.saveDeliveryLocation(ubicacionConAlias);

      if (mounted) {
        final existingIndex = _ubicacionesGuardadas.indexWhere(
          (saved) => _esMismaUbicacion(saved, ubicacionConAlias),
        );
        setState(() {
          final updatedLocations = List<Ubicacion>.of(_ubicacionesGuardadas);
          if (existingIndex >= 0) {
            updatedLocations[existingIndex] = ubicacionConAlias;
          } else {
            updatedLocations.add(ubicacionConAlias);
          }
          _ubicacionEntregaActual = ubicacionConAlias;
          _ubicacionesGuardadas = _ordenarUbicacionesGuardadas(
            updatedLocations,
            ubicacionConAlias,
          );
          _ubicacionActual = ubicacionConAlias;
        });
        widget.onDeliveryLocationChanged?.call(ubicacionConAlias);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dirección guardada y seleccionada')),
        );
      }
    } on _MaxUbicacionesReachedException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Solo puedes guardar hasta 5 ubicaciones'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (error) {
      debugPrint('Error al guardar ubicación en Firestore: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar la ubicación. Inténtalo de nuevo.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingLocation = false);
      }
    }
  }

  // Remover método _onMapTap ya que deshabilitamos el tap

  @override
  void dispose() {
    _disposed = true;
    _searchController.dispose();
    _savedLocationsScrollController.dispose();
    _mapController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Si está cargando la ubicación, mostrar solo la pantalla de carga
    if (_isLoadingLocation) {
      return Scaffold(
        body: Container(
          color: Colors.white,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: AppColors.accent),
                SizedBox(height: 16),
                Text(
                  'Obteniendo tu ubicación...',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.darkGrey,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          // Mapa
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _initialPosition ?? const LatLng(19.4326, -99.1332),
              zoom: 18,
            ),
            scrollGesturesEnabled: !_isInteractingWithSavedLocations,
            onMapCreated: (controller) {
              _mapController = controller;
              _mapController?.setMapStyle(_currentMapStyle);

              // Si ya tenemos la ubicación actual, mover la cámara
              if (_currentMapCenter != null &&
                  _currentMapCenter != _initialPosition) {
                controller.animateCamera(
                  CameraUpdate.newCameraPosition(
                    CameraPosition(target: _currentMapCenter!, zoom: 20),
                  ),
                );
              }
            },
            onCameraMove: (CameraPosition position) {
              _currentMapCenter = position.target;
              final ubicacionActual = _ubicacionActual;
              if (ubicacionActual != null &&
                  !_coordenadasCoinciden(ubicacionActual, position.target)) {
                _ubicacionActual = null;
              }
            },
            onCameraIdle: () async {
              if (_currentMapCenter != null && !_disposed) {
                final target = _currentMapCenter!;
                final ubicacion = await _mapsService
                    .obtenerDireccionDesdeCoordenadas(
                      target.latitude,
                      target.longitude,
                    );

                if (ubicacion != null &&
                    mounted &&
                    !_disposed &&
                    _currentMapCenter != null &&
                    _coordenadasCoinciden(ubicacion, _currentMapCenter!)) {
                  setState(() {
                    _ubicacionActual = ubicacion;
                    _searchController.text = ubicacion.direccion;
                  });
                }
              }
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            indoorViewEnabled: false,
            trafficEnabled: false,
          ),

          // Pin fijo en el centro
          Center(
            child: Image.asset(
              'assets/marker_icon.png',
              width: 80,
              height: 80,
              fit: BoxFit.contain,
            ),
          ),

          // Contenedor de búsqueda
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            child: AbsorbPointer(
              absorbing: false,
              child: Column(
                children: [
                  // Botón back + Campo de búsqueda
                  Row(
                    children: [
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: .2),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back,
                            color: AppColors.darkGrey,
                            size: 26,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: .2),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Buscar dirección...',
                              hintStyle: TextStyle(color: Colors.grey[400]),
                              prefixIcon: const Icon(
                                Icons.search,
                                color: AppColors.darkGrey,
                              ),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        setState(() {
                                          _searchController.clear();
                                          _resultados = [];
                                        });
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                            onChanged: (value) {
                              setState(() {
                                if (value.length > 2) {
                                  _buscarDirecciones(value);
                                } else {
                                  _resultados = [];
                                }
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Lista de resultados
                  if (_resultados.isNotEmpty ||
                      (_buscando && _resultados.isEmpty))
                    GestureDetector(
                      onTap: () {},
                      child: Container(
                        margin: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .2),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        constraints: const BoxConstraints(maxHeight: 300),
                        child: _buscando && _resultados.isEmpty
                            ? const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(16.0),
                                  child: CircularProgressIndicator(
                                    color: AppColors.accent,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(8),
                                itemCount: _resultados.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final resultado = _resultados[index];
                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    leading: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppColors.background.withValues(
                                          alpha: .9,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.location_on,
                                        color: AppColors.darkGrey,
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      resultado.direccion,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    onTap: () =>
                                        _seleccionarUbicacion(resultado),
                                  );
                                },
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_ubicacionesGuardadas.isNotEmpty)
                  SizedBox(
                    height: 154,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: .2),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.bookmark,
                                  color: AppColors.darkGrey,
                                  size: 17,
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'Ubicaciones guardadas',
                                  style: TextStyle(
                                    color: AppColors.darkGrey,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${_ubicacionesGuardadas.length}/5',
                                    style: const TextStyle(
                                      color: AppColors.darkGrey,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: _onSavedLocationsPointerDown,
                            onPointerMove: _onSavedLocationsPointerMove,
                            onPointerUp: _onSavedLocationsPointerEnd,
                            onPointerCancel: _onSavedLocationsPointerEnd,
                            child: Scrollbar(
                              controller: _savedLocationsScrollController,
                              thumbVisibility: _ubicacionesGuardadas.length > 1,
                              thickness: 3,
                              radius: const Radius.circular(8),
                              child: ListView.separated(
                                controller: _savedLocationsScrollController,
                                scrollDirection: Axis.horizontal,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _ubicacionesGuardadas.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final ubicacion =
                                      _ubicacionesGuardadas[index];
                                  final isDeliveryLocation =
                                      _ubicacionEntregaActual != null &&
                                      _esMismaUbicacion(
                                        ubicacion,
                                        _ubicacionEntregaActual!,
                                      );
                                  final foregroundColor = isDeliveryLocation
                                      ? Colors.white
                                      : AppColors.darkGrey;
                                  return Card(
                                    margin: EdgeInsets.zero,
                                    elevation: 5,
                                    shadowColor: Colors.black.withValues(
                                      alpha: .25,
                                    ),
                                    color: isDeliveryLocation
                                        ? AppColors.darkGrey
                                        : Colors.white.withValues(alpha: .96),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: isDeliveryLocation
                                            ? AppColors.accent
                                            : Colors.white.withValues(
                                                alpha: .8,
                                              ),
                                        width: isDeliveryLocation ? 2 : 1,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () =>
                                          _seleccionarUbicacionGuardada(
                                            ubicacion,
                                          ),
                                      child: SizedBox(
                                        width: 260,
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(8),
                                                    decoration: BoxDecoration(
                                                      color: AppColors.accent,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      isDeliveryLocation
                                                          ? Icons.check_circle
                                                          : Icons.place,
                                                      color: AppColors.darkGrey,
                                                      size: 19,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      ubicacion
                                                                  .alias
                                                                  ?.isNotEmpty ==
                                                              true
                                                          ? ubicacion.alias!
                                                          : 'Ubicación guardada',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: foregroundColor,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                  ),
                                                  IconButton(
                                                    tooltip:
                                                        'Eliminar ubicación',
                                                    onPressed: () =>
                                                        _eliminarUbicacion(
                                                          ubicacion,
                                                        ),
                                                    padding: EdgeInsets.zero,
                                                    constraints:
                                                        const BoxConstraints.tightFor(
                                                          width: 32,
                                                          height: 32,
                                                        ),
                                                    icon: const Icon(
                                                      Icons.delete_outline,
                                                      color: Colors.redAccent,
                                                      size: 20,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              if (isDeliveryLocation) ...[
                                                const SizedBox(height: 7),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.accent,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          7,
                                                        ),
                                                  ),
                                                  child: const Text(
                                                    'EN USO',
                                                    style: TextStyle(
                                                      color: AppColors.darkGrey,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      letterSpacing: .5,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 6),
                                              Expanded(
                                                child: SingleChildScrollView(
                                                  child: Text(
                                                    ubicacion.direccion,
                                                    style: TextStyle(
                                                      color: foregroundColor
                                                          .withValues(
                                                            alpha: .85,
                                                          ),
                                                      fontSize: 12,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Container(
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isSavingLocation
                                ? null
                                : _confirmarUbicacion,
                            icon: _isSavingLocation
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.darkGrey,
                                    ),
                                  )
                                : const Icon(Icons.add_location_alt, size: 22),
                            label: Text(
                              _isSavingLocation
                                  ? 'Guardando...'
                                  : 'Guardar ubicación',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: AppColors.darkGrey,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 18,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 6,
                              shadowColor: AppColors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Theme(
                          data: Theme.of(context).copyWith(
                            floatingActionButtonTheme: Theme.of(context)
                                .floatingActionButtonTheme
                                .copyWith(
                                  sizeConstraints:
                                      const BoxConstraints.tightFor(
                                        width: 50,
                                        height: 50,
                                      ),
                                ),
                          ),
                          child: FloatingActionButton(
                            heroTag: 'my_location',
                            onPressed: _obtenerUbicacionActual,
                            backgroundColor: Colors.white,
                            child: const Icon(
                              Icons.my_location,
                              color: AppColors.darkGrey,
                            ),
                          ),
                        ),
                      ],
                    ),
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
