import 'dart:async';
import 'package:flutter/material.dart';

class PublicidadCarouselScreen extends StatefulWidget {
  final Map<String, dynamic> seccion;
  final String serverBaseUrl;

  const PublicidadCarouselScreen({
    super.key,
    required this.seccion,
    required this.serverBaseUrl,
  });

  @override
  State<PublicidadCarouselScreen> createState() => _PublicidadCarouselScreenState();
}

class _PublicidadCarouselScreenState extends State<PublicidadCarouselScreen> {
  final PageController _pageController = PageController();
  Timer? _timer;
  int _currentPage = 0;
  List<String> _imagenes = [];

  @override
  void initState() {
    super.initState();
    final rawImgs = widget.seccion['imagenes'] as List<dynamic>? ?? [];
    _imagenes = rawImgs.map((e) => e.toString()).toList();

    if (_imagenes.isNotEmpty) {
      _startAutoPlay();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startAutoPlay() {
    _timer = Timer.periodic(const Duration(seconds: 5), (Timer timer) {
      if (_currentPage < _imagenes.length - 1) {
        _currentPage++;
      } else {
        _currentPage = 0;
      }
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  String _buildImageUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }
    // Si no tiene prefijo http, asumimos que es una ruta local en el backend
    String baseUrl = widget.serverBaseUrl;
    if (!baseUrl.startsWith('http')) {
      baseUrl = 'http://$baseUrl';
    }
    return '$baseUrl$url';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_imagenes.isEmpty)
            Center(
              child: Text(
                'No hay imágenes para esta sección.',
                style: TextStyle(color: Colors.white, fontSize: 24),
              ),
            )
          else
            PageView.builder(
              controller: _pageController,
              onPageChanged: (int page) {
                setState(() {
                  _currentPage = page;
                });
              },
              itemCount: _imagenes.length,
              itemBuilder: (context, index) {
                return Image.network(
                  _buildImageUrl(_imagenes[index]),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Icon(Icons.broken_image, color: Colors.white54, size: 100),
                    );
                  },
                );
              },
            ),
          
          // Botón de regreso flotante (útil si hay un touch screen)
          Positioned(
            top: 40,
            left: 20,
            child: Container(
              decoration: BoxDecoration(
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
