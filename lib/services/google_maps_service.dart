// Exporta la implementación adecuada según la plataforma.
export 'google_maps_service_mobile.dart'
  if (dart.library.html) 'google_maps_service_web.dart';