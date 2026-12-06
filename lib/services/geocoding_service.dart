import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:pronto_delivery_services/models/ubicacion.dart';
import 'package:geolocator/geolocator.dart';

class GeocodingService {
  static const String _nominatimUrl = 'https://nominatim.openstreetmap.org';

  // Buscar direcciones usando Nominatim (OpenStreetMap)
  Future<List<Ubicacion>> buscarDirecciones(
    String query, {
    double? latitud,
    double? longitud,
    String? pais = 'mx',
  }) async {
    if (query.trim().isEmpty) return [];

    try {
      final url = Uri.parse(
        '$_nominatimUrl/search?'
        'q=${Uri.encodeComponent(query)}'
        '&format=json'
        '&countrycodes=$pais'
        '&addressdetails=1'
        '&limit=5'
        '&accept-language=es',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'ProntoDeliveryApp/1.0',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);

        return data.map((item) {
          final address = item['address'] as Map<String, dynamic>?;
          
          return Ubicacion(
            direccion: item['display_name'] ?? '',
            calle: address?['road'] ?? address?['street'],
            colonia: address?['neighbourhood'] ?? address?['suburb'],
            ciudad: address?['city'] ?? 
                   address?['town'] ?? 
                   address?['municipality'],
            estado: address?['state'],
            codigoPostal: address?['postcode'],
            latitud: double.parse(item['lat'].toString()),
            longitud: double.parse(item['lon'].toString()),
          );
        }).toList();
      } else {
        throw Exception('Error al buscar direcciones: ${response.statusCode}');
      }
    } catch (e) {
      print('Error en buscarDirecciones: $e');
      return [];
    }
  }

  // Geocodificación inversa
  Future<Ubicacion?> obtenerDireccionDesdeCoordenadas(
    double latitud,
    double longitud,
  ) async {
    try {
      final url = Uri.parse(
        '$_nominatimUrl/reverse?'
        'lat=$latitud'
        '&lon=$longitud'
        '&format=json'
        '&addressdetails=1'
        '&accept-language=es',
      );

      final response = await http.get(
        url,
        headers: {
          'User-Agent': 'ProntoDeliveryApp/1.0',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final address = data['address'] as Map<String, dynamic>?;

        return Ubicacion(
          direccion: data['display_name'] ?? '',
          calle: address?['road'] ?? address?['street'],
          colonia: address?['neighbourhood'] ?? address?['suburb'],
          ciudad: address?['city'] ?? 
                 address?['town'] ?? 
                 address?['municipality'],
          estado: address?['state'],
          codigoPostal: address?['postcode'],
          latitud: latitud,
          longitud: longitud,
        );
      }
      return null;
    } catch (e) {
      print('Error en obtenerDireccionDesdeCoordenadas: $e');
      return null;
    }
  }

  // Obtener ubicación actual
  Future<Position?> obtenerUbicacionActual() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Los servicios de ubicación están deshabilitados');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Permisos de ubicación denegados');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Permisos de ubicación denegados permanentemente');
      }

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      print('Error al obtener ubicación actual: $e');
      return null;
    }
  }
}