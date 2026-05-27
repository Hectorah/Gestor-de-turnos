import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/queue_manager.dart';
import '../../../core/services/role_service.dart';
import '../../../core/services/websocket_service.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../theme/app_colors.dart';
import '../../role_selection/presentation/role_selection_screen.dart';

/// Pantalla para configurar la IP del servidor WebSocket local
class IpConfigurationScreen extends StatefulWidget {
  final RoleService roleService;
  final QueueManager queueManager;

  const IpConfigurationScreen({
    super.key,
    required this.roleService,
    required this.queueManager,
  });

  @override
  State<IpConfigurationScreen> createState() => _IpConfigurationScreenState();
}

class _IpConfigurationScreenState extends State<IpConfigurationScreen> {
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _portController = TextEditingController();
  final WebSocketService _webSocketService = WebSocketService.instance;
  bool _isConnecting = false;
  String _connectionError = '';
  String _connectionStatus = '';

  @override
  void initState() {
    super.initState();
    _portController.text = '3005';
    
    // Pre-cargar IP local común
    _ipController.text = '192.168.1.';
    
    // Inicializar WebSocket service si no está inicializado
    if (!_webSocketService.isInitialized) {
      _webSocketService.initialize(
        queueManager: widget.queueManager,
        prefs: widget.roleService.prefs,
      );
    }
  }

  @override
  void dispose() {
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  /// Intenta conectar al servidor WebSocket
  Future<void> _connectToServer() async {
    if (_isConnecting) return;
    
    final ip = _ipController.text.trim();
    final port = _portController.text.trim();
    
    if (ip.isEmpty) {
      setState(() {
        _connectionError = 'Por favor ingresa la IP del servidor';
      });
      return;
    }
    
    if (port.isEmpty) {
      setState(() {
        _connectionError = 'Por favor ingresa el puerto del servidor';
      });
      return;
    }
    
    setState(() {
      _isConnecting = true;
      _connectionError = '';
      _connectionStatus = 'Conectando...';
    });
    
    final success = await _webSocketService.connect(ip, port);
    
    if (success) {
      // Esperar un momento para asegurar la conexión
      await Future.delayed(const Duration(seconds: 1));
      
      // Navegar a la pantalla de selección de roles
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => RoleSelectionScreen(
              roleService: widget.roleService,
              queueManager: widget.queueManager,
            ),
          ),
        );
      }
    } else {
      setState(() {
        _isConnecting = false;
        _connectionStatus = 'Error de conexión';
      });
    }
  }

  /// Valida si el formato de IP es válido
  bool _isValidIp(String ip) {
    final ipRegex = RegExp(r'^(\d{1,3}\.){3}\d{1,3}$');
    if (!ipRegex.hasMatch(ip)) return false;
    
    final parts = ip.split('.');
    for (final part in parts) {
      final num = int.tryParse(part);
      if (num == null || num < 0 || num > 255) return false;
    }
    
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final double padding = context.isTabletOrTv ? context.wp(5) : context.wp(6);
    final double spacing = context.isTabletOrTv ? context.hp(3) : context.hp(2.5);
    final double logoHeight = context.isTabletOrTv ? context.hp(8.5) : context.hp(6.5);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFECEFF1)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(padding),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 1. CABECERA: Logos
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildAssetLogo(
                        context: context,
                        path: 'assets/logos/carni.jpg',
                        height: logoHeight,
                        borderRadius: context.sp(1.0),
                      ),
                      SizedBox(width: context.wp(4.0)),
                      _buildAssetLogo(
                        context: context,
                        path: 'assets/logos/logo-klk.png',
                        height: logoHeight,
                        borderRadius: context.sp(1.0),
                      ),
                    ],
                  ),
                  SizedBox(height: context.hp(2.5)),
                  
                  // 2. Título
                  Text(
                    'CONFIGURACIÓN DE RED',
                    style: TextStyle(
                      fontSize: context.isTabletOrTv ? context.sp(3.0) : context.sp(5.5),
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: 2.0,
                    ),
                  ),
                  SizedBox(height: context.hp(1.0)),
                  Text(
                    'Ingresa la IP del servidor local para sincronizar dispositivos',
                    style: TextStyle(
                      fontSize: context.isTabletOrTv ? context.sp(1.6) : context.sp(3.2),
                      color: AppColors.kioskTextSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: spacing * 1.5),

                  // 3. Tarjeta de configuración
                  Card(
                    elevation: 3,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(context.sp(2.5)),
                      side: BorderSide(
                        color: AppColors.kioskCardBorder,
                        width: context.sp(0.15),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(context.sp(3.0)),
                      child: Column(
                        children: [
                          // Icono de red
                          Container(
                            padding: EdgeInsets.all(context.sp(2.0)),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.wifi_rounded,
                              size: context.isTabletOrTv ? context.sp(4.5) : context.sp(8.0),
                              color: AppColors.primary,
                            ),
                          ),
                          SizedBox(height: context.hp(2.0)),

                          // Campo de IP
                          TextField(
                            controller: _ipController,
                            decoration: InputDecoration(
                              labelText: 'IP del Servidor',
                              hintText: 'Ej: 192.168.1.10',
                              prefixIcon: Icon(Icons.computer_rounded, color: AppColors.primary),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(context.sp(1.5)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(context.sp(1.5)),
                                borderSide: BorderSide(color: AppColors.primary, width: 2),
                              ),
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9\.]')),
                            ],
                            onChanged: (_) {
                              setState(() {
                                _connectionError = '';
                              });
                            },
                          ),
                          SizedBox(height: context.hp(1.5)),

                          // Campo de Puerto
                          TextField(
                            controller: _portController,
                            decoration: InputDecoration(
                              labelText: 'Puerto',
                              hintText: 'Ej: 3005',
                              prefixIcon: Icon(Icons.numbers_rounded, color: AppColors.primary),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(context.sp(1.5)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(context.sp(1.5)),
                                borderSide: BorderSide(color: AppColors.primary, width: 2),
                              ),
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) {
                              setState(() {
                                _connectionError = '';
                              });
                            },
                          ),
                          SizedBox(height: context.hp(2.0)),

                          // Mensajes de estado
                          if (_connectionStatus.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(bottom: context.hp(1.0)),
                              child: Text(
                                _connectionStatus,
                                style: TextStyle(
                                  color: _connectionStatus.contains('Error') 
                                      ? AppColors.error 
                                      : AppColors.primary,
                                  fontSize: context.sp(2.0),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),

                          if (_connectionError.isNotEmpty)
                            Padding(
                              padding: EdgeInsets.only(bottom: context.hp(1.0)),
                              child: Text(
                                _connectionError,
                                style: TextStyle(
                                  color: AppColors.error,
                                  fontSize: context.sp(2.0),
                                ),
                              ),
                            ),

                          // Botón de conexión
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _isConnecting ? null : _connectToServer,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(
                                  vertical: context.hp(2.0),
                                  horizontal: context.wp(4.0),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(context.sp(1.5)),
                                ),
                                elevation: 2,
                              ),
                              child: _isConnecting
                                  ? Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: context.sp(2.0),
                                          height: context.sp(2.0),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        ),
                                        SizedBox(width: context.wp(2.0)),
                                        Text(
                                          'Conectando...',
                                          style: TextStyle(
                                            fontSize: context.sp(2.2),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      'CONECTAR',
                                      style: TextStyle(
                                        fontSize: context.sp(2.2),
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                            ),
                          ),
                          SizedBox(height: context.hp(1.0)),

                          // Información de ayuda
                          Container(
                            padding: EdgeInsets.all(context.sp(2.0)),
                            decoration: BoxDecoration(
                              color: AppColors.kioskBackground.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(context.sp(1.5)),
                              border: Border.all(
                                color: AppColors.kioskCardBorder,
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      color: AppColors.primary,
                                      size: context.sp(2.0),
                                    ),
                                    SizedBox(width: context.wp(1.0)),
                                    Text(
                                      'Instrucciones:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary,
                                        fontSize: context.sp(2.0),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: context.hp(0.5)),
                                Text(
                                  '1. En tu PC, ejecuta el servidor Node.js\n'
                                  '2. Anota la IP local que muestra el servidor\n'
                                  '3. Ingresa la IP y puerto (ej: 192.168.1.10:3005)\n'
                                  '4. Todos los dispositivos deben usar la misma IP',
                                  style: TextStyle(
                                    color: AppColors.kioskTextSecondary,
                                    fontSize: context.sp(1.8),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Construye los logotipos desde assets
  Widget _buildAssetLogo({
    required BuildContext context,
    required String path,
    required double height,
    required double borderRadius,
  }) {
    return Container(
      height: height,
      width: height * 1.25,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          path,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Center(
              child: Icon(
                Icons.image_not_supported_rounded,
                color: AppColors.primary,
                size: height * 0.45,
              ),
            );
          },
        ),
      ),
    );
  }
}