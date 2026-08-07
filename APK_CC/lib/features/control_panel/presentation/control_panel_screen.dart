import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/role_service.dart';
import '../../../core/services/queue_manager.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../theme/app_colors.dart';
import '../../role_selection/presentation/role_selection_screen.dart';
import 'vitrina_form_widget.dart';
import 'publicidad_form_widget.dart';
import 'areas_form_widget.dart';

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
  late final TextEditingController _apiUrlController;
  late final AnimationController _btnAnimController;
  bool _isCalling = false;
  String _selectedAreaId = 'turnero'; // Default

  @override
  void initState() {
    super.initState();

    _btnAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.95,
      upperBound: 1.0,
      value: 1.0,
    );
    
    // Inicializar controlador de URL de API (vacío, se carga en postFrameCallback)
    _apiUrlController = TextEditingController(text: '');

    // Set first available area on init and sync URL
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final areas = widget.queueManager.areasNotifier.value;
      if (areas.isNotEmpty) {
        final firstArea = areas.first;
        setState(() {
          _selectedAreaId = firstArea['id'] as String;
        });
        _apiUrlController.text = (firstArea['apiUrl'] as String?) ?? '';
      }
    });

    // Sincronizar el texto de la URL cuando cambia el área en areasNotifier
    widget.queueManager.areasNotifier.addListener(() {
      if (!mounted) return;
      final area = widget.queueManager.getArea(_selectedAreaId);
      if (area != null) {
        final newUrl = (area['apiUrl'] as String?) ?? '';
        if (_apiUrlController.text != newUrl) {
          _apiUrlController.text = newUrl;
        }
      }
    });
  }

  @override
  void dispose() {
    _manualTicketController.dispose();
    _apiUrlController.dispose();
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
      final bool advanced = widget.queueManager.callNextTicket(_selectedAreaId);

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

    widget.queueManager.setCurrentTicket(_selectedAreaId, ticketNum);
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
      length: 5,
      child: Scaffold(
        backgroundColor: const Color(
          0xFFF8FAFC,
        ),
        appBar: AppBar(
          backgroundColor: const Color(
            0xFF0046AD,
          ), // Cabecera Azul Rey de la paleta KLK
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset(
                      'assets/logos/logo_klk.png',
                      fit: BoxFit.contain,
                    ),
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
                      'KLK SISTEMAS',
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
              Tab(icon: Icon(Icons.category_rounded), text: 'ÁREAS'),
              Tab(icon: Icon(Icons.settings_rounded), text: 'GESTIÓN'),
              Tab(icon: Icon(Icons.storefront_rounded), text: 'VITRINA'),
              Tab(icon: Icon(Icons.image_rounded), text: 'PUBLICIDAD'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              // ----------------------------------------------------
              // PESTAÑA 1: OPERACIÓN DIARIA
              // ----------------------------------------------------
              _buildOperationTab(context),

              // ----------------------------------------------------
              // PESTAÑA 2: ÁREAS Y COLAS
              // ----------------------------------------------------
              AreasFormWidget(queueManager: widget.queueManager),

              // ----------------------------------------------------
              // PESTAÑA 3: GESTIÓN COMERCIAL Y CONFIGURACIÓN
              // ----------------------------------------------------
              _buildCommercialTab(context),

              // ----------------------------------------------------
              // PESTAÑA 4: VITRINA DIGITAL
              // ----------------------------------------------------
              VitrinaFormWidget(queueManager: widget.queueManager),

              // ----------------------------------------------------
              // PESTAÑA 5: PUBLICIDAD
              // ----------------------------------------------------
              PublicidadFormWidget(queueManager: widget.queueManager),
            ],
          ),
        ),
      ),
    );
  }

  // Constructor de la pestaña de Operación Diaria (Estilo React Premium)
  Widget _buildOperationTab(BuildContext context) {
    return ValueListenableBuilder<List<dynamic>>(
      valueListenable: widget.queueManager.areasNotifier,
      builder: (context, areas, _) {
        if (areas.isEmpty) {
          return const Center(child: Text('Cargando áreas...'));
        }

        // Verify selected area exists, otherwise select the first one
        if (!areas.any((a) => a['id'] == _selectedAreaId)) {
          _selectedAreaId = areas.first['id'];
        }

        final selectedArea = areas.firstWhere((a) => a['id'] == _selectedAreaId);
        final currentTicket = selectedArea['currentTicket'] as int;
        final lastTicket = selectedArea['lastTicket'] as int;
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
              // Selector de Área
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
                  ]
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedAreaId,
                    isExpanded: true,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111111)
                    ),
                    items: areas.map((a) {
                      return DropdownMenuItem<String>(
                        value: a['id'],
                        child: Text(a['nombre'].toString().toUpperCase()),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedAreaId = val;
                        });
                      }
                    },
                  ),
                ),
              ),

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
                              color: Color(0xFF0046AD),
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
                                Color(0xFF0046AD),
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
    return ValueListenableBuilder<List<dynamic>>(
      valueListenable: widget.queueManager.areasNotifier,
      builder: (context, areas, _) {
        // Obtener el área seleccionada actualmente
        final selectedArea = areas.firstWhere(
          (a) => a['id'] == _selectedAreaId,
          orElse: () => areas.isNotEmpty ? areas.first : <String, dynamic>{},
        ) as Map<String, dynamic>;

        final bool isKioskEnabled = (selectedArea['kioskEnabled'] as bool?) ?? true;
        final bool apiEnabled = (selectedArea['apiEnabled'] as bool?) ?? false;
        final String apiUrl = (selectedArea['apiUrl'] as String?) ?? '';
        final String areaNombre = (selectedArea['nombre'] as String?) ?? _selectedAreaId;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Indicador del área seleccionada
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_rounded, color: Color(0xFF0046AD), size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Configuración para: $areaNombre',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0046AD),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              // Configuración de API de Validación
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
                        children: [
                          Icon(
                            Icons.api_rounded,
                            color: apiEnabled ? AppColors.success : Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Validación de Clientes por API',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          Switch(
                            value: apiEnabled,
                            activeColor: AppColors.success,
                            onChanged: (val) {
                              widget.queueManager.updateApiConfig(
                                _selectedAreaId,
                                val,
                                _apiUrlController.text.trim(),
                              );
                              HapticFeedback.mediumImpact();
                            },
                          ),
                        ],
                      ),
                      if (apiEnabled) ...[
                        const SizedBox(height: 16),
                        TextField(
                          controller: _apiUrlController,
                          decoration: const InputDecoration(
                            labelText: 'URL del Endpoint API',
                            hintText: 'https://api.tienda.com/clientes?cedula=',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (newUrl) {
                            widget.queueManager.updateApiConfig(
                              _selectedAreaId,
                              true,
                              newUrl,
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.save_rounded),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0046AD),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            widget.queueManager.updateApiConfig(
                              _selectedAreaId,
                              true,
                              _apiUrlController.text.trim(),
                            );
                            FocusScope.of(context).unfocus();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('URL guardada correctamente'),
                                backgroundColor: Colors.green,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          label: const Text('Guardar URL'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Horario Kiosco
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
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
                      subtitle: Text(
                        'Habilita o suspende la cola de clientes de "$areaNombre" en tiempo real.',
                      ),
                      value: isKioskEnabled,
                      activeThumbColor: AppColors.success,
                      onChanged: (val) {
                        widget.queueManager.setKioskEnabled(_selectedAreaId, val);
                        HapticFeedback.mediumImpact();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Botón de reinicio completo (Cierre Diario)
              Card(
                elevation: 3,
                shadowColor: AppColors.error.withValues(alpha: 0.3),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _handleResetQueue(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 20,
                      horizontal: 20,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.restart_alt_rounded,
                            color: AppColors.error,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'REINICIAR COLAS A CERO',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: AppColors.error,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Cierre diario — Reinicia todos los turnos y la numeración a cero.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.error.withValues(alpha: 0.5),
                          size: 28,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
