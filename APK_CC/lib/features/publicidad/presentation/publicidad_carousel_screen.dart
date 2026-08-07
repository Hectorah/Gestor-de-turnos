import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/services/queue_manager.dart';

class PublicidadCarouselScreen extends StatefulWidget {
  final Map<String, dynamic> seccion;
  final QueueManager queueManager;

  const PublicidadCarouselScreen({
    super.key,
    required this.seccion,
    required this.queueManager,
  });

  @override
  State<PublicidadCarouselScreen> createState() => _PublicidadCarouselScreenState();
}

class _PublicidadCarouselScreenState extends State<PublicidadCarouselScreen> {
  Timer? _timer;
  int _currentPage = 0;
  List<String> _imagenes = [];

  // Configuración actual
  int _tiempoSegundos = 5;
  String _transicionTipo = 'fade';

  @override
  void initState() {
    super.initState();
    final rawImgs = widget.seccion['imagenes'] as List<dynamic>? ?? [];
    _imagenes = rawImgs.map((e) => e.toString()).toList();

    widget.queueManager.publicidadConfigNotifier.addListener(_onConfigChanged);
    _loadConfig();

    if (_imagenes.isNotEmpty) {
      _startAutoPlay();
    }
  }

  void _loadConfig() {
    final config = widget.queueManager.publicidadConfigNotifier.value;
    _tiempoSegundos = config['tiempoSegundos'] ?? 5;
    _transicionTipo = config['transicionTipo'] ?? 'fade';
  }

  void _onConfigChanged() {
    if (!mounted) return;
    setState(() {
      _loadConfig();
    });
    // Restart timer to apply new time immediately if changed
    if (_imagenes.isNotEmpty) {
      _startAutoPlay();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.queueManager.publicidadConfigNotifier.removeListener(_onConfigChanged);
    super.dispose();
  }

  void _startAutoPlay() {
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: _tiempoSegundos), (Timer timer) {
      if (!mounted) return;
      setState(() {
        if (_currentPage < _imagenes.length - 1) {
          _currentPage++;
        } else {
          _currentPage = 0;
        }
      });
    });
  }

  String _buildImageUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    String baseUrl = widget.queueManager.webSocketService.getServerIp();
    if (!baseUrl.startsWith('http')) {
      baseUrl = 'http://$baseUrl';
    }
    return '$baseUrl$url';
  }

  Widget _buildTransition(Widget child, Animation<double> animation) {
    switch (_transicionTipo) {
      case 'slide_h':
        final slideIn = Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero).animate(animation);
        return SlideTransition(position: slideIn, child: child);
      case 'slide_v':
        final slideIn = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero).animate(animation);
        return SlideTransition(position: slideIn, child: child);
      case 'scale':
        return ScaleTransition(scale: animation, child: child);
      case 'none':
        return child; // Instantáneo
      case 'fade':
      default:
        return FadeTransition(opacity: animation, child: child);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_imagenes.isEmpty)
            const Center(
              child: Text(
                'No hay imágenes para esta sección.',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            )
          else
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 800),
              transitionBuilder: _buildTransition,
              child: Image.network(
                _buildImageUrl(_imagenes[_currentPage]),
                key: ValueKey<int>(_currentPage),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Icon(Icons.broken_image, color: Colors.white54, size: 100),
                  );
                },
              ),
            ),
          
          // Botón de regreso flotante
          Positioned(
            top: 40,
            left: 20,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.black45,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
          
          // Título de la categoría flotante
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  (widget.seccion['nombre'] ?? '').toString().toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
