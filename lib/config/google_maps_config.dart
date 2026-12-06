class GoogleMapsConfig {
  // Obtén tu API Key en https://console.cloud.google.com/google/maps-apis
  static const String apiKey = 'AIzaSyDu0AmU8h7LPbrq83pHnXztJrqzvf4wsYg';
  
  // Estilos de mapa predefinidos
  static const String mapStyleNormal = '[]';
  
  static const String mapStyleSilver = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#f5f5f5"}]
    },
    {
      "elementType": "labels.icon",
      "stylers": [{"visibility": "off"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#616161"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#f5f5f5"}]
    }
  ]
  ''';
  
  static const String mapStyleRetro = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#ebe3cd"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#523735"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#f5f1e6"}]
    }
  ]
  ''';
  
  static const String mapStyleDark = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#212121"}]
    },
    {
      "elementType": "labels.icon",
      "stylers": [{"visibility": "off"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#757575"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#212121"}]
    }
  ]
  ''';
  
  static const String mapStyleNight = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#242f3e"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#746855"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#242f3e"}]
    }
  ]
  ''';
}