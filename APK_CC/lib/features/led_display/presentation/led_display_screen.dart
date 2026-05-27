import 'package:flutter/material.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import '../../../core/services/role_service.dart';
import '../../../core/services/queue_manager.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../role_selection/presentation/role_selection_screen.dart';

// Modelo de datos de oferta promocional
class Offer {
  final int id;
  final String img;
  final String badge;
  final Color badgeColor;
  final String title;
  final String desc;
  final String price;
  final String unit;
  final String tag;
  final IconData icon;

  const Offer({
    required this.id,
    required this.img,
    required this.badge,
    required this.badgeColor,
    required this.title,
    required this.desc,
    required this.price,
    required this.unit,
    required this.tag,
    required this.icon,
  });
}

/// Pantalla 2: Visor LED (Diseñado para Televisores/Smart TVs).
/// Sincronizado en tiempo real con 3 columnas premium, animaciones triples y reproducción de campana.
class LedDisplayScreen extends StatefulWidget {
  final RoleService roleService;
  final QueueManager queueManager;

  const LedDisplayScreen({
    super.key,
    required this.roleService,
    required this.queueManager,
  });

  @override
  State<LedDisplayScreen> createState() => _LedDisplayScreenState();
}

class _LedDisplayScreenState extends State<LedDisplayScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _scaleAnimation;
  late final AudioPlayer _audioPlayer;
  int _animationRepetitions = 0;
  DateTime _currentTime = DateTime.now();
  late final Timer _clockTimer;

  // Lista de Ofertas A (Carrusel Izquierda)
  final List<Offer> _offersA = [
    const Offer(
      id: 1,
      img:
          "https://images.unsplash.com/photo-1723893905879-0e309c2a8e06?w=900&h=600&fit=crop&auto=format",
      badge: "OFERTA DEL DÍA",
      badgeColor: Color(0xFFD32F2F),
      title: "Bistec de Res Premium",
      desc: "Corte especial seleccionado\npor nuestros maestros carniceros",
      price: "\$8.500",
      unit: "/ kg",
      tag: "Recién llegado",
      icon: Icons.star_rounded,
    ),
    const Offer(
      id: 2,
      img:
          "https://images.unsplash.com/photo-1690983325551-b922137727be?w=900&h=600&fit=crop&auto=format",
      badge: "SUPER PRECIO",
      badgeColor: Color(0xFFB71C1C),
      title: "Lomo Fino con Especias",
      desc: "Marinado artesanal\ncon hierbas y ajo fresco",
      price: "\$12.900",
      unit: "/ kg",
      tag: "Más vendido",
      icon: Icons.local_fire_department_rounded,
    ),
    const Offer(
      id: 3,
      img:
          "https://images.unsplash.com/photo-1603048297172-c92544798d5a?w=900&h=600&fit=crop&auto=format",
      badge: "2X1 HOY",
      badgeColor: Color(0xFFFF6F00),
      title: "Chuleta de Cerdo Ahumada",
      desc: "Proceso de ahumado\ntradición de 20 años",
      price: "\$6.200",
      unit: "/ kg",
      tag: "Tiempo limitado",
      icon: Icons.hourglass_empty_rounded,
    ),
  ];

  // Lista de Ofertas B (Carrusel Derecha)
  final List<Offer> _offersB = [
    const Offer(
      id: 4,
      img:
          "https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=900&h=1200&fit=crop&auto=format",
      badge: "NUEVO",
      badgeColor: Color(0xFF1565C0),
      title: "Pechuga Rellena",
      desc: "Con queso y champiñones\nal estilo de la casa",
      price: "\$7.200",
      unit: "/ kg",
      tag: "Chef recomienda",
      icon: Icons.workspace_premium_rounded,
    ),
    const Offer(
      id: 5,
      img:
          "https://images.unsplash.com/photo-1690983330536-3b0089d07cf9?w=900&h=1200&fit=crop&auto=format",
      badge: "PROMO 3X2",
      badgeColor: Color(0xFF6A1B9A),
      title: "Costillas BBQ",
      desc: "Marinado 24 horas\nreceta artesanal exclusiva",
      price: "\$11.500",
      unit: "/ kg",
      tag: "Más vendido",
      icon: Icons.local_fire_department_rounded,
    ),
    const Offer(
      id: 6,
      img:
          "https://images.unsplash.com/photo-1551028150-64b9f398f678?w=900&h=1200&fit=crop&auto=format",
      badge: "HOY -30%",
      badgeColor: Color(0xFF00695C),
      title: "Filete de Cerdo",
      desc: "Corte fino premium\nsin grasa, listo para cocinar",
      price: "\$9.100",
      unit: "/ kg",
      tag: "Tiempo limitado",
      icon: Icons.hourglass_empty_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();

    // Configura la animación de latido
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.15,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.15,
          end: 0.96,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.96,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 30,
      ),
    ]).animate(_animationController);

    // Reloj en tiempo real
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });

    // Escucha cambios de turno para animar y reproducir sonido
    widget.queueManager.currentTicketNotifier.addListener(_handleTicketChange);
  }

  @override
  void dispose() {
    widget.queueManager.currentTicketNotifier.removeListener(
      _handleTicketChange,
    );
    _clockTimer.cancel();
    _animationController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  /// Dispara el sonido y la animación de pulso repetida exactamente 3 veces.
  void _handleTicketChange() {
    if (mounted) {
      // 1. Reproducir sonido de campana
      try {
        _audioPlayer.play(AssetSource('sounds/bell.wav'));
      } catch (e) {
        debugPrint('Error reproduciendo sonido: $e');
      }

      // 2. Reiniciar repeticiones de la animación de escala
      _animationRepetitions = 0;
      _playTripleAnimation();
    }
  }

  void _playTripleAnimation() {
    if (_animationRepetitions < 3 && mounted) {
      _animationController.forward(from: 0.0).then((_) {
        _animationRepetitions++;
        _playTripleAnimation();
      });
    }
  }

  void _resetDeviceRole() async {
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

  String _formatTime() {
    final String hour = _currentTime.hour.toString().padLeft(2, '0');
    final String minute = _currentTime.minute.toString().padLeft(2, '0');
    final String second = _currentTime.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }

  String _formatDate() {
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    const weekdays = [
      'domingo',
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
    ];

    final int weekdayIdx = _currentTime.weekday == 7 ? 0 : _currentTime.weekday;
    final String dayName = weekdays[weekdayIdx];
    final String monthName = months[_currentTime.month - 1];

    return '$dayName, ${_currentTime.day} de $monthName';
  }

  String _maskCedula(String? cedula) {
    if (cedula == null || cedula.isEmpty) return '00.000.000';
    final raw = cedula.trim();
    if (raw.length < 5) return raw;
    final regExp = RegExp(r'\B(?=(\d{3})+(?!\d))');
    return raw.replaceAll(regExp, '.');
  }

  @override
  Widget build(BuildContext context) {
    final bool isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return Scaffold(
      backgroundColor: const Color(0xFF080808), // Negro profundo de fondo
      body: SafeArea(
        child: Column(
          children: [
            // ─── BARRA SUPERIOR (Encabezado con logos y reloj, SIN SISTEMA ACTIVO) ───
            Container(
              height: context.isTv ? context.hp(9.5) : context.hp(7.5),
              padding: EdgeInsets.symmetric(horizontal: context.wp(4.0)),
              decoration: const BoxDecoration(
                color: Color(0xFF0E0E0E),
                border: Border(
                  bottom: BorderSide(color: Color(0xFFD32F2F), width: 3),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Logo e Identificación
                  GestureDetector(
                    onLongPress: _resetDeviceRole,
                    child: Row(
                      children: [
                        Container(
                          width: context.isTv ? 52 : 38,
                          height: context.isTv ? 52 : 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFFD32F2F),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFFD32F2F),
                                blurRadius: 15,
                                offset: Offset(0, 0),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'KLK SISTEMAS',
                              style: TextStyle(
                                color: const Color(0xFFD32F2F),
                                fontSize: context.isTv
                                    ? context.sp(0.9)
                                    : context.sp(1.1),
                                fontWeight: FontWeight.bold,
                                letterSpacing: 2.0,
                              ),
                            ),
                            Text(
                              'Carnicería Premium',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: context.isTv
                                    ? context.sp(1.3)
                                    : context.sp(1.8),
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Reloj
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _formatTime(),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: context.isTv
                              ? context.sp(1.8)
                              : context.sp(2.5),
                          fontWeight: FontWeight.w900,
                          fontFamily: 'monospace',
                        ),
                      ),
                      Text(
                        _formatDate(),
                        style: TextStyle(
                          color: const Color(0xFF555555),
                          fontSize: context.isTv
                              ? context.sp(0.9)
                              : context.sp(1.2),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ─── CUERPO PRINCIPAL (Adaptable a Orientación) ───
            Expanded(
              child: isLandscape
                  ? _buildLandscapeLayout()
                  : _buildPortraitLayout(),
            ),

            // ─── BARRA INFERIOR (Footer informativo) ───
            Container(
              height: context.hp(4),
              color: const Color(0xFF0A0A0A),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Container(
                      height: 1,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Color(0xFFD32F2F),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Text(
                      '2026 — KLK SISTEMAS C.A',
                      style: TextStyle(
                        color: const Color(0xFF444444),
                        fontSize: context.isTv
                            ? context.sp(0.8)
                            : context.sp(1.1),
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 1,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Color(0xFFD32F2F),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Layout Horizontal (Televisores): 3 Columnas
  Widget _buildLandscapeLayout() {
    return ValueListenableBuilder<int>(
      valueListenable: widget.queueManager.currentTicketNotifier,
      builder: (context, currentTicket, _) {
        return Row(
          children: [
            // 1. Carrusel Izquierdo (30%)
            Expanded(
              flex: 3,
              child: CarouselPanel(
                offers: _offersA,
                offsetSeconds: 0,
                side: 'left',
              ),
            ),

            // Divisor Vertical Izquierdo
            Container(
              width: 2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    const Color(0xFFD32F2F).withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            // 2. Columna Central (40%): Turno Actual Gigante (Sin contadores en espera/atendidos)
            Expanded(
              flex: 4,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF0A0A0A),
                      Color(0xFF140000),
                      Color(0xFF0A0A0A),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Indicador "TURNO ACTUAL" mucho más grande
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 60,
                          height: 3,
                          color: const Color(0xFFD32F2F),
                        ),
                        const SizedBox(width: 20),
                        Text(
                          'TURNO ACTUAL',
                          style: TextStyle(
                            color: const Color(0xFFFFD600),
                            fontSize: context.isTv
                                ? context.sp(3.0)
                                : context.sp(3.6),
                            fontWeight: FontWeight.w900,
                            letterSpacing: 6.0,
                            shadows: const [
                              Shadow(color: Color(0xFFFFD600), blurRadius: 20),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Container(
                          width: 60,
                          height: 3,
                          color: const Color(0xFFD32F2F),
                        ),
                      ],
                    ),
                    SizedBox(height: context.hp(5.0)),

                    // Tarjeta Gigante Optimizada en Espacio (Ocupa la mayor parte de la pantalla)
                    ScaleTransition(
                      scale: _scaleAnimation,
                      child: Container(
                        width: context.isTv ? context.wp(24) : context.wp(30),
                        height: context.isTv ? context.hp(38) : context.hp(32),
                        decoration: BoxDecoration(
                          color: const Color(0xFF120000),
                          border: Border.all(
                            color: const Color(0xFFD32F2F),
                            width: 3.5,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0xFFD32F2F),
                              blurRadius: 55,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            currentTicket.toString().padLeft(2, '0'),
                            style: TextStyle(
                              color: const Color(0xFFFF5252),
                              fontSize: context.isTv
                                  ? context.sp(24.0)
                                  : context.sp(28.0),
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                              shadows: const [
                                Shadow(
                                  color: Color(0xFFFF5252),
                                  blurRadius: 30,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: context.hp(4.5)),

                    // Tarjeta de Cédula
                    Container(
                      width: context.isTv ? context.wp(24) : context.wp(30),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        border: Border.all(color: Colors.white24, width: 1.5),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'CÉDULA DEL CLIENTE',
                            style: TextStyle(
                              color: const Color(0xFF888888),
                              fontSize: context.sp(1.8),
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _maskCedula(
                              widget.queueManager.getIdCardForTicket(
                                currentTicket,
                              ),
                            ),
                            style: TextStyle(
                              color: const Color(0xFFD8D8D8),
                              fontSize: context.isTv
                                  ? context.sp(3.8)
                                  : context.sp(4.4),
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Divisor Vertical Derecho
            Container(
              width: 2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    const Color(0xFFD32F2F).withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            // 3. Carrusel Derecho (30%)
            Expanded(
              flex: 3,
              child: CarouselPanel(
                offers: _offersB,
                offsetSeconds: 2.75,
                side: 'right',
              ),
            ),
          ],
        );
      },
    );
  }

  // Layout Vertical (Celulares): 1 Columna (Sin contadores en espera/atendidos)
  Widget _buildPortraitLayout() {
    return ValueListenableBuilder<int>(
      valueListenable: widget.queueManager.currentTicketNotifier,
      builder: (context, currentTicket, _) {
        return Column(
          children: [
            // Turno actual gigante (Superior)
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF0A0A0A),
                      Color(0xFF140000),
                      Color(0xFF0A0A0A),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'TURNO ACTUAL',
                      style: TextStyle(
                        color: const Color(0xFFFFD600),
                        fontSize: context.sp(3.2),
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ScaleTransition(
                      scale: _scaleAnimation,
                      child: Container(
                        width: context.wp(46),
                        height: context.hp(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF120000),
                          border: Border.all(
                            color: const Color(0xFFD32F2F),
                            width: 3,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: const [
                            BoxShadow(color: Color(0xFFD32F2F), blurRadius: 35),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            currentTicket.toString().padLeft(2, '0'),
                            style: TextStyle(
                              color: const Color(0xFFFF5252),
                              fontSize: context.sp(10.0),
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Cédula
                    Text(
                      _maskCedula(
                        widget.queueManager.getIdCardForTicket(currentTicket),
                      ),
                      style: TextStyle(
                        color: const Color(0xFFD8D8D8),
                        fontSize: context.sp(3.5),
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Divisor Horizontal
            Container(
              height: 2,
              color: const Color(0xFFD32F2F).withValues(alpha: 0.35),
            ),

            // Carrusel Inferior
            Expanded(
              flex: 4,
              child: CarouselPanel(
                offers: _offersA,
                offsetSeconds: 0,
                side: 'left',
              ),
            ),
          ],
        );
      },
    );
  }
}

// Widget de Carrusel de Promociones responsivo y estilizado
class CarouselPanel extends StatefulWidget {
  final List<Offer> offers;
  final double offsetSeconds;
  final String side;

  const CarouselPanel({
    super.key,
    required this.offers,
    required this.offsetSeconds,
    required this.side,
  });

  @override
  State<CarouselPanel> createState() => _CarouselPanelState();
}

class _CarouselPanelState extends State<CarouselPanel>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  bool _isFading = false;
  Timer? _timer;
  late final AnimationController _progressController;

  @override
  void initState() {
    super.initState();

    // Animación de barra de progreso (5.5 segundos)
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5500),
    );

    // Arranca el carrusel con desfase opcional para evitar sincronía idéntica
    Future.delayed(
      Duration(milliseconds: (widget.offsetSeconds * 1000).toInt()),
      () {
        if (mounted) {
          _startTimer();
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progressController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _progressController.forward(from: 0.0);
    _timer = Timer.periodic(const Duration(milliseconds: 5500), (timer) {
      if (mounted) {
        setState(() {
          _isFading = true;
        });

        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted) {
            setState(() {
              _currentIndex = (_currentIndex + 1) % widget.offers.length;
              _isFading = false;
            });
            _progressController.forward(from: 0.0);
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.offers.isEmpty) return const SizedBox.shrink();

    final Offer offer = widget.offers[_currentIndex];

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double height = constraints.maxHeight;

        return Stack(
          children: [
            // 1. Imagen de fondo del producto con efecto Fade
            AnimatedOpacity(
              opacity: _isFading ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 400),
              child: Image.network(
                offer.img,
                width: width,
                height: height,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFF111111),
                    child: const Center(
                      child: Icon(
                        Icons.image_not_supported_rounded,
                        color: Color(0xFFD32F2F),
                        size: 48,
                      ),
                    ),
                  );
                },
              ),
            ),

            // 2. Degradado superpuesto para mejorar legibilidad
            Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.15),
                    Colors.black.withValues(alpha: 0.85),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            // 3. Badge en la esquina superior
            Positioned(
              top: 16,
              left: widget.side == 'left' ? 16 : null,
              right: widget.side == 'right' ? 16 : null,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: offer.badgeColor,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: offer.badgeColor.withValues(alpha: 0.4),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  offer.badge,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: context.isTv ? context.sp(0.9) : context.sp(1.2),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),

            // 4. Contenido en el pie del carrusel
            Positioned(
              bottom: 12,
              left: 16,
              right: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tag Pill con icono
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      border: Border.all(color: Colors.white24, width: 1.0),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          offer.icon,
                          size: 12,
                          color: const Color(0xFFFFD600),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          offer.tag,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: context.isTv
                                ? context.sp(0.8)
                                : context.sp(1.0),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Título de la oferta
                  Text(
                    offer.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: context.isTv
                          ? context.sp(1.6)
                          : context.sp(2.2),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Descripción corta
                  Text(
                    offer.desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: context.isTv
                          ? context.sp(0.9)
                          : context.sp(1.2),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Caja de precio dorada
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12, width: 1.0),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          offer.price,
                          style: TextStyle(
                            color: const Color(0xFFFFD600),
                            fontSize: context.isTv
                                ? context.sp(1.8)
                                : context.sp(2.4),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          offer.unit,
                          style: TextStyle(
                            color: Colors.white30,
                            fontSize: context.isTv
                                ? context.sp(0.9)
                                : context.sp(1.1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Dots indicadores
                  Row(
                    children: List.generate(widget.offers.length, (idx) {
                      final bool isSelected = idx == _currentIndex;
                      return Container(
                        width: isSelected ? 18 : 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFD32F2F)
                              : Colors.white24,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),

            // 5. Barra de progreso animada inferior
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 3,
              child: AnimatedBuilder(
                animation: _progressController,
                builder: (context, child) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: _progressController.value,
                      child: Container(color: const Color(0xFFD32F2F)),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
