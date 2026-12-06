// Solo se usa en web.
import 'dart:js_interop';
import 'package:geolocator/geolocator.dart';
import '../models/ubicacion.dart';
import 'dart:async';
import 'dart:html' as html;

// Definiciones de tipos JS con @staticInterop
@JS()
@staticInterop
class AutocompleteSuggestion {}

@JS('google.maps.places.AutocompleteSuggestion.fetchAutocompleteSuggestions')
external JSPromise<JSObject> fetchAutocompleteSuggestions(JSObject request);

@JS('google.maps.places.Place')
@staticInterop
class Place {
  external factory Place(JSObject options);
}

// Renombrar para evitar conflicto con google_maps_flutter
@JS('google.maps.LatLng')
@staticInterop
class GoogleLatLng {}

extension GoogleLatLngExtension on GoogleLatLng {
  external JSNumber lat();
  external JSNumber lng();
}

extension PlaceExtension on Place {
  external JSPromise<JSAny?> fetchFields(JSObject request);
  external GoogleLatLng? get location;  // Usar GoogleLatLng en lugar de LatLng
  external JSString? get formattedAddress;
  external JSArray? get addressComponents;
}

@JS('google.maps.Geocoder')
@staticInterop
class Geocoder {
  external factory Geocoder();
}

extension GeocoderExtension on Geocoder {
  external JSPromise<JSObject> geocode(JSObject request);
}

extension JSObjectExtension on JSObject {
  external JSAny? operator [](JSAny key);
  external JSAny? callMethod(JSString method, [JSArray? args]);
}

extension JSArrayExtension on JSArray {
  external int get length;
  external JSAny? operator [](int index);
}

class GoogleMapsService {
  Future<List<Ubicacion>> buscarDirecciones(
    String query, {
    double? latitud,
    double? longitud,
  }) async {
    try {
      final requestMap = <String, dynamic>{
        'input': query,
        'language': 'es',
        'region': 'mx',
        if (latitud != null && longitud != null)
          'locationBias': {
            'center': {'lat': latitud, 'lng': longitud},
            'radius': 50000,
          },
      };

      final request = requestMap.jsify()! as JSObject;
      final promise = fetchAutocompleteSuggestions(request);
      final JSObject response = await promise.toDart;

      final suggestionsObj = response['suggestions'.toJS];
      if (suggestionsObj == null || (suggestionsObj).isNull) {
        return [];
      }

      final suggestions = suggestionsObj as JSArray;
      final List<Ubicacion> resultados = [];

      for (int i = 0; i < suggestions.length; i++) {
        final suggestionObj = suggestions[i];
        if (suggestionObj == null) continue;
        
        final suggestion = suggestionObj as JSObject;
        final placePredictionObj = suggestion['placePrediction'.toJS];

        if (placePredictionObj != null && 
            !(placePredictionObj).isNull) {
          final placePrediction = placePredictionObj as JSObject;
          final placeIdObj = placePrediction['placeId'.toJS];
          
          if (placeIdObj != null && !(placeIdObj).isNull) {
            final placeId = (placeIdObj as JSString).toDart;
            final detalles = await _obtenerDetallesLugar(placeId);
            if (detalles != null) {
              resultados.add(detalles);
            }
          }
        }
      }

      return resultados;
    } catch (e) {
      print('Error buscando direcciones: $e');
      return [];
    }
  }

  Future<Ubicacion?> _obtenerDetallesLugar(String placeId) async {
    try {
      final placeOptions = {'id': placeId}.jsify()! as JSObject;
      final place = Place(placeOptions);

      final requestMap = {
        'fields': ['location', 'formattedAddress', 'addressComponents'],
      };
      final request = requestMap.jsify()! as JSObject;

      await place.fetchFields(request).toDart;

      final location = place.location;
      if (location == null) return null;

      final lat = location.lat().toDartDouble;
      final lng = location.lng().toDartDouble;
      
      final formattedAddressStr = place.formattedAddress;
      final formattedAddress = formattedAddressStr?.toDart ?? '';

      String? calle;
      String? colonia;
      String? ciudad;
      String? estado;
      String? codigoPostal;

      final addressComponents = place.addressComponents;
      if (addressComponents != null) {
        for (int i = 0; i < addressComponents.length; i++) {
          final componentObj = addressComponents[i];
          if (componentObj == null) continue;
          
          final component = componentObj as JSObject;
          final typesObj = component['types'.toJS];
          final longTextObj = component['longText'.toJS];
          
          if (typesObj != null && !(typesObj).isNull) {
            final types = typesObj as JSArray;
            final longText = longTextObj != null 
                ? (longTextObj as JSString).toDart 
                : null;

            for (int j = 0; j < types.length; j++) {
              final typeObj = types[j];
              if (typeObj == null) continue;
              
              final type = (typeObj as JSString).toDart;

              if (type == 'route') {
                calle = longText;
              } else if (type == 'sublocality' || type == 'neighborhood') {
                colonia = longText;
              } else if (type == 'locality') {
                ciudad = longText;
              } else if (type == 'administrative_area_level_1') {
                estado = longText;
              } else if (type == 'postal_code') {
                codigoPostal = longText;
              }
            }
          }
        }
      }

      return Ubicacion(
        latitud: lat,
        longitud: lng,
        direccion: formattedAddress,
        calle: calle,
        colonia: colonia,
        ciudad: ciudad,
        estado: estado,
        codigoPostal: codigoPostal,
      );
    } catch (e) {
      print('Error obteniendo detalles del lugar: $e');
      return null;
    }
  }

