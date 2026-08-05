import 'package:flutter/material.dart';
import '../../../core/services/role_service.dart';
import '../../../core/services/queue_manager.dart';
import '../../../core/services/websocket_service.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/dynamic_store_logo.dart';
import '../../ip_configuration/presentation/ip_configuration_screen.dart';
import '../../kiosk/presentation/kiosk_screen.dart';
import '../../led_display/presentation/led_display_screen.dart';
import '../../control_panel/presentation/control_panel_screen.dart';
import '../../publicidad/presentation/publicidad_screen.dart';

/// Pantalla inicial para configurar el rol del dispositivo si no existe ninguno persistido.
class RoleSelectionScreen extends StatefulWidget {
  final RoleService roleService;
  final QueueManager queueManager;

  const RoleSelectionScreen({
    super.key,
    required this.roleService,
    required this.queueManager,
  });

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  final WebSocketService _webSocketService = WebSocketService();
  bool _isLongPressing = false;

  @override
  void initState() {
    super.initState();
    _webSocketService.initialize(
      queueManager: widget.queueManager,
      prefs: widget.roleService.prefs,
    );
  }

  /// Guarda el rol seleccionado y navega a la pantalla correspondiente.
  void _selectRole(BuildContext context, DeviceRole role) async {
    await widget.roleService.saveRole(role);
    if (!context.mounted) return;

    // Navega a la pantalla correspondiente reemplazando la actual
    Widget nextScreen;
    switch (role) {
      case DeviceRole.kiosk:
        nextScreen = KioskScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        );
        break;
      case DeviceRole.led:
        nextScreen = LedDisplayScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        );
        break;
      case DeviceRole.control:
        nextScreen = ControlPanelScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        );
        break;
      case DeviceRole.publicidad:
        nextScreen = PublicidadScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        );
        break;
    }

    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => nextScreen));
  }

  /// Maneja el long press en el título para limpiar la configuración
  void _handleTitleLongPress() async {
    setState(() {
      _isLongPressing = true;
    });

    await Future.delayed(const Duration(milliseconds: 500));

    if (mounted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restablecer configuración'),
          content: const Text(
            '¿Deseas limpiar la IP del servidor y volver a configurarla?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Restablecer'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        await _webSocketService.clearServerConfig();

        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => IpConfigurationScreen(
                roleService: widget.roleService,
                queueManager: widget.queueManager,
              ),
            ),
          );
        }
      }
    }

    if (mounted) {
      setState(() {
        _isLongPressing = false;
      });
    }
  }

  /// Navega a la pantalla de configuración de IP
  void _navigateToIpConfig() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => IpConfigurationScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Diseño responsivo basado en las dimensiones de la pantalla
    final double padding = context.isTabletOrTv ? context.wp(5) : context.wp(6);
    final double spacing = context.isTabletOrTv
        ? context.hp(3)
        : context.hp(2.5);
    final double maxCardWidth = context.isTabletOrTv
        ? context.wp(26)
        : double.infinity;
    final double logoHeight = context.isTabletOrTv
        ? context.hp(8.5)
        : context.hp(6.5);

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
                  // 1. CABECERA: Logos reales en el centro uno al lado del otro
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DynamicStoreLogo(
                        height: logoHeight,
                        borderRadius: context.sp(1.0),
                      ),
                      SizedBox(width: context.wp(4.0)),
                      _buildAssetLogo(
                        context: context,
                        path: 'assets/logos/logo_klk.png',
                        height: logoHeight,
                        borderRadius: context.sp(1.0),
                      ),
                    ],
                  ),
                  SizedBox(height: context.hp(2.5)),
                  GestureDetector(
                    onLongPress: _handleTitleLongPress,
                    child: Text(
                      'GESTOR DE TURNOS',
                      style: TextStyle(
                        fontSize: context.isTabletOrTv
                            ? context.sp(3.0)
                            : context.sp(5.5),
                        fontWeight: FontWeight.w900,
                        color: _isLongPressing
                            ? AppColors.accent
                            : AppColors.primary,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ),
                  Text(
                    'Seleccione el rol de este dispositivo para iniciar',
                    style: TextStyle(
                      fontSize: context.isTabletOrTv
                          ? context.sp(1.6)
                          : context.sp(3.2),
                      color: AppColors.kioskTextSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  // Información de conexión
                  SizedBox(height: context.hp(1.0)),
                  _buildConnectionInfo(context),

                  SizedBox(height: spacing * 1.8),

                  // Contenedor de las tarjetas de selección
                  context.isTabletOrTv
                      ? Wrap(
                          alignment: WrapAlignment.center,
                          spacing: context.wp(2.0),
                          runSpacing: context.hp(2.0),
                          children: _buildRoleCards(context, maxCardWidth),
                        )
                      : Column(
                          children: _buildRoleCards(context, maxCardWidth),
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Genera las tres tarjetas de roles disponibles.
  List<Widget> _buildRoleCards(BuildContext context, double maxWidth) {
    final double cardPadding = context.sp(2.5);
    final double verticalMargin = context.isTabletOrTv ? 0.0 : context.hp(1.5);
    final double horizontalMargin = context.isTabletOrTv
        ? context.wp(1.2)
        : 0.0;

    return [
      _buildCard(
        context: context,
        title: 'Kiosco Digital',
        subtitle: 'Para registro de clientes y emisión de tickets.',
        icon: Icons.touch_app_rounded,
        accentColor: AppColors.primary,
        role: DeviceRole.kiosk,
        width: maxWidth,
        cardPadding: cardPadding,
        vMargin: verticalMargin,
        hMargin: horizontalMargin,
      ),
      _buildCard(
        context: context,
        title: 'Visor LED (TV)',
        subtitle: 'Pantalla informativa de turnos para clientes en local.',
        icon: Icons.tv_rounded,
        accentColor: AppColors.accent,
        role: DeviceRole.led,
        width: maxWidth,
        cardPadding: cardPadding,
        vMargin: verticalMargin,
        hMargin: horizontalMargin,
      ),
      _buildCard(
        context: context,
        title: 'Panel de Control',
        subtitle: 'Control del personal del mostrador para llamar turnos.',
        icon: Icons.support_agent_rounded,
        accentColor: AppColors.controlButtonBg,
        role: DeviceRole.control,
        width: maxWidth,
        cardPadding: cardPadding,
        vMargin: verticalMargin,
        hMargin: horizontalMargin,
      ),
      _buildCard(
        context: context,
        title: 'Publicidad',
        subtitle: 'Secciones y carruseles publicitarios por categoría.',
        icon: Icons.storefront_rounded,
        accentColor: AppColors.success, // o cualquier otro color de AppColors
        role: DeviceRole.publicidad,
        width: maxWidth,
        cardPadding: cardPadding,
        vMargin: verticalMargin,
        hMargin: horizontalMargin,
      ),
    ];
  }

  /// Construye una tarjeta de selección individual.
  Widget _buildCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required DeviceRole role,
    required double width,
    required double cardPadding,
    required double vMargin,
    required double hMargin,
  }) {
    return Container(
      width: width,
      margin: EdgeInsets.symmetric(vertical: vMargin, horizontal: hMargin),
      child: Card(
        elevation: 3,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.sp(2.5)),
          side: BorderSide(
            color: AppColors.kioskCardBorder,
            width: context.sp(0.15),
          ),
        ),
        child: InkWell(
          onTap: () => _selectRole(context, role),
          borderRadius: BorderRadius.circular(context.sp(2.5)),
          child: Padding(
            padding: EdgeInsets.all(cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Contenedor decorativo del Icono
                Container(
                  padding: EdgeInsets.all(context.sp(2.0)),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: context.isTabletOrTv
                        ? context.sp(4.5)
                        : context.sp(8.0),
                    color: accentColor,
                  ),
                ),
                SizedBox(height: context.hp(1.8)),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: context.isTabletOrTv
                        ? context.sp(2.0)
                        : context.sp(3.8),
                    fontWeight: FontWeight.bold,
                    color: AppColors.kioskTextPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: context.hp(0.8)),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: context.isTabletOrTv
                        ? context.sp(1.4)
                        : context.sp(2.6),
                    color: AppColors.kioskTextSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Construye los logotipos desde assets garantizando simetría y resolución.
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
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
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

  /// Construye el widget de información de conexión
  Widget _buildConnectionInfo(BuildContext context) {
    final serverIp = _webSocketService.getServerIp();
    final isConnected = _webSocketService.isConnected;
    final isConnecting = _webSocketService.isConnecting;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.wp(3.0),
        vertical: context.hp(1.0),
      ),
      decoration: BoxDecoration(
        color: AppColors.kioskBackground.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(context.sp(1.5)),
        border: Border.all(color: AppColors.kioskCardBorder, width: 1),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isConnected ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                color: isConnected ? AppColors.success : AppColors.error,
                size: context.sp(2.0),
              ),
              SizedBox(width: context.wp(1.0)),
              Text(
                isConnecting
                    ? 'Conectando...'
                    : isConnected
                    ? 'Conectado'
                    : 'Desconectado',
                style: TextStyle(
                  color: isConnecting
                      ? AppColors.primary
                      : isConnected
                      ? AppColors.success
                      : AppColors.error,
                  fontSize: context.sp(1.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          SizedBox(height: context.hp(0.5)),
          Text(
            'Servidor: $serverIp',
            style: TextStyle(
              color: AppColors.kioskTextSecondary,
              fontSize: context.sp(1.6),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: context.hp(0.5)),
          GestureDetector(
            onTap: _navigateToIpConfig,
            child: Text(
              'Cambiar configuración',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: context.sp(1.6),
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
