class Ubicacion {
  final String? alias;
  final String direccion;
  final String? calle;
  final String? colonia;
  final String? ciudad;
  final String? estado;
  final String? codigoPostal;
  final double latitud;
  final double longitud;

  Ubicacion({
    this.alias,
    required this.direccion,
    this.calle,
    this.colonia,
    this.ciudad,
    this.estado,
    this.codigoPostal,
    required this.latitud,
    required this.longitud,
  });

  Map<String, dynamic> toJson() {
    return {
      'alias': alias,
      'direccion': direccion,
      'calle': calle,
      'colonia': colonia,
      'ciudad': ciudad,
      'estado': estado,
      'codigoPostal': codigoPostal,
      'latitud': latitud,
      'longitud': longitud,
    };
  }

  factory Ubicacion.fromJson(Map<String, dynamic> json) {
    return Ubicacion(
      alias: json['alias']?.toString(),
      direccion: json['direccion'] ?? '',
      calle: json['calle'],
      colonia: json['colonia'],
      ciudad: json['ciudad'],
      estado: json['estado'],
      codigoPostal: json['codigoPostal'],
      latitud: (json['latitud'] as num).toDouble(),
      longitud: (json['longitud'] as num).toDouble(),
    );
  }

  Ubicacion copyWith({String? alias}) {
    return Ubicacion(
      alias: alias ?? this.alias,
      direccion: direccion,
      calle: calle,
      colonia: colonia,
      ciudad: ciudad,
      estado: estado,
      codigoPostal: codigoPostal,
      latitud: latitud,
      longitud: longitud,
    );
  }
}
