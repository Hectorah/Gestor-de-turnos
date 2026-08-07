import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:developer' as developer;
import '../models/producto_carrusel.dart';
import 'websocket_service.dart';
import 'package:image_picker/image_picker.dart';

/// Controlador global desacoplado para la vitrina digital.
/// Gestiona los productos del carrusel y el logo de la tienda de forma
/// independiente al ciclo de vida de los widgets, usando ValueNotifier
/// para evitar rebuilds innecesarios en la zona central de turnos.
class VitrinaController {
  // Singleton
  static final VitrinaController instance = VitrinaController._();
  VitrinaController._();

  /// Lista reactiva de productos del carrusel.
  final ValueNotifier<List<ProductoCarrusel>> productosNotifier =
      ValueNotifier<List<ProductoCarrusel>>([]);

  /// URL reactiva del logo de la tienda.
  final ValueNotifier<String> logoUrlNotifier = ValueNotifier<String>('');

  /// Indicador de carga para operaciones async.
  final ValueNotifier<bool> isLoadingNotifier = ValueNotifier<bool>(false);

  /// Almacena la URL base del servidor para construir rutas de imagen.
  String _serverBaseUrl = '';

  /// Getter para la URL base del servidor.
  String get serverBaseUrl => _serverBaseUrl;

  /// Configura la URL base del servidor (se llama desde el WebSocket service).
  void setServerBaseUrl(String baseUrl) {
    _serverBaseUrl = baseUrl;
    developer.log('VitrinaController: serverBaseUrl = $_serverBaseUrl');
  }

  /// Resuelve una URL de imagen: si es relativa (/uploads/...) la convierte
  /// a una URL completa usando el serverBaseUrl conocido.
  /// Si ya es una URL absoluta (https://...) la devuelve tal cual.
  String resolveImageUrl(String url) {
    if (url.isEmpty) return '';
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    
    // Es una ruta relativa como /uploads/filename.jpg
    if (kIsWeb) {
      // En la web: usar la URL actual del navegador
      return '${Uri.base.origin}$url';
    }
    
    if (_serverBaseUrl.isNotEmpty) {
      return 'http://$_serverBaseUrl$url';
    }
    
    // Si no hay serverBaseUrl configurada, intentar usar la IP del WebSocketService
    try {
      final webSocketService = WebSocketService.instance;
      final serverIp = webSocketService.getServerIp();
      if (serverIp.isNotEmpty) {
        return 'http://$serverIp$url';
      }
    } catch (e) {
      developer.log('VitrinaController: Error obteniendo IP del WebSocketService: $e');
    }
    
    return url;
  }

  // ==========================================
  // FETCH — Obtener datos del servidor
  // ==========================================

  /// Construye una URL HTTP basada en la plataforma
  /// En la web: usa la URL actual del navegador
  /// En móvil: usa serverBaseUrl
  String _buildHttpUrl(String endpoint) {
    if (kIsWeb) {
      // En la web: usar la URL actual del navegador
      return '${Uri.base.origin}$endpoint';
    } else {
      // En móvil: usar serverBaseUrl
      return 'http://$_serverBaseUrl$endpoint';
    }
  }

  /// Obtiene la lista completa de productos desde la API REST.
  Future<void> fetchProductos() async {
    if (!kIsWeb && _serverBaseUrl.isEmpty) {
      developer.log('VitrinaController: No hay serverBaseUrl configurada');
      return;
    }

    try {
      final url = _buildHttpUrl('/api/productos');
      final uri = Uri.parse(url);
      developer.log('VitrinaController: Fetching productos desde $uri');
      
      final response = await http.get(uri).timeout(
        const Duration(seconds: 5),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = json.decode(response.body);
        if (body['success'] == true && body['data'] != null) {
          final List<dynamic> jsonList = body['data'];
          productosNotifier.value = jsonList
              .map((j) => ProductoCarrusel.fromJson(j as Map<String, dynamic>))
              .map((p) => p.copyWith(imagenUrl: resolveImageUrl(p.imagenUrl)))
              .toList();
          developer.log(
            'VitrinaController: ${productosNotifier.value.length} productos cargados',
          );
        }
      } else {
        developer.log(
          'VitrinaController: Error HTTP ${response.statusCode} al obtener productos',
        );
      }
    } catch (e) {
      developer.log('VitrinaController: Error fetching productos: $e');
    }
  }

  /// Obtiene el logo actual desde la API REST.
  Future<void> fetchLogo() async {
    if (!kIsWeb && _serverBaseUrl.isEmpty) return;

    try {
      final url = _buildHttpUrl('/api/logo');
      final uri = Uri.parse(url);
      final response = await http.get(uri).timeout(
        const Duration(seconds: 5),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = json.decode(response.body);
        if (body['success'] == true && body['data'] != null) {
          logoUrlNotifier.value = resolveImageUrl(body['data']['logoUrl'] ?? '');
          developer.log(
            'VitrinaController: Logo cargado: ${logoUrlNotifier.value}',
          );
        }
      }
    } catch (e) {
      developer.log('VitrinaController: Error fetching logo: $e');
    }
  }

  // ==========================================
  // UPDATE — Enviar cambios al servidor
  // ==========================================

  /// Actualiza un producto en el servidor usando MultipartRequest.
  /// [producto] contiene los datos actualizados.
  /// [imagenFile] es la imagen nueva (opcional, null si no cambia).
  /// Retorna true si la operación fue exitosa.
  Future<bool> updateProducto(
    ProductoCarrusel producto, {
    XFile? imagenFile,
  }) async {
    if (!kIsWeb && _serverBaseUrl.isEmpty) return false;

    try {
      isLoadingNotifier.value = true;

      final url = _buildHttpUrl('/api/productos/update/${producto.id}');
      final uri = Uri.parse(url);
      
      final request = http.MultipartRequest('PUT', uri);

      // Agregar campos de texto
      request.fields['tag'] = producto.tag;
      request.fields['nombre'] = producto.nombre;
      request.fields['descripcion'] = producto.descripcion;
      request.fields['precio'] = producto.precio;
      request.fields['areaId'] = producto.areaId;

      // Agregar imagen si se seleccionó una nueva
      if (imagenFile != null) {
        if (kIsWeb) {
          final bytes = await imagenFile.readAsBytes();
          request.files.add(
            http.MultipartFile.fromBytes(
              'imagen',
              bytes,
              filename: imagenFile.name,
            ),
          );
        } else {
          request.files.add(
            await http.MultipartFile.fromPath('imagen', imagenFile.path),
          );
        }
      }

      developer.log('VitrinaController: Actualizando producto ${producto.id}');
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 15),
      );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = json.decode(response.body);
        if (body['success'] == true) {
          developer.log(
            'VitrinaController: Producto ${producto.id} actualizado exitosamente',
          );
          // El servidor hará broadcast WS y la lista se actualizará automáticamente
          return true;
        }
      }

      developer.log(
        'VitrinaController: Error ${response.statusCode} actualizando producto',
      );
      return false;
    } catch (e) {
      developer.log('VitrinaController: Error updating producto: $e');
      return false;
    } finally {
      isLoadingNotifier.value = false;
    }
  }

  /// Sube un nuevo logo de tienda al servidor.
  /// [logoFile] es la imagen seleccionada.
  /// Retorna true si la operación fue exitosa.
  Future<bool> updateLogo(XFile logoFile) async {
    if (!kIsWeb && _serverBaseUrl.isEmpty) return false;

    try {
      isLoadingNotifier.value = true;

      final url = _buildHttpUrl('/api/logo/update');
      final uri = Uri.parse(url);
      final request = http.MultipartRequest('POST', uri);

      if (kIsWeb) {
        final bytes = await logoFile.readAsBytes();
        request.files.add(
          http.MultipartFile.fromBytes(
            'logo',
            bytes,
            filename: logoFile.name,
          ),
        );
      } else {
        request.files.add(
          await http.MultipartFile.fromPath('logo', logoFile.path),
        );
      }

      developer.log('VitrinaController: Subiendo nuevo logo');
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 15),
      );
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final Map<String, dynamic> body = json.decode(response.body);
        if (body['success'] == true) {
          developer.log('VitrinaController: Logo actualizado exitosamente');
          return true;
        }
      }

      developer.log(
        'VitrinaController: Error ${response.statusCode} actualizando logo',
      );
      return false;
    } catch (e) {
      developer.log('VitrinaController: Error updating logo: $e');
      return false;
    } finally {
      isLoadingNotifier.value = false;
    }
  }

  // ==========================================
  // WebSocket — Actualización reactiva
  // ==========================================

  /// Actualiza la lista de productos desde un evento WebSocket (sin hacer HTTP).
  void updateProductosFromWebSocket(List<dynamic> productosJson) {
    developer.log('VitrinaController: updateProductosFromWebSocket recibido');
    developer.log('VitrinaController: _serverBaseUrl = $_serverBaseUrl');
    
    final resolvedProductos = productosJson
        .map((j) => ProductoCarrusel.fromJson(j as Map<String, dynamic>))
        .map((p) {
          final originalUrl = p.imagenUrl;
          final resolvedUrl = resolveImageUrl(originalUrl);
          developer.log('VitrinaController: Resolviendo imagen: $originalUrl -> $resolvedUrl');
          return p.copyWith(imagenUrl: resolvedUrl);
        })
        .toList();
    
    productosNotifier.value = resolvedProductos;
    developer.log(
      'VitrinaController: Productos actualizados vía WS (${productosNotifier.value.length})',
    );
  }

  /// Actualiza el logo desde un evento WebSocket (sin hacer HTTP).
  void updateLogoFromWebSocket(String logoUrl) {
    logoUrlNotifier.value = resolveImageUrl(logoUrl);
    developer.log('VitrinaController: Logo actualizado vía WS: $logoUrl');
  }

  // ==========================================
  // Helpers
  // ==========================================

  /// Obtiene los productos del carrusel A (izquierdo).
  List<ProductoCarrusel> get productosCarruselA =>
      productosNotifier.value.where((p) => p.carrusel == 'A').toList();

  /// Obtiene los productos del carrusel B (derecho).
  List<ProductoCarrusel> get productosCarruselB =>
      productosNotifier.value.where((p) => p.carrusel == 'B').toList();
}
