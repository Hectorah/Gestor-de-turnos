import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../../core/services/queue_manager.dart';
import '../../../theme/app_colors.dart';

class PublicidadFormWidget extends StatefulWidget {
  final QueueManager queueManager;

  const PublicidadFormWidget({super.key, required this.queueManager});

  @override
  State<PublicidadFormWidget> createState() => _PublicidadFormWidgetState();
}

class _PublicidadFormWidgetState extends State<PublicidadFormWidget> {
  bool _isUploading = false;

  // ─────────────────────────────────────────────
  // SECCIONES
  // ─────────────────────────────────────────────

  void _addSection() {
    final TextEditingController nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Nueva Sección'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(
              hintText: 'Ej. Pollo, Res, Ofertas',
            ),
            textCapitalization: TextCapitalization.words,
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCELAR'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  final current = List<dynamic>.from(
                    widget.queueManager.publicidadSeccionesNotifier.value,
                  );
                  current.add({
                    'id': DateTime.now().millisecondsSinceEpoch.toString(),
                    'nombre': name,
                    'imagenes': [],
                  });
                  widget.queueManager.updatePublicidadSecciones(current);
                }
                Navigator.pop(context);
              },
              child: const Text('CREAR'),
            ),
          ],
        );
      },
    );
  }

  void _deleteSection(int index) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Eliminar Sección'),
          content: const Text(
            '¿Está seguro de eliminar esta sección y todas sus imágenes?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCELAR'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () {
                final current = List<dynamic>.from(
                  widget.queueManager.publicidadSeccionesNotifier.value,
                );
                current.removeAt(index);
                widget.queueManager.updatePublicidadSecciones(current);
                Navigator.pop(context);
              },
              child: const Text(
                'ELIMINAR',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  // SELECCIÓN DE IMAGEN — Explorador de Archivos
  // ─────────────────────────────────────────────

  /// Abre el explorador de archivos completo del dispositivo,
  /// permitiendo navegar cualquier carpeta (Descargas, Documentos, etc.).
  Future<void> _addImage(int sectionIndex) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.media,
        withData: true, // Lee bytes directamente (necesario para web y Android)
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      if (file.bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No se pudo leer el archivo (bytes null).'),
            ),
          );
        }
        return;
      }

      await _uploadFile(sectionIndex, file.bytes!, file.name);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al abrir el selector: $e')),
        );
      }
    }
  }

  // ─────────────────────────────────────────────
  // SUBIDA AL SERVIDOR
  // ─────────────────────────────────────────────

  Future<void> _uploadFile(
    int sectionIndex,
    List<int> bytes,
    String filename,
  ) async {
    if (!mounted) return;
    setState(() => _isUploading = true);

    try {
      final serverIp = widget.queueManager.webSocketService.getServerIp();
      final baseUrl = serverIp.startsWith('http')
          ? serverIp
          : 'http://$serverIp';
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/publicidad/upload'),
      );

      request.files.add(
        http.MultipartFile.fromBytes('imagen', bytes, filename: filename),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        if (jsonResponse['success'] == true) {
          final imageUrl = jsonResponse['data']['imageUrl'] as String;
          final current = List<dynamic>.from(
            widget.queueManager.publicidadSeccionesNotifier.value,
          );
          final section = Map<String, dynamic>.from(current[sectionIndex]);
          final imagenes = List<dynamic>.from(section['imagenes'] ?? []);
          imagenes.add(imageUrl);
          section['imagenes'] = imagenes;
          current[sectionIndex] = section;
          widget.queueManager.updatePublicidadSecciones(current);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error subiendo imagen: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _deleteImage(int sectionIndex, int imageIndex) {
    final current = List<dynamic>.from(
      widget.queueManager.publicidadSeccionesNotifier.value,
    );
    final section = Map<String, dynamic>.from(current[sectionIndex]);
    final imagenes = List<dynamic>.from(section['imagenes'] ?? []);
    imagenes.removeAt(imageIndex);
    section['imagenes'] = imagenes;
    current[sectionIndex] = section;
    widget.queueManager.updatePublicidadSecciones(current);
  }

  String _buildImageUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    String baseUrl = widget.queueManager.webSocketService.getServerIp();
    if (!baseUrl.startsWith('http')) baseUrl = 'http://$baseUrl';
    return '$baseUrl$url';
  }

  // ─────────────────────────────────────────────
  // UI
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ValueListenableBuilder<List<dynamic>>(
          valueListenable: widget.queueManager.publicidadSeccionesNotifier,
          builder: (context, secciones, _) {
            return ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                // ─────────────────────────────────────────────
                // CONFIGURACIÓN GLOBAL
                // ─────────────────────────────────────────────
                ValueListenableBuilder<Map<String, dynamic>>(
                  valueListenable: widget.queueManager.publicidadConfigNotifier,
                  builder: (context, config, _) {
                    final int tiempo = config['tiempoSegundos'] ?? 5;
                    final String transicion =
                        config['transicionTipo'] ?? 'fade';

                    return Card(
                      color: AppColors.primary.withValues(alpha: 0.05),
                      margin: const EdgeInsets.only(bottom: 24.0),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CONFIGURACIÓN GLOBAL (TV)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 16.0,
                              runSpacing: 16.0,
                              children: [
                                // Dropdown de Tiempo
                                SizedBox(
                                  width: 180,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Tiempo por imagen',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.grey.shade400,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          color: Colors.white,
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<int>(
                                            value: tiempo,
                                            isExpanded: true,
                                            items: [3, 5, 10, 15, 20, 30].map((
                                              int seconds,
                                            ) {
                                              return DropdownMenuItem<int>(
                                                value: seconds,
                                                child: Text(
                                                  '$seconds segundos',
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (val) {
                                              if (val != null) {
                                                final newConfig =
                                                    Map<String, dynamic>.from(
                                                      config,
                                                    );
                                                newConfig['tiempoSegundos'] =
                                                    val;
                                                widget.queueManager
                                                    .updatePublicidadConfig(
                                                      newConfig,
                                                    );
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Dropdown de Transición
                                SizedBox(
                                  width: 200,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Efecto de transición',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.grey.shade400,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          color: Colors.white,
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: transicion,
                                            isExpanded: true,
                                            items: const [
                                              DropdownMenuItem(
                                                value: 'fade',
                                                child: Text(
                                                  'Desvanecer (Fade)',
                                                ),
                                              ),
                                              DropdownMenuItem(
                                                value: 'slide_h',
                                                child: Text(
                                                  'Deslizar Horizontal',
                                                ),
                                              ),
                                              DropdownMenuItem(
                                                value: 'slide_v',
                                                child: Text(
                                                  'Deslizar Vertical',
                                                ),
                                              ),
                                              DropdownMenuItem(
                                                value: 'scale',
                                                child: Text('Acercar (Zoom)'),
                                              ),
                                              DropdownMenuItem(
                                                value: 'none',
                                                child: Text('Sin transición'),
                                              ),
                                            ],
                                            onChanged: (val) {
                                              if (val != null) {
                                                final newConfig =
                                                    Map<String, dynamic>.from(
                                                      config,
                                                    );
                                                newConfig['transicionTipo'] =
                                                    val;
                                                widget.queueManager
                                                    .updatePublicidadConfig(
                                                      newConfig,
                                                    );
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'SECCIONES PUBLICITARIAS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _addSection,
                      icon: const Icon(Icons.add),
                      label: const Text('SECCIÓN'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Banner de recomendación de formato TV (siempre visible)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFFE082)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFFF9A825),
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Para mejor calidad en TV (pantalla completa): '
                          'use imágenes JPG o WebP, '
                          'resolución mínima 1920×1080 px, '
                          'orientación horizontal (16:9).',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF795548),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Lista de secciones
                if (secciones.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Text(
                        'No hay secciones configuradas.\n'
                        'Crea una con el botón "NUEVA SECCIÓN".',
                      ),
                    ),
                  )
                else
                  ...secciones.asMap().entries.map((entry) {
                    final index = entry.key;
                    final seccion = Map<String, dynamic>.from(entry.value);
                    final nombre = seccion['nombre'] ?? 'Sin nombre';
                    final imagenes = List<dynamic>.from(
                      seccion['imagenes'] ?? [],
                    );

                    return Card(
                      margin: const EdgeInsets.only(bottom: 16.0),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  nombre.toString().toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () => _addImage(index),
                                      icon: const Icon(
                                        Icons.add_photo_alternate,
                                      ),
                                      color: AppColors.primary,
                                      tooltip: 'Añadir Imagen',
                                    ),
                                    IconButton(
                                      onPressed: () => _deleteSection(index),
                                      icon: const Icon(Icons.delete),
                                      color: AppColors.error,
                                      tooltip: 'Eliminar Sección',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const Divider(),
                            if (imagenes.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Text(
                                  'No hay imágenes. Toca el ícono de foto para agregar.',
                                ),
                              )
                            else
                              Wrap(
                                spacing: 8.0,
                                runSpacing: 8.0,
                                children: imagenes.asMap().entries.map((
                                  imgEntry,
                                ) {
                                  final imgIndex = imgEntry.key;
                                  final imgUrl = imgEntry.value.toString();
                                  return Stack(
                                    children: [
                                      Container(
                                        width: 100,
                                        height: 100,
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.grey.shade300,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8.0,
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8.0,
                                          ),
                                          child: Image.network(
                                            _buildImageUrl(imgUrl),
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const Icon(
                                                      Icons.image_not_supported,
                                                    ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 0,
                                        top: 0,
                                        child: InkWell(
                                          onTap: () =>
                                              _deleteImage(index, imgIndex),
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              color: Colors.black54,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.close,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        ),

        // Overlay de carga mientras se sube la imagen
        if (_isUploading)
          Container(
            color: Colors.black54,
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text(
                    'Subiendo imagen...',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
