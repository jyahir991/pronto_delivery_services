import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:pronto_delivery_services/config/google_maps_config.dart';
import 'package:pronto_delivery_services/models/ubicacion.dart';

class GoogleMapsService {
  static const String _geocodingUrl = 'https://maps.googleapis.com/maps/api/geocode/json';
  static const String _placesUrl   = 'https://maps.googleapis.com/maps/api/place/autocomplete/json';

  Future<List<Ubicacion>> buscarDirecciones(
    String query, {
    double? latitud,
    double? longitud,
    String? pais = 'mx',
  }) async {
    if (query.trim().isEmpty) return [];
    try {
      final location = (latitud != null && longitud != null)
          ? '&location=$latitud,$longitud&radius=50000'
          : '';
      final url = Uri.parse(
        '$_placesUrl'
        '?input=${Uri.encodeComponent(query)}'
        '&key=${GoogleMapsConfig.apiKey}'
        '&language=es'
        '&components=country:$pais'
        '$location',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          final predictions = (data['predictions'] as List);
          final List<Ubicacion> result = [];
          for (final p in predictions.take(5)) {
            final placeId = p['place_id'];
            final det = await _obtenerDetallesLugar(placeId);
            if (det != null) result.add(det);
          }
          return result;
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<Ubicacion?> _obtenerDetallesLugar(String placeId) async {
    try {
      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/place/details/json'
        '?place_id=$placeId'
        '&key=${GoogleMapsConfig.apiKey}'
        '&language=es'
        '&fields=geometry,address_components,formatted_address',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          return _parseGooglePlace(data['result']);
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Ubicacion?> obtenerDireccionDesdeCoordenadas(
    double latitud,
    double longitud,
  ) async {
    try {
      final uri = Uri.parse(
        '$_geocodingUrl'
        '?latlng=$latitud,$longitud'
        '&key=${GoogleMapsConfig.apiKey}'
        '&language=es',
      );
      final response = await http.get(uri);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'OK') {
          final results = data['results'] as List;
          if (results.isNotEmpty) {
            return _parseGooglePlace(results.first);
          }
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Ubicacion _parseGooglePlace(Map<String, dynamic> place) {
    final geometry = place['geometry'] as Map<String, dynamic>;
    final location = geometry['location'] as Map<String, dynamic>;
    final comps = (place['address_components'] as List?) ?? [];
    String? calle;
    String? numero;
    String? colonia;
    String? ciudad;
    String? estado;
    String? codigoPostal;
    for (final c in comps) {
      final types = (c['types'] as List).cast<String>();
      final name = c['long_name'] as String?;
      if (name == null) continue;
      if (types.contains('route')) calle = name;
      else if (types.contains('street_number')) numero = name;
      else if (types.contains('sublocality') || types.contains('neighborhood')) colonia = name;
      else if (types.contains('locality')) ciudad = name;
      else if (types.contains('administrative_area_level_1')) estado = name;
      else if (types.contains('postal_code')) codigoPostal = name;
    }
    final formatted = place['formatted_address'] as String? ?? '';
    final calleCompleta = (numero != null && calle != null) ? '$calle $numero' : calle;
    return Ubicacion(
      direccion: formatted,
      calle: calleCompleta,
      colonia: colonia,
      ciudad: ciudad,
      estado: estado,
      codigoPostal: codigoPostal,
      latitud: (location['lat'] as num).toDouble(),
      longitud: (location['lng'] as num).toDouble(),
    );
  }

  Future<Position?> obtenerUbicacionActual() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;
      return Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (_) {
      return null;
    }
  }
}