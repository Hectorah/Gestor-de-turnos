import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:developer' as developer;
import 'package:wakelock_plus/wakelock_plus.dart';

import 'core/services/queue_manager.dart';
import 'core/services/role_service.dart';
import 'core/services/websocket_service.dart';
import 'features/control_panel/presentation/control_panel_screen.dart';
import 'features/ip_configuration/presentation/ip_configuration_screen.dart';
import 'features/kiosk/presentation/kiosk_screen.dart';
import 'features/led_display/presentation/led_display_screen.dart';
import 'features/role_selection/presentation/role_selection_screen.dart';
import 'features/publicidad/presentation/publicidad_screen.dart';
import 'theme/app_theme.dart';
import 'theme/app_colors.dart';

void main() async {
  // Garantiza que los bindings de Flutter estén listos
  WidgetsFlutterBinding.ensureInitialized();
  WakelockPlus.enable();

  // Configura el sistema inmersivo persistente para ocultar barras del sistema
  // Sigue la restricción técnica del protocolo para interfaces limpias en TV/Kiosco
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Forza la orientación a Landscape si es TV Box o Portrait si es Celular es buena práctica,
  // pero mantendremos flexibilidad responsiva para que el mismo APK funcione adaptándose.

  // Inicialización de servicios con SharedPreferences
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  // Inicializa la paleta de colores persistida
  AppColors.instance.initialize(prefs);

  final RoleService roleService = RoleService(prefs);
  final QueueManager queueManager = QueueManager(prefs);
  final WebSocketService webSocketService = WebSocketService.instance;

  // Inicializar WebSocket service
  webSocketService.initialize(queueManager: queueManager, prefs: prefs);

  runApp(
    MyApp(
      roleService: roleService,
      queueManager: queueManager,
      webSocketService: webSocketService,
    ),
  );
}

class MyApp extends StatefulWidget {
  final RoleService roleService;
  final QueueManager queueManager;
  final WebSocketService webSocketService;

  const MyApp({
    super.key,
    required this.roleService,
    required this.queueManager,
    required this.webSocketService,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    switch (state) {
      case AppLifecycleState.resumed:
        // App vuelve al primer plano - intentar reconectar
        developer.log(
          'App vuelve al primer plano - intentando reconectar WebSocket',
        );
        _tryReconnect();
        break;
      case AppLifecycleState.paused:
        // App va a segundo plano
        developer.log('App va a segundo plano');
        // No desconectamos para mantener la conexión activa si es posible
        break;
      case AppLifecycleState.inactive:
        // App está inactiva
        break;
      case AppLifecycleState.detached:
        // App está cerrada
        developer.log('App cerrada - desconectando WebSocket');
        widget.webSocketService.disconnect();
        break;
      case AppLifecycleState.hidden:
        // App está oculta (nuevo estado en Flutter 3.0+)
        break;
    }
  }

  void _tryReconnect() {
    if (!widget.webSocketService.isConnected) {
      developer.log('Intentando reconexión automática...');
      widget.webSocketService.tryReconnect();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determina la pantalla de inicio según la configuración del servidor
    Widget homeScreen;
    DeviceRole? activeRole;

    if (!widget.webSocketService.hasServerConfig()) {
      // Mostrar pantalla de configuración de IP si no hay servidor configurado
      homeScreen = IpConfigurationScreen(
        roleService: widget.roleService,
        queueManager: widget.queueManager,
      );
    } else {
      // Si hay servidor configurado, verificar el rol persistido
      activeRole = widget.roleService.getSelectedRole();

      if (activeRole != null) {
        switch (activeRole) {
          case DeviceRole.kiosk:
            homeScreen = KioskScreen(
              roleService: widget.roleService,
              queueManager: widget.queueManager,
            );
            break;
          case DeviceRole.led:
            homeScreen = LedDisplayScreen(
              roleService: widget.roleService,
              queueManager: widget.queueManager,
            );
            break;
          case DeviceRole.control:
            homeScreen = ControlPanelScreen(
              roleService: widget.roleService,
              queueManager: widget.queueManager,
            );
            break;
          case DeviceRole.publicidad:
            homeScreen = PublicidadScreen(
              roleService: widget.roleService,
              queueManager: widget.queueManager,
            );
            break;
        }
      } else {
        homeScreen = RoleSelectionScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        );
      }
    }

    return ValueListenableBuilder<int>(
      valueListenable: AppColors.themeNotifier,
      builder: (context, _, __) {
        return MaterialApp(
          title: 'Turnero - Gestor de Turnos',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          // Se utiliza tema oscuro global solo si el rol asignado de arranque es el visor LED
          themeMode: activeRole == DeviceRole.led
              ? ThemeMode.dark
              : ThemeMode.light,
          home: homeScreen,
        );
      },
    );
  }
}
