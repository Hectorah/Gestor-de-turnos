import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'queue_manager.dart';
import 'vitrina_controller.dart';
import 'dart:developer' as developer;

/// Servicio singleton para manejar la conexión WebSocket con el servidor Node.js
class WebSocketService {
  static WebSocketService? _instance;

  // Constantes para persistencia
  static const String _serverIpKey = 'websocket_server_ip';
  static const String _serverPortKey = 'websocket_server_port';

  // Estado de la conexión
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  bool _isConnected = false;
  bool _isConnecting = false;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  // Notificadores para UI
  final ValueNotifier<bool> connectionStatusNotifier = ValueNotifier<bool>(
    false,
  );
  final ValueNotifier<String> connectionErrorNotifier = ValueNotifier<String>(
    '',
  );
  final ValueNotifier<String> serverIpNotifier = ValueNotifier<String>('');

  // Referencias a otros servicios
  QueueManager? _queueManager;
  SharedPreferences? _prefs;

  // Bandera para evitar múltiples inicializaciones
  bool _isInitialized = false;

  /// Constructor privado
  WebSocketService._internal();

  /// Factory constructor para obtener la instancia singleton
  factory WebSocketService() {
    _instance ??= WebSocketService._internal();
    return _instance!;
  }

  /// Método estático para obtener la instancia (alternativa al constructor)
  static WebSocketService get instance {
    _instance ??= WebSocketService._internal();
    return _instance!;
  }

  /// Inicializa el servicio con referencias a otros servicios
  void initialize({
    required QueueManager queueManager,
    required SharedPreferences prefs,
  }) {
    if (_isInitialized) {
      developer.log('WebSocketService ya está inicializado');
      return;
    }

    _queueManager = queueManager;
    _prefs = prefs;
    _isInitialized = true;

    if (kIsWeb) {
      // En la web: conectar automáticamente usando la URL actual
      developer.log('WebSocketService: Modo web detectado');
      // En la web: usar el host y puerto actual
      final currentUrl = Uri.base;
      final host = currentUrl.host.isEmpty ? 'localhost' : currentUrl.host;
      final port = currentUrl.hasPort && currentUrl.port != 0 && currentUrl.port != 80 && currentUrl.port != 443 
          ? currentUrl.port.toString() 
          : '';
      
      serverIpNotifier.value = port.isEmpty ? host : '$host:$port';
      
      // Conectar automáticamente en la web
      Future.delayed(const Duration(seconds: 1), () {
        connect(host, port);
      });
    } else {
      // En móvil: cargar configuración guardada
      final savedIp = _prefs?.getString(_serverIpKey);
      final savedPort = _prefs?.getString(_serverPortKey) ?? '3005';

      if (savedIp != null && savedIp.isNotEmpty) {
        serverIpNotifier.value = '$savedIp:$savedPort';
        // Conectar automáticamente si hay IP guardada
        Future.delayed(const Duration(seconds: 1), () {
          connect(savedIp, savedPort);
        });
      }
    }
  }

  /// Obtiene la URL del servidor automáticamente basado en la plataforma
  /// En la web: usa la URL actual del navegador
  /// En móvil: usa la IP y puerto proporcionados
  String _getServerUrl(String ip, String port) {
    if (kIsWeb) {
      // En la web, usar la URL actual del navegador
      final currentUrl = Uri.base;
      final scheme = currentUrl.scheme == 'https' ? 'wss' : 'ws';
      final host = currentUrl.host.isEmpty ? 'localhost' : currentUrl.host;
      final portStr = port.isEmpty ? '' : ':$port';
      final url = '$scheme://$host$portStr';
      developer.log('WebSocket URL (web): $url');
      return url;
    } else {
      // En móvil, usar la IP y puerto proporcionados
      final url = 'ws://$ip:$port';
      developer.log('WebSocket URL (móvil): $url');
      return url;
    }
  }