  Future<Ubicacion?> obtenerDireccionDesdeCoordenadas(
    double latitud,
    double longitud,
  ) async {
    try {
      final geocoder = Geocoder();
      final requestMap = {
        'location': {'lat': latitud, 'lng': longitud},
        'language': 'es',
      };
      final request = requestMap.jsify()! as JSObject;

      final promise = geocoder.geocode(request);
      final JSObject response = await promise.toDart;

      final resultsObj = response['results'.toJS];
      if (resultsObj == null || (resultsObj).isNull) return null;

      final results = resultsObj as JSArray;
      if (results.length == 0) return null;

      final resultObj = results[0];
      if (resultObj == null) return null;
      
      final result = resultObj as JSObject;
      final formattedAddressObj = result['formatted_address'.toJS];
      final formattedAddress = formattedAddressObj != null
          ? (formattedAddressObj as JSString).toDart
          : '';
      
      final addressComponentsObj = result['address_components'.toJS];

      String? calle;
      String? colonia;
      String? ciudad;
      String? estado;
      String? codigoPostal;

      if (addressComponentsObj != null && 
          !(addressComponentsObj).isNull) {
        final addressComponents = addressComponentsObj as JSArray;
        
        for (int i = 0; i < addressComponents.length; i++) {
          final componentObj = addressComponents[i];
          if (componentObj == null) continue;
          
          final component = componentObj as JSObject;
          final typesObj = component['types'.toJS];
          final longNameObj = component['long_name'.toJS];
          
          if (typesObj != null && !(typesObj).isNull) {
            final types = typesObj as JSArray;
            final longName = longNameObj != null
                ? (longNameObj as JSString).toDart
                : null;

            for (int j = 0; j < types.length; j++) {
              final typeObj = types[j];
              if (typeObj == null) continue;
              
              final type = (typeObj as JSString).toDart;

              if (type == 'route') {
                calle = longName;
              } else if (type == 'sublocality' || type == 'neighborhood') {
                colonia = longName;
              } else if (type == 'locality') {
                ciudad = longName;
              } else if (type == 'administrative_area_level_1') {
                estado = longName;
              } else if (type == 'postal_code') {
                codigoPostal = longName;
              }
            }
          }
        }
      }

      return Ubicacion(
        latitud: latitud,
        longitud: longitud,
        direccion: formattedAddress,
        calle: calle,
        colonia: colonia,
        ciudad: ciudad,
        estado: estado,
        codigoPostal: codigoPostal,
      );
    } catch (e) {
      print('Error obteniendo dirección: $e');
      return null;
    }
  }

  Future<Position?> obtenerUbicacionActual() async {
    try {
      // Usar la API del navegador directamente en web
      final position = await html.window.navigator.geolocation
          .getCurrentPosition(enableHighAccuracy: true);
      
      return Position(
        latitude: position.coords!.latitude!.toDouble(),
        longitude: position.coords!.longitude!.toDouble(),
        timestamp: DateTime.now(),
        accuracy: position.coords!.accuracy!.toDouble(),
        altitude: position.coords!.altitude?.toDouble() ?? 0.0,
        heading: position.coords!.heading?.toDouble() ?? 0.0,
        speed: position.coords!.speed?.toDouble() ?? 0.0,
        speedAccuracy: 0.0,
        altitudeAccuracy: 0.0,
        headingAccuracy: 0.0,
      );
    } catch (e) {
      print('Error obteniendo ubicación: $e');
      
      // Fallback a Geolocator como alternativa
      try {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) return null;

        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
          if (permission == LocationPermission.denied) return null;
        }

        if (permission == LocationPermission.deniedForever) return null;

        return await Geolocator.getCurrentPosition();
      } catch (e2) {
        print('Error con Geolocator: $e2');
        return null;
      }
    }
  }
}
