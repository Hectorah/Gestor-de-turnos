/// Modelo de producto para el carrusel de la vitrina digital.
/// Representa un item promocional que se muestra en los paneles laterales
/// de la Pantalla LED (Visor de TV).
class ProductoCarrusel {
  final int id;
  final String areaId;
  final String tag;
  final String nombre;
  final String descripcion;
  final String precio;
  final String imagenUrl;
  final String carrusel; // 'A' (izquierdo) o 'B' (derecho)

  const ProductoCarrusel({
    required this.id,
    required this.areaId,
    required this.tag,
    required this.nombre,
    required this.descripcion,
    required this.precio,
    required this.imagenUrl,
    required this.carrusel,
  });

  /// Construye una instancia desde un mapa JSON del servidor.
  factory ProductoCarrusel.fromJson(Map<String, dynamic> json) {
    return ProductoCarrusel(
      id: json['id'] as int,
      areaId: json['areaId'] as String? ?? '',
      tag: json['tag'] as String? ?? '',
      nombre: json['nombre'] as String? ?? '',
      descripcion: json['descripcion'] as String? ?? '',
      precio: json['precio'] as String? ?? '',
      imagenUrl: json['imagenUrl'] as String? ?? '',
      carrusel: json['carrusel'] as String? ?? 'A',
    );
  }

  /// Serializa la instancia a un mapa JSON.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'areaId': areaId,
      'tag': tag,
      'nombre': nombre,
      'descripcion': descripcion,
      'precio': precio,
      'imagenUrl': imagenUrl,
      'carrusel': carrusel,
    };
  }

  /// Crea una copia del producto con campos opcionales modificados.
  ProductoCarrusel copyWith({
    int? id,
    String? areaId,
    String? tag,
    String? nombre,
    String? descripcion,
    String? precio,
    String? imagenUrl,
    String? carrusel,
  }) {
    return ProductoCarrusel(
      id: id ?? this.id,
      areaId: areaId ?? this.areaId,
      tag: tag ?? this.tag,
      nombre: nombre ?? this.nombre,
      descripcion: descripcion ?? this.descripcion,
      precio: precio ?? this.precio,
      imagenUrl: imagenUrl ?? this.imagenUrl,
      carrusel: carrusel ?? this.carrusel,
    );
  }
}