  /// Conecta al servidor WebSocket
  Future<bool> connect(String ip, String port) async {
    if (_isConnecting) return false;

    _isConnecting = true;
    connectionErrorNotifier.value = '';

    try {
      // Detener conexión anterior si existe
      disconnect();

      // Construir URL del WebSocket (automática para web)
      final url = _getServerUrl(ip, port);
      developer.log('Conectando a WebSocket: $url');

      // Crear canal WebSocket
      _channel = WebSocketChannel.connect(Uri.parse(url));

      // ✅ CRÍTICO: Esperar a que la conexión se establezca físicamente antes de declarar el éxito.
      // Si la IP es inaccesible o el Firewall bloquea el puerto, esto lanzará un error que atrapará el catch.
      await _channel!.ready;

      // Configurar listeners
      _subscription = _channel!.stream.listen(
        _handleMessage,
        onError: _handleError,
        onDone: _handleDisconnect,
      );

      // Guardar configuración
      await _prefs?.setString(_serverIpKey, ip);
      await _prefs?.setString(_serverPortKey, port);
      serverIpNotifier.value = '$ip:$port';

      // Configurar ping periódico
      _startPingTimer();

      _isConnected = true;
      _isConnecting = false;
      connectionStatusNotifier.value = true;

      // Configurar la URL base del servidor para el VitrinaController
      VitrinaController.instance.setServerBaseUrl('$ip:$port');
      // Cargar datos iniciales de la vitrina
      VitrinaController.instance.fetchProductos();
      VitrinaController.instance.fetchLogo();

      developer.log('Conexión WebSocket establecida con éxito');
      return true;
    } catch (error) {
      _isConnecting = false;
      connectionErrorNotifier.value = 'Error de conexión: $error';
      developer.log('Error conectando WebSocket: $error');

      // Programar reconexión automática
      _scheduleReconnect();
      return false;
    }
  }

  /// Desconecta del servidor WebSocket
  void disconnect() {
    _stopPingTimer();
    _stopReconnectTimer();

    _subscription?.cancel();
    _subscription = null;

    _channel?.sink.close();
    _channel = null;

    _isConnected = false;
    _isConnecting = false;
    connectionStatusNotifier.value = false;
  }

  /// Envía un mensaje al servidor (serializado como JSON string para Node.js)
  void sendMessage(Map<String, dynamic> message) {
    if (_channel != null && _isConnected) {
      try {
        // ✅ CRÍTICO: Node.js espera un String JSON, no un objeto Dart
        final jsonString = json.encode(message);
        _channel!.sink.add(jsonString);
        developer.log('Mensaje enviado: ${message["type"]}');
      } catch (error) {
        developer.log('Error enviando mensaje: $error');
        _handleDisconnect();
      }
    } else {
      developer.log(
        '⚠️ No se pudo enviar "${message["type"]}": WebSocket no conectado',
      );
    }
  }

  /// Maneja mensajes entrantes del servidor
  void _handleMessage(dynamic message) {
    try {
      final data = message;
      final Map<String, dynamic> parsedData = data is String
          ? _jsonDecode(data)
          : Map<String, dynamic>.from(data);

      final type = parsedData['type'];
      final messageData = parsedData['data'] ?? {};

      developer.log('Mensaje WebSocket recibido: $type');

      switch (type) {
        case 'FULL_STATE':
          _handleFullState(messageData);
          break;

        case 'TICKET_ISSUED':
        case 'TICKET_CALLED':
        case 'TICKET_UPDATED':
          final areaId = messageData['areaId'];
          final currentTicket = messageData['currentTicket'];
          final lastTicket = messageData['lastTicket'];
          
          if (areaId != null && _queueManager != null) {
            final newAreas = List<dynamic>.from(_queueManager!.areasNotifier.value);
            final index = newAreas.indexWhere((a) => a['id'] == areaId);
            if (index != -1) {
              if (currentTicket != null) newAreas[index]['currentTicket'] = currentTicket;
              if (lastTicket != null) newAreas[index]['lastTicket'] = lastTicket;
              _queueManager!.areasNotifier.value = newAreas;
            }
          }
          break;

        case 'KIOSK_STATUS_CHANGED':
          _queueManager?.isKioskEnabledNotifier.value =
              messageData['kioskEnabled'];
          break;

        case 'PROMO_IMAGES_UPDATED':
          _queueManager?.promoImagesNotifier.value = List<String>.from(
            messageData['promoImages'],
          );
          break;

        case 'PUBLICIDAD_SECCIONES_UPDATED':
          _queueManager?.publicidadSeccionesNotifier.value = List<dynamic>.from(
            messageData['publicidadSecciones'],
          );
          break;

        case 'PUBLICIDAD_CONFIG_UPDATED':
          _queueManager?.publicidadConfigNotifier.value = Map<String, dynamic>.from(
            messageData['publicidadConfig'],
          );
          break;

        case 'QUEUE_RESET':
        case 'AREAS_UPDATED':
          if (messageData['areas'] != null) {
            _queueManager?.areasNotifier.value = List<dynamic>.from(messageData['areas']);
          }
          break;

        case 'COLORS_UPDATED':
          // Los colores se manejan a través del QueueManager
          // AppColors se actualizará desde el QueueManager
          break;

        case 'PRODUCTOS_UPDATED':
          if (messageData['productos'] != null) {
            VitrinaController.instance.updateProductosFromWebSocket(
              List<dynamic>.from(messageData['productos']),
            );
          }
          break;

        case 'LOGO_UPDATED':
          if (messageData['logoUrl'] != null) {
            VitrinaController.instance.updateLogoFromWebSocket(
              messageData['logoUrl'] as String,
            );
          }
          break;

        case 'TICKET_ID_CARD_SET':
          final ticketNumber = messageData['ticketNumber'];
          final idCard = messageData['idCard'];
          final currentMap = Map<int, String>.from(
            _queueManager?.ticketIdCardsNotifier.value ?? {},
          );
          currentMap[ticketNumber] = idCard;
          _queueManager?.ticketIdCardsNotifier.value = currentMap;
          break;

        case 'PONG':
          // Respuesta a ping, mantener conexión activa
          break;
      }
    } catch (error) {
      developer.log('Error procesando mensaje WebSocket: $error');
    }
  }

