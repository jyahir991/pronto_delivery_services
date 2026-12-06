import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pronto_delivery_services/models/ubicacion.dart';

class LocationStorageService {
  static const String _deliveryLocationKey = 'delivery_location';

  /// Guarda la ubicación de entrega en el almacenamiento local
  Future<void> saveDeliveryLocation(Ubicacion ubicacion) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = jsonEncode(ubicacion.toJson());
      await prefs.setString(_deliveryLocationKey, json);
    } catch (e) {
      print('Error saving delivery location: $e');
    }
  }

  /// Recupera la ubicación de entrega guardada
  Future<Ubicacion?> getDeliveryLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(_deliveryLocationKey);
      
      if (json == null) {
        return null;
      }
      
      final Map<String, dynamic> data = jsonDecode(json);
      return Ubicacion.fromJson(data);
    } catch (e) {
      print('Error retrieving delivery location: $e');
      return null;
    }
  }

  /// Elimina la ubicación de entrega guardada
  Future<void> deleteDeliveryLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_deliveryLocationKey);
    } catch (e) {
      print('Error deleting delivery location: $e');
    }
  }

  /// Calcula la distancia entre dos puntos (en kilómetros) usando la fórmula de Haversine
  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371; // Radio de la Tierra en kilómetros
    
    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);
    
    final double a = (sin(dLat / 2) * sin(dLat / 2)) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            (sin(dLon / 2) * sin(dLon / 2));
    
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    final double distance = earthRadius * c;
    
    return distance;
  }

  double _toRadians(double degrees) {
    return degrees * (3.141592653589793 / 180);
  }
}
