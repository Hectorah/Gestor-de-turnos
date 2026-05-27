import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import '../../../core/services/role_service.dart';
import '../../../core/services/queue_manager.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../theme/app_colors.dart';
import '../../role_selection/presentation/role_selection_screen.dart';

/// Pantalla 3: Panel de Control (Personal del Mostrador).
/// Rediseñado de acuerdo al diseño premium de la plantilla React con ajustes de UI para mostrador.
class ControlPanelScreen extends StatefulWidget {
  final RoleService roleService;
  final QueueManager queueManager;

  const ControlPanelScreen({
    super.key,
    required this.roleService,
    required this.queueManager,
  });

  @override
  State<ControlPanelScreen> createState() => _ControlPanelScreenState();
}

class _ControlPanelScreenState extends State<ControlPanelScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _manualTicketController = TextEditingController();
  final TextEditingController _carouselUrlsController = TextEditingController();
  late final AnimationController _btnAnimController;
  bool _isCalling = false;

  @override
  void initState() {
    super.initState();
    // Pre-carga las URLs del carrusel actuales separadas por comas
    _carouselUrlsController.text = widget.queueManager.promoImagesNotifier.value
        .join(', ');

    _btnAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.95,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _manualTicketController.dispose();
    _carouselUrlsController.dispose();
    _btnAnimController.dispose();
    super.dispose();
  }

  /// Incrementa el turno y genera feedback físico y animación de botón
  void _handleCallNext(BuildContext context) {
    if (_isCalling) return;

    setState(() {
      _isCalling = true;
    });
    _btnAnimController.reverse();

    Future.delayed(const Duration(milliseconds: 150), () {
      _btnAnimController.forward();
      final bool advanced = widget.queueManager.callNextTicket();

      setState(() {
        _isCalling = false;
      });

      if (advanced) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.vibrate();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No hay más clientes en espera en la cola',
              style: TextStyle(
                fontSize: context.isTabletOrTv
                    ? context.sp(1.6)
                    : context.sp(2.8),
                fontWeight: FontWeight.bold,
                color: AppColors.white,
              ),
              textAlign: TextAlign.center,
            ),
            backgroundColor: const Color(0xFFD32F2F),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: EdgeInsets.all(context.sp(2.0)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    });
  }

  /// Cambia manualmente el turno actual al número ingresado (Botón de pánico).
  void _handleManualCall(BuildContext context) {
    final String val = _manualTicketController.text.trim();
    if (val.isEmpty) return;
    final int? ticketNum = int.tryParse(val);
    if (ticketNum == null || ticketNum < 0 || ticketNum > 99) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingrese un número de turno válido (1-99)'),
        ),
      );
      return;
    }

    widget.queueManager.setCurrentTicket(ticketNum);
    _manualTicketController.clear();
    FocusScope.of(context).unfocus();
    HapticFeedback.heavyImpact();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Turno forzado manualmente al número $ticketNum'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  /// Actualiza las imágenes del carrusel de la TV.
  void _handleUpdateCarousel(BuildContext context) {
    final String text = _carouselUrlsController.text.trim();
    final List<String> urls = text
        .split(',')
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .toList();

    widget.queueManager.updatePromoImages(urls);
    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Carrusel de TV actualizado en tiempo real'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  /// Abre un diálogo con el selector de color
  void _openColorPicker(BuildContext context, bool isPrimary) {
    Color currentColor = isPrimary ? AppColors.primary : AppColors.accent;
    Color selectedColor = currentColor;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            isPrimary
                ? 'Seleccionar Color Primario'
                : 'Seleccionar Color de Acento',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.controlTextPrimary,
            ),
          ),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: currentColor,
              onColorChanged: (color) {
                selectedColor = color;
              },
              pickerAreaHeightPercent: 0.8,
              enableAlpha: false,
              displayThumbColor: true,
              paletteType: PaletteType.hsv,
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(
                'CANCELAR',
                style: TextStyle(color: AppColors.kioskTextSecondary),
              ),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
              ),
              child: const Text('GUARDAR Y APLICAR'),
              onPressed: () {
                final String hexStr =
                    '#${selectedColor.toARGB32().toRadixString(16).substring(2)}';
                final Map<String, String> hexMap = isPrimary
                    ? {'primaryColor': hexStr}
                    : {'accentColor': hexStr};

                AppColors.instance.updateFromMap(hexMap);
                Navigator.of(context).pop();
                HapticFeedback.mediumImpact();

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      'Diseño actualizado en vivo vía WebSockets',
                    ),
                    backgroundColor: AppColors.success,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  void _handleApplyPresetPalette(
    BuildContext context,
    Map<String, String> palette,
  ) {
    AppColors.instance.updateFromMap(palette);
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Paleta preestablecida aplicada en vivo'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _handleResetQueue(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Reiniciar Cola'),
          content: const Text(
            '¿Está seguro de que desea reiniciar la numeración de los turnos a cero?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCELAR'),
            ),
            TextButton(
              onPressed: () {
                widget.queueManager.resetQueue();
                Navigator.pop(context);
                HapticFeedback.heavyImpact();
              },
              child: Text(
                'REINICIAR',
                style: TextStyle(color: AppColors.error),
              ),
            ),
          ],
        );
      },
    );
  }

  void _resetDeviceRole(BuildContext context) async {
    HapticFeedback.heavyImpact();
    await widget.roleService.clearRole();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => RoleSelectionScreen(
          roleService: widget.roleService,
          queueManager: widget.queueManager,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(
          0xFFF2F2F2,
        ), // Fondo gris claro de la plantilla
        appBar: AppBar(
          backgroundColor: const Color(
            0xFFD32F2F,
          ), // Cabecera roja de la plantilla
          elevation: 4,
          iconTheme: const IconThemeData(color: Colors.white),
          title: GestureDetector(
            onLongPress: () => _resetDeviceRole(context),
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.support_agent_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PANEL DE CONTROL',
                      style: TextStyle(
                        fontSize: context.isTabletOrTv
                            ? context.sp(1.3)
                            : context.sp(2.2),
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const Text(
                      'Carnicería — Mostrador 1',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorWeight: 3.0,
            tabs: [
              Tab(icon: Icon(Icons.campaign_rounded), text: 'OPERACIÓN'),
              Tab(
                icon: Icon(Icons.settings_rounded),
                text: 'GESTIÓN COMERCIAL',
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              // ----------------------------------------------------
              // PESTAÑA 1: OPERACIÓN DIARIA (PREMIUM OPTIMIZADA)
              // ----------------------------------------------------
              _buildOperationTab(context),

              // ----------------------------------------------------
              // PESTAÑA 2: GESTIÓN COMERCIAL Y CONFIGURACIÓN
              // ----------------------------------------------------
              _buildCommercialTab(context),
            ],
          ),
        ),
      ),
    );
  }

  // Constructor de la pestaña de Operación Diaria (Estilo React Premium)
  Widget _buildOperationTab(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.queueManager.currentTicketNotifier,
      builder: (context, currentTicket, _) {
        return ValueListenableBuilder<int>(
          valueListenable: widget.queueManager.lastTicketNotifier,
          builder: (context, lastTicket, _) {
            final int pending = (lastTicket >= currentTicket)
                ? (lastTicket - currentTicket)
                : (99 - currentTicket + lastTicket);

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 14.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Tarjeta Atendiendo Actualmente (Totalmente Centrada)
                  Card(
                    color: Colors.white,
                    elevation: 3,
                    shadowColor: Colors.black12,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(22.0),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.center, // Centrado
                        children: [
                          const Text(
                            'ATENDIENDO ACTUALMENTE AL NÚMERO',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFBBBBBB),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            currentTicket.toString().padLeft(2, '0'),
                            style: const TextStyle(
                              color: Color(0xFFD32F2F),
                              fontSize: 84,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'Clientes en espera: ',
                                style: TextStyle(
                                  color: Color(0xFF888888),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                pending.toString(),
                                style: const TextStyle(
                                  color: Color(0xFF111111),
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Barra de progreso horizontal
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: lastTicket > 0
                                  ? (currentTicket / 99)
                                  : 0.0,
                              minHeight: 5.0,
                              backgroundColor: const Color(0xFFF0F0F0),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFFD32F2F),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // 2. Tarjeta Única de Atendidos Hoy (Ocupa todo el ancho sin tiempo prom.)
                  _buildMiniStatCard(
                    'ATENDIDOS HOY',
                    (currentTicket > 0 ? currentTicket - 1 : 0).toString(),
                  ),
                  const SizedBox(height: 18),

                  // 3. BOTÓN MASIVO ACCIÓN LLAMAR SIGUIENTE (Llamativos colores de la plantilla)
                  ScaleTransition(
                    scale: _btnAnimController,
                    child: SizedBox(
                      height: context.isTabletOrTv
                          ? context.hp(35)
                          : context.hp(26),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pending == 0
                              ? const Color(0xFFA5A5A5)
                              : _isCalling
                              ? const Color(0xFF1B5E20)
                              : const Color(0xFF2E7D32),
                          foregroundColor: Colors.white,
                          elevation: pending == 0 ? 0 : 6,
                          shadowColor: const Color(
                            0xFF2E7D32,
                          ).withValues(alpha: 0.35),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 24,
                            horizontal: 16,
                          ),
                        ),
                        onPressed: pending == 0
                            ? null
                            : () => _handleCallNext(context),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 70,
                              height: 70,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.skip_next_rounded,
                                size: 36,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _isCalling
                                  ? 'LLAMANDO...'
                                  : pending == 0
                                  ? 'SIN TURNOS'
                                  : 'LLAMAR\nSIGUIENTE',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                                height: 1.15,
                              ),
                            ),
                            if (pending > 0 && !_isCalling) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Turno #${(currentTicket % 99) + 1} → Mostrador 1',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 4. Controles de Emergencia
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(
                        color: Color(0xFFFFCDD2),
                        width: 1.5,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Color(0xFFD32F2F),
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'CONTROLES DE EMERGENCIA',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFD32F2F),
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Text(
                                'Forzar turno a:  [ ',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF111111),
                                  fontSize: 13,
                                ),
                              ),
                              SizedBox(
                                width: 50,
                                child: TextField(
                                  controller: _manualTicketController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFD32F2F),
                                  ),
                                  decoration: const InputDecoration(
                                    contentPadding: EdgeInsets.zero,
                                    isDense: true,
                                    hintText: '14',
                                    border: UnderlineInputBorder(
                                      borderSide: BorderSide(
                                        color: Color(0xFFD32F2F),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const Text(
                                ' ]',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF111111),
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFD32F2F),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () => _handleManualCall(context),
                                child: const Text(
                                  'FORZAR',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Constructor de Tarjeta de Estadísticas
  Widget _buildMiniStatCard(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center, // Centrado
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFBBBBBB),
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF111111),
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Constructor de la pestaña de Gestión Comercial
  Widget _buildCommercialTab(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // Horario Kiosco
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: widget.queueManager.isKioskEnabledNotifier,
              builder: (context, isKioskEnabled, _) {
                return Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isKioskEnabled
                            ? AppColors.success.withValues(alpha: 0.15)
                            : AppColors.error.withValues(alpha: 0.15),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(14),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isKioskEnabled
                                ? Icons.check_circle_rounded
                                : Icons.do_not_disturb_on_rounded,
                            color: isKioskEnabled
                                ? AppColors.success
                                : AppColors.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isKioskEnabled
                                ? 'KIOSCO HABILITADO'
                                : 'KIOSCO SUSPENDIDO',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isKioskEnabled
                                  ? AppColors.success
                                  : AppColors.error,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SwitchListTile(
                      title: const Text(
                        'Horario del Kiosco',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        'Habilita o suspende la cola de clientes en tiempo real.',
                      ),
                      value: isKioskEnabled,
                      activeThumbColor: AppColors.success,
                      onChanged: (val) {
                        widget.queueManager.setKioskEnabled(val);
                        HapticFeedback.mediumImpact();
                      },
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Colores en vivo
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.palette_rounded,
                        color: Color(0xFFD32F2F),
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'DISEÑO Y COLORES EN VIVO',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => _openColorPicker(context, true),
                        icon: const Icon(Icons.colorize_rounded, size: 16),
                        label: const Text(
                          'COLOR PRIMARIO',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => _openColorPicker(context, false),
                        icon: const Icon(Icons.colorize_rounded, size: 16),
                        label: const Text(
                          'COLOR ACENTO',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Presets Rápidos:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildPresetCircle(
                        context,
                        'Azul KLK',
                        const Color(0xFF24306E),
                        const Color(0xFF4880FF),
                        const Color(0xFF001756),
                        const Color(0xFF010A23),
                      ),
                      _buildPresetCircle(
                        context,
                        'Rojo Carni',
                        const Color(0xFFC62828),
                        const Color(0xFFFFB300),
                        const Color(0xFF8E0000),
                        const Color(0xFF0A0A0A),
                      ),
                      _buildPresetCircle(
                        context,
                        'Gourmet',
                        const Color(0xFF212121),
                        const Color(0xFFFF8F00),
                        const Color(0xFF000000),
                        const Color(0xFF121212),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Carrusel de la TV
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.collections_rounded,
                        color: Color(0xFFD32F2F),
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'CARRUSEL DE LA TV',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Pega enlaces de imágenes separados por comas para rotarlos en la TV Box.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _carouselUrlsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'URL1, URL2',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD32F2F),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () => _handleUpdateCarousel(context),
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: const Text(
                        'GUARDAR Y SINCRONIZAR',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Botón de reinicio completo
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error, width: 2),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => _handleResetQueue(context),
            icon: const Icon(Icons.rotate_left_rounded, size: 22),
            label: const Text(
              'REINICIAR COLAS A CERO (Cierre Diario)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetCircle(
    BuildContext context,
    String name,
    Color primary,
    Color accent,
    Color secondary,
    Color darkBg,
  ) {
    return GestureDetector(
      onTap: () => _handleApplyPresetPalette(context, {
        'primaryColor': '#${primary.toARGB32().toRadixString(16).substring(2)}',
        'secondaryColor':
            '#${secondary.toARGB32().toRadixString(16).substring(2)}',
        'backgroundColor': '#eff0f4',
        'surfaceColor': '#ffffff',
        'accentColor': '#${accent.toARGB32().toRadixString(16).substring(2)}',
        'darkBackgroundColor':
            '#${darkBg.toARGB32().toRadixString(16).substring(2)}',
      }),
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [primary, accent]),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black12, width: 1.5),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