  /// Maneja el estado completo recibido del servidor
  void _handleFullState(Map<String, dynamic> data) {
    if (_queueManager == null) return;

    // Sincronizar estado local con el servidor
    if (data['areas'] != null) {
      _queueManager?.areasNotifier.value = List<dynamic>.from(data['areas']);
    }
    
    _queueManager?.isKioskEnabledNotifier.value = data['kioskEnabled'] ?? true;
    _queueManager?.apiEnabledNotifier.value = data['apiEnabled'] ?? false;
    _queueManager?.apiUrlNotifier.value = data['apiUrl'] ?? '';

    if (data['promoImages'] != null) {
      _queueManager?.promoImagesNotifier.value = List<String>.from(
        data['promoImages'],
      );
    }

    if (data['publicidadSecciones'] != null) {
      _queueManager?.publicidadSeccionesNotifier.value = List<dynamic>.from(
        data['publicidadSecciones'],
      );
    }

    if (data['publicidadConfig'] != null) {
      _queueManager?.publicidadConfigNotifier.value = Map<String, dynamic>.from(
        data['publicidadConfig'],
      );
    }

    if (data['colorsMap'] != null) {
      // Los colores se manejan a través del QueueManager
      // AppColors se actualizará desde el QueueManager
    }

    // Sincronizar productos de la vitrina digital
    if (data['productos'] != null) {
      VitrinaController.instance.updateProductosFromWebSocket(
        List<dynamic>.from(data['productos']),
      );
    }

    // Sincronizar logo de la tienda
    if (data['storeLogo'] != null) {
      VitrinaController.instance.updateLogoFromWebSocket(
        data['storeLogo'] as String,
      );
    }

    if (data['ticketIdCards'] != null) {
      final Map<String, dynamic> idCardsMap = Map<String, dynamic>.from(
        data['ticketIdCards'],
      );
      final Map<int, String> convertedMap = {};
      idCardsMap.forEach((key, value) {
        convertedMap[int.parse(key)] = value.toString();
      });
      _queueManager?.ticketIdCardsNotifier.value = convertedMap;
    }
  }

  /// Maneja errores de conexión
  void _handleError(dynamic error) {
    developer.log('Error en WebSocket: $error');
    connectionErrorNotifier.value = 'Error de conexión: $error';
    _handleDisconnect();
  }

  /// Maneja desconexión
  void _handleDisconnect() {
    developer.log('WebSocket desconectado');
    _isConnected = false;
    connectionStatusNotifier.value = false;

    // Programar reconexión automática
    _scheduleReconnect();
  }

