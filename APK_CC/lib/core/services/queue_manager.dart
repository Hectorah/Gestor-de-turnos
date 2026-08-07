import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'websocket_service.dart';

/// Manejador de estado reactivo para el sistema de turnos multiplataforma.
/// Gestiona la numeración, el estado operativo del kiosco y la configuración de imágenes del carrusel.
class QueueManager {
  static const String _currentTicketKey = 'queue_current_ticket_key';
  static const String _lastTicketKey = 'queue_last_ticket_key';
  static const String _kioskEnabledKey = 'queue_kiosk_enabled_key';
  static const String _promoImagesKey = 'queue_promo_images_key';

  final SharedPreferences _prefs;
  final WebSocketService _webSocketService = WebSocketService();

  /// Notificador para la lista de áreas (colas).
  late final ValueNotifier<List<dynamic>> areasNotifier;

  /// Notificador para saber si el kiosco está operativo o cerrado.
  late final ValueNotifier<bool> isKioskEnabledNotifier;

  // Notificadores de configuración de API
  final ValueNotifier<bool> apiEnabledNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String> apiUrlNotifier = ValueNotifier<String>('');

  /// Notificador para la lista de URLs de imágenes a rotar en la pantalla de TV.
  late final ValueNotifier<List<String>> promoImagesNotifier;

  /// Notificador para las secciones de publicidad
  late final ValueNotifier<List<dynamic>> publicidadSeccionesNotifier;

  /// Notificador para la configuración de publicidad (tiempo, transición, etc.)
  late final ValueNotifier<Map<String, dynamic>> publicidadConfigNotifier;

  /// Notificador para el mapa de cédulas por número de turno.
  late final ValueNotifier<Map<int, String>> ticketIdCardsNotifier;

  QueueManager(this._prefs) {
    // Carga los valores iniciales persistidos
    final bool kioskEnabledSaved = _prefs.getBool(_kioskEnabledKey) ?? true;
    
    // Lista de imágenes promocionales por defecto (imágenes genéricas de atención al cliente de Unsplash)
    final List<String> defaultImages = [
      'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?w=800&auto=format&fit=crop&q=60', // Oficina/atención al cliente
      'https://images.unsplash.com/photo-1581091226825-a6a2a5aee158?w=800&auto=format&fit=crop&q=60', // Servicio al cliente
      'https://images.unsplash.com/photo-1559136555-9303baea8ebd?w=800&auto=format&fit=crop&q=60', // Recepción moderna
    ];
    final List<String> promoImagesSaved = _prefs.getStringList(_promoImagesKey) ?? defaultImages;

    areasNotifier = ValueNotifier<List<dynamic>>([
      {'id': 'turnero', 'nombre': 'Turnero', 'currentTicket': 0, 'lastTicket': 0}
    ]);
    isKioskEnabledNotifier = ValueNotifier<bool>(kioskEnabledSaved);
    promoImagesNotifier = ValueNotifier<List<String>>(promoImagesSaved);
    publicidadSeccionesNotifier = ValueNotifier<List<dynamic>>([]);
    publicidadConfigNotifier = ValueNotifier<Map<String, dynamic>>({
      'tiempoSegundos': 5,
      'transicionTipo': 'fade',
    });
    ticketIdCardsNotifier = ValueNotifier<Map<int, String>>({});

    // Inicializar WebSocket service
    _webSocketService.initialize(queueManager: this, prefs: _prefs);
  }

  /// Obtiene un área por su ID (útil para métodos de conveniencia).
  Map<String, dynamic>? getArea(String areaId) {
    try {
      return areasNotifier.value.firstWhere((a) => a['id'] == areaId);
    } catch (e) {
      return null;
    }
  }

  /// Registra un nuevo turno en el Kiosco Digital y lo persiste.
  /// Retorna el número de turno asignado (circular de 1 a 99).
  int issueNewTicket(String areaId) {
    final area = getArea(areaId);
    if (area == null) return 0;
    
    int nextTicket = (area['lastTicket'] as int) + 1;
    if (nextTicket > 99) nextTicket = 1;
    
    // Actualización optimista local
    final newAreas = List<dynamic>.from(areasNotifier.value);
    final index = newAreas.indexWhere((a) => a['id'] == areaId);
    if (index != -1) {
      newAreas[index]['lastTicket'] = nextTicket;
      areasNotifier.value = newAreas;
    }
    
    // Enviar al servidor WebSocket
    _webSocketService.issueNewTicket(areaId);
    
    return nextTicket;
  }

  /// Llama al siguiente turno en el Panel de Control si hay clientes en cola.
  /// Retorna [true] si se avanzó con éxito, o [false] si ya se atendió a todos en espera.
  bool callNextTicket(String areaId) {
    final area = getArea(areaId);
    if (area == null) return false;
    
    // Si el turno actual alcanzó al último emitido, la cola está vacía.
    if (area['currentTicket'] == area['lastTicket']) {
      return false; 
    }
    
    int nextTicket = (area['currentTicket'] as int) + 1;
    if (nextTicket > 99) nextTicket = 1;
    
    // Actualización optimista
    final newAreas = List<dynamic>.from(areasNotifier.value);
    final index = newAreas.indexWhere((a) => a['id'] == areaId);
    if (index != -1) {
      newAreas[index]['currentTicket'] = nextTicket;
      areasNotifier.value = newAreas;
    }
    
    // Enviar al servidor WebSocket
    _webSocketService.callNextTicket(areaId);
    
    return true;
  }

