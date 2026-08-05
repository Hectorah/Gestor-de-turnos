import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'websocket_service.dart';

/// Manejador de estado reactivo para el sistema de turnos de la carnicería.
/// Gestiona la numeración, el estado operativo del kiosco y la configuración de imágenes del carrusel.
class QueueManager {
  static const String _currentTicketKey = 'queue_current_ticket_key';
  static const String _lastTicketKey = 'queue_last_ticket_key';
  static const String _kioskEnabledKey = 'queue_kiosk_enabled_key';
  static const String _promoImagesKey = 'queue_promo_images_key';

  final SharedPreferences _prefs;
  final WebSocketService _webSocketService = WebSocketService();

  /// Notificador para el turno que se está atendiendo actualmente en el mostrador.
  late final ValueNotifier<int> currentTicketNotifier;

  /// Notificador para el último turno registrado en el Kiosco.
  late final ValueNotifier<int> lastTicketNotifier;

  /// Notificador para saber si el kiosco está operativo o cerrado.
  late final ValueNotifier<bool> isKioskEnabledNotifier;

  /// Notificador para la lista de URLs de imágenes a rotar en la pantalla de TV.
  late final ValueNotifier<List<String>> promoImagesNotifier;

  /// Notificador para las secciones de publicidad
  late final ValueNotifier<List<dynamic>> publicidadSeccionesNotifier;

  /// Notificador para el mapa de cédulas por número de turno.
  late final ValueNotifier<Map<int, String>> ticketIdCardsNotifier;

  QueueManager(this._prefs) {
    // Carga los valores iniciales persistidos
    final int currentSaved = _prefs.getInt(_currentTicketKey) ?? 0;
    final int lastSaved = _prefs.getInt(_lastTicketKey) ?? 0;
    final bool kioskEnabledSaved = _prefs.getBool(_kioskEnabledKey) ?? true;
    
    // Lista de imágenes promocionales por defecto (imágenes de carnicería y retail genéricas de Unsplash)
    final List<String> defaultImages = [
      'https://images.unsplash.com/photo-1544025162-d76694265947?w=800&auto=format&fit=crop&q=60', // Carne/BBQ
      'https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=800&auto=format&fit=crop&q=60', // Carnicero cortes
      'https://images.unsplash.com/photo-1551028150-64b9f398f678?w=800&auto=format&fit=crop&q=60', // Hamburguesa gourmet
    ];
    final List<String> promoImagesSaved = _prefs.getStringList(_promoImagesKey) ?? defaultImages;

    currentTicketNotifier = ValueNotifier<int>(currentSaved);
    lastTicketNotifier = ValueNotifier<int>(lastSaved);
    isKioskEnabledNotifier = ValueNotifier<bool>(kioskEnabledSaved);
    promoImagesNotifier = ValueNotifier<List<String>>(promoImagesSaved);
    publicidadSeccionesNotifier = ValueNotifier<List<dynamic>>([]);
    ticketIdCardsNotifier = ValueNotifier<Map<int, String>>({});

    // Inicializar WebSocket service
    _webSocketService.initialize(queueManager: this, prefs: _prefs);
  }

  /// Registra un nuevo turno en el Kiosco Digital y lo persiste.
  /// Retorna el número de turno asignado (circular de 1 a 99).
  int issueNewTicket() {
    int nextTicket = lastTicketNotifier.value + 1;
    if (nextTicket > 99) {
      nextTicket = 1;
    }
    lastTicketNotifier.value = nextTicket;
    _prefs.setInt(_lastTicketKey, nextTicket);
    
    // Enviar al servidor WebSocket
    _webSocketService.issueNewTicket();
    
    return nextTicket;
  }

  /// Llama al siguiente turno en el Panel de Control si hay clientes en cola.
  /// Retorna [true] si se avanzó con éxito, o [false] si ya se atendió a todos en espera.
  bool callNextTicket() {
    // Si el turno actual alcanzó al último emitido, la cola está vacía.
    if (currentTicketNotifier.value == lastTicketNotifier.value) {
      return false; 
    }
    
    int nextTicket = currentTicketNotifier.value + 1;
    if (nextTicket > 99) {
      nextTicket = 1;
    }
    
    currentTicketNotifier.value = nextTicket;
    _prefs.setInt(_currentTicketKey, nextTicket);
    
    // Enviar al servidor WebSocket
    _webSocketService.callNextTicket();
    
    return true;
  }

  /// Permite al carnicero o administrador modificar manualmente el turno actual.
  /// Ideal para corregir desincronizaciones o llamar un turno específico.
  void setCurrentTicket(int newTicketNumber) {
    currentTicketNotifier.value = newTicketNumber;
    _prefs.setInt(_currentTicketKey, newTicketNumber);

    // Ajusta el último ticket si el carnicero salta hacia adelante
    if (newTicketNumber > lastTicketNotifier.value) {
      lastTicketNotifier.value = newTicketNumber;
      _prefs.setInt(_lastTicketKey, newTicketNumber);
    }
    
    // Enviar al servidor WebSocket
    _webSocketService.setCurrentTicket(newTicketNumber);
  }

  /// Habilita o deshabilita el Kiosco desde el panel de control.
  void setKioskEnabled(bool enabled) {
    isKioskEnabledNotifier.value = enabled;
    _prefs.setBool(_kioskEnabledKey, enabled);
    
    // Enviar al servidor WebSocket
    _webSocketService.setKioskEnabled(enabled);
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

  /// Reinicia los contadores de turnos a cero (limpieza diaria).
  void resetQueue() {
    currentTicketNotifier.value = 0;
    lastTicketNotifier.value = 0;
    _prefs.setInt(_currentTicketKey, 0);
    _prefs.setInt(_lastTicketKey, 0);
    
    // Enviar al servidor WebSocket
    _webSocketService.resetQueue();
  }

  /// Asocia una cédula a un número de turno
  void setTicketIdCard(int ticketNumber, String idCard) {
    final currentMap = Map<int, String>.from(ticketIdCardsNotifier.value);
    currentMap[ticketNumber] = idCard;
    ticketIdCardsNotifier.value = currentMap;
    
    // Enviar al servidor WebSocket
    _webSocketService.setTicketIdCard(ticketNumber, idCard);
  }

  /// Obtiene la cédula asociada a un número de turno
  String? getIdCardForTicket(int ticketNumber) {
    return ticketIdCardsNotifier.value[ticketNumber];
  }

  /// Getter para el servicio WebSocket
  WebSocketService get webSocketService => _webSocketService;
}