  /// Programa reconexión automática
  void _scheduleReconnect() {
    _stopReconnectTimer();

    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      final parts = serverIpNotifier.value.split(':');
      // ✅ CORRECCIÓN: usar first/last de la lista, no extensión de String
      final currentIp = parts.isNotEmpty ? parts.first : null;
      final currentPort = parts.length > 1 ? parts.last : (kIsWeb ? '' : '3005');

      if (currentIp != null && currentIp.isNotEmpty) {
        developer.log('Intentando reconexión a $currentIp:$currentPort...');
        connect(currentIp, currentPort);
      }
    });
  }

  /// Detiene el timer de reconexión
  void _stopReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  /// Inicia el timer de ping para mantener la conexión activa
  void _startPingTimer() {
    _stopPingTimer();

    _pingTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_isConnected && _channel != null) {
        sendMessage({'type': 'PING'});
      }
    });
  }

  /// Detiene el timer de ping
  void _stopPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = null;
  }

  /// Métodos de negocio para enviar eventos al servidor

  void issueNewTicket(String areaId) {
    sendMessage({
      'type': 'ISSUE_NEW_TICKET',
      'data': {'areaId': areaId},
    });
  }

  void callNextTicket(String areaId) {
    sendMessage({
      'type': 'CALL_NEXT_TICKET',
      'data': {'areaId': areaId},
    });
  }

  void setCurrentTicket(String areaId, int newTicketNumber) {
    sendMessage({
      'type': 'SET_CURRENT_TICKET',
      'data': {
        'areaId': areaId,
        'newTicketNumber': newTicketNumber
      },
    });
  }

  void setKioskEnabled(String areaId, bool enabled) {
    sendMessage({
      'type': 'SET_KIOSK_ENABLED',
      'data': {
        'areaId': areaId,
        'enabled': enabled
      },
    });
  }

  void updatePromoImages(List<String> newUrls) {
    sendMessage({
      'type': 'UPDATE_PROMO_IMAGES',
      'data': {'newUrls': newUrls},
    });
  }

  void updatePublicidadSecciones(List<dynamic> secciones) {
    sendMessage({
      'type': 'UPDATE_PUBLICIDAD_SECCIONES',
      'data': {'publicidadSecciones': secciones},
    });
  }

  void updatePublicidadConfig(Map<String, dynamic> config) {
    sendMessage({
      'type': 'UPDATE_PUBLICIDAD_CONFIG',
      'data': {'publicidadConfig': config},
    });
  }

  void updateApiConfig(String areaId, bool enabled, String url) {
    sendMessage({
      'type': 'UPDATE_API_CONFIG',
      'data': {
        'areaId': areaId,
        'apiEnabled': enabled,
        'apiUrl': url
      },
    });
  }

  void resetQueue([String? areaId]) {
    sendMessage({
      'type': 'RESET_QUEUE',
      'data': areaId != null ? {'areaId': areaId} : null,
    });
  }

  void addArea(Map<String, dynamic> area) {
    sendMessage({
      'type': 'ADD_AREA',
      'data': {'area': area},
    });
  }

  void updateArea(Map<String, dynamic> area) {
    sendMessage({
      'type': 'UPDATE_AREA',
      'data': {'area': area},
    });
  }

  void deleteArea(String areaId) {
    sendMessage({
      'type': 'DELETE_AREA',
      'data': {'areaId': areaId},
    });
  }

  void updateColors(Map<String, String> colorsMap) {
    sendMessage({
      'type': 'UPDATE_COLORS',
      'data': {'colorsMap': colorsMap},
    });
  }

  void setTicketIdCard(String areaId, int ticketNumber, String idCard) {
    sendMessage({
      'type': 'SET_TICKET_ID_CARD',
      'data': {
        'areaId': areaId,
        'ticketNumber': ticketNumber,
        'idCard': idCard
      },
    });
  }

  /// Verifica si hay una IP de servidor configurada
  bool hasServerConfig() {
    return serverIpNotifier.value.isNotEmpty;
  }

  /// Obtiene la IP del servidor configurada
  String getServerIp() {
    return serverIpNotifier.value;
  }

  /// Limpia la configuración del servidor
  Future<void> clearServerConfig() async {
    await _prefs?.remove(_serverIpKey);
    await _prefs?.remove(_serverPortKey);
    serverIpNotifier.value = '';
    disconnect();
  }

  /// Intenta reconectar si hay una IP configurada pero no hay conexión
  Future<bool> tryReconnect() async {
    final parts = serverIpNotifier.value.split(':');
    final currentIp = parts.isNotEmpty ? parts.first : null;
    final currentPort = parts.length > 1 ? parts.last : (kIsWeb ? '' : '3005');

    if (currentIp != null &&
        currentIp.isNotEmpty &&
        !_isConnected &&
        !_isConnecting) {
      developer.log(
        'Intentando reconexión automática a $currentIp:$currentPort',
      );
      return await connect(currentIp, currentPort);
    }
    return false;
  }

  /// Verifica el estado de conexión
  bool get isConnected => _isConnected;

  /// Verifica si está conectando
  bool get isConnecting => _isConnecting;

  /// Verifica si el servicio está inicializado
  bool get isInitialized => _isInitialized;
}

// Helper para JSON
Map<String, dynamic> _jsonDecode(String source) =>
    Map<String, dynamic>.from(json.decode(source));