  /// Permite al carnicero o administrador modificar manualmente el turno actual.
  /// Ideal para corregir desincronizaciones o llamar un turno específico.
  void setCurrentTicket(String areaId, int newTicketNumber) {
    final newAreas = List<dynamic>.from(areasNotifier.value);
    final index = newAreas.indexWhere((a) => a['id'] == areaId);
    if (index != -1) {
      newAreas[index]['currentTicket'] = newTicketNumber;
      if (newTicketNumber > (newAreas[index]['lastTicket'] as int)) {
        newAreas[index]['lastTicket'] = newTicketNumber;
      }
      areasNotifier.value = newAreas;
    }
    
    // Enviar al servidor WebSocket
    _webSocketService.setCurrentTicket(areaId, newTicketNumber);
  }

  /// Habilita o deshabilita el Kiosco desde el panel de control.
  void setKioskEnabled(String areaId, bool enabled) {
    // Actualización local de áreas
    final newAreas = List<dynamic>.from(areasNotifier.value);
    final index = newAreas.indexWhere((a) => a['id'] == areaId);
    if (index != -1) {
      newAreas[index]['kioskEnabled'] = enabled;
      areasNotifier.value = newAreas;
    }
    
    // Enviar al servidor WebSocket
    _webSocketService.setKioskEnabled(areaId, enabled);
  }

  void updateApiConfig(String areaId, bool enabled, String url) {
    // Actualización local de áreas
    final newAreas = List<dynamic>.from(areasNotifier.value);
    final index = newAreas.indexWhere((a) => a['id'] == areaId);
    if (index != -1) {
      newAreas[index]['apiEnabled'] = enabled;
      newAreas[index]['apiUrl'] = url;
      areasNotifier.value = newAreas;
    }
    
    _webSocketService.updateApiConfig(areaId, enabled, url);
  }

  /// Actualiza la lista de URLs de las imágenes promocionales en el carrusel de la TV.
  void updatePromoImages(List<String> newUrls) {
    promoImagesNotifier.value = newUrls;
    _prefs.setStringList(_promoImagesKey, newUrls);
    
    // Enviar al servidor WebSocket
    _webSocketService.updatePromoImages(newUrls);
  }

  /// Actualiza las secciones de publicidad
  void updatePublicidadSecciones(List<dynamic> secciones) {
    publicidadSeccionesNotifier.value = secciones;
    // Enviar al servidor WebSocket
    _webSocketService.updatePublicidadSecciones(secciones);
  }

  /// Actualiza la configuración global de publicidad
  void updatePublicidadConfig(Map<String, dynamic> config) {
    publicidadConfigNotifier.value = config;
    _webSocketService.updatePublicidadConfig(config);
  }

  /// Reinicia los contadores de turnos a cero (limpieza diaria).
  void resetQueue([String? areaId]) {
    final newAreas = List<dynamic>.from(areasNotifier.value);
    if (areaId != null) {
      final index = newAreas.indexWhere((a) => a['id'] == areaId);
      if (index != -1) {
        newAreas[index]['currentTicket'] = 0;
        newAreas[index]['lastTicket'] = 0;
      }
    } else {
      for (var area in newAreas) {
        area['currentTicket'] = 0;
        area['lastTicket'] = 0;
      }
    }
    areasNotifier.value = newAreas;
    
    // Enviar comando al servidor WebSocket
    _webSocketService.resetQueue(areaId);
  }
  
  // Operaciones de áreas
  void addArea(Map<String, dynamic> area) {
    _webSocketService.addArea(area);
  }

  void updateArea(Map<String, dynamic> area) {
    _webSocketService.updateArea(area);
  }

  /// Actualiza los colores del Visor LED TV para el área especificada.
  /// [primaryColor] y [secondaryColor] son strings en formato 0xFFRRGGBB.
  void updateAreaColors(String areaId, String primaryColor, String secondaryColor) {
    // Actualización optimista local
    final newAreas = List<dynamic>.from(areasNotifier.value);
    final index = newAreas.indexWhere((a) => a['id'] == areaId);
    if (index != -1) {
      newAreas[index]['ledColorPrimary'] = primaryColor;
      newAreas[index]['ledColorSecondary'] = secondaryColor;
      areasNotifier.value = newAreas;
    }
    // Enviar al servidor via WebSocket (reutilizamos UPDATE_AREA)
    _webSocketService.updateArea({
      'id': areaId,
      'ledColorPrimary': primaryColor,
      'ledColorSecondary': secondaryColor,
    });
  }

  void deleteArea(String areaId) {
    _webSocketService.deleteArea(areaId);
  }

  /// Asocia un número de turno con una cédula en el servidor.
  void setTicketIdCard(String areaId, int ticketNumber, String idCard) {
    // Localmente guardamos compuesto areaId_ticketNumber para evitar colisiones
    final map = Map<int, String>.from(ticketIdCardsNotifier.value);
    // Nota: Por ahora mantendremos el mapeo int->String local si es posible, 
    // pero idealmente deberíamos cambiar el notifier a Map<String, String>.
    // Solo lo envío al server por ahora y lo manejo global si no hay cambios mayores en cliente.
    _webSocketService.setTicketIdCard(areaId, ticketNumber, idCard);
  }

  /// Obtiene la cédula asociada a un número de turno
  String? getIdCardForTicket(int ticketNumber) {
    return ticketIdCardsNotifier.value[ticketNumber];
  }

  /// Getter para el servicio WebSocket
  WebSocketService get webSocketService => _webSocketService;
}
