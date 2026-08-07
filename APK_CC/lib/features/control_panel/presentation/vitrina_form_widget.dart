import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/models/producto_carrusel.dart';
import '../../../core/services/vitrina_controller.dart';
import '../../../core/services/queue_manager.dart';
import '../../../theme/app_colors.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

/// Widget independiente para la gestión de la Vitrina Digital.
/// Permite editar los productos del carrusel filtrados por área.
/// Cada producto muestra un formulario con campos de texto y un selector de imagen.
/// Al guardar, envía un MultipartRequest a la API REST del servidor Node.js.
class VitrinaFormWidget extends StatefulWidget {
  final QueueManager queueManager;

  const VitrinaFormWidget({super.key, required this.queueManager});

  @override
  State<VitrinaFormWidget> createState() => _VitrinaFormWidgetState();
}

class _VitrinaFormWidgetState extends State<VitrinaFormWidget> {
  final ImagePicker _picker = ImagePicker();
  final VitrinaController _controller = VitrinaController.instance;

  // Área seleccionada actualmente para filtrar la vitrina
  String _selectedAreaId = '';

  // Mapa de archivos de imagen seleccionados (por id de producto)
  final Map<int, XFile?> _selectedImages = {};

  // Mapa de controladores de texto (por id de producto y campo)
  final Map<String, TextEditingController> _textControllers = {};

  // Archivo de logo seleccionado (pendiente de subir)
  XFile? _selectedLogo;

  // IDs de productos que están guardando actualmente
  final Set<int> _savingProductIds = {};

  // Flag de guardado de logo
  bool _isSavingLogo = false;

  @override
  void initState() {
    super.initState();
    // Inicializar área seleccionada con la primera área disponible
    final areas = widget.queueManager.areasNotifier.value;
    if (areas.isNotEmpty) {
      _selectedAreaId = areas.first['id'] as String;
    }
    // Escuchar cambios en la lista de productos para inicializar controladores
    _controller.productosNotifier.addListener(_initControllers);
    _initControllers();
  }

  @override
  void dispose() {
    _controller.productosNotifier.removeListener(_initControllers);
    // Liberar todos los controladores de texto
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Inicializa o actualiza los controladores de texto con los valores actuales.
  void _initControllers() {
    final productos = _controller.productosNotifier.value;
    for (final p in productos) {
      _getOrCreateController('tag_${p.id}', p.tag);
      _getOrCreateController('nombre_${p.id}', p.nombre);
      _getOrCreateController('desc_${p.id}', p.descripcion);
      _getOrCreateController('precio_${p.id}', p.precio);
    }
    if (mounted) setState(() {});
  }

  /// Obtiene un controlador existente o crea uno nuevo con el valor inicial.
  TextEditingController _getOrCreateController(String key, String initialValue) {
    if (!_textControllers.containsKey(key)) {
      _textControllers[key] = TextEditingController(text: initialValue);
    }
    return _textControllers[key]!;
  }

  /// Selecciona una imagen desde la galería para un producto específico.
  Future<void> _pickImageForProduct(int productId) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (image != null) {
        setState(() {
          _selectedImages[productId] = image;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al seleccionar imagen: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Selecciona una imagen desde la galería para el logo de la tienda.
  Future<void> _pickLogoImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 90,
      );
      if (image != null) {
        setState(() {
          _selectedLogo = image;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al seleccionar logo: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Guarda los cambios de un producto específico.
  Future<void> _saveProduct(ProductoCarrusel producto) async {
    if (_savingProductIds.contains(producto.id)) return;

    setState(() {
      _savingProductIds.add(producto.id);
    });

    // Construir producto actualizado desde los controladores de texto
    final updated = producto.copyWith(
      tag: _textControllers['tag_${producto.id}']?.text ?? producto.tag,
      nombre: _textControllers['nombre_${producto.id}']?.text ?? producto.nombre,
      descripcion:
          _textControllers['desc_${producto.id}']?.text ?? producto.descripcion,
      precio:
          _textControllers['precio_${producto.id}']?.text ?? producto.precio,
    );

    final bool success = await _controller.updateProducto(
      updated,
      imagenFile: _selectedImages[producto.id],
    );

    if (mounted) {
      setState(() {
        _savingProductIds.remove(producto.id);
        if (success) {
          // Limpiar imagen seleccionada tras subir exitosamente
          _selectedImages.remove(producto.id);
        }
      });

      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? '✅ ${updated.nombre} actualizado correctamente'
                : '❌ Error al actualizar ${updated.nombre}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: success ? AppColors.success : AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.all(12),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// Guarda el nuevo logo de la tienda.
  Future<void> _saveLogo() async {
    if (_selectedLogo == null || _isSavingLogo) return;

    setState(() {
      _isSavingLogo = true;
    });

    final bool success = await _controller.updateLogo(_selectedLogo!);

    if (mounted) {
      setState(() {
        _isSavingLogo = false;
        if (success) {
          _selectedLogo = null;
        }
      });

      HapticFeedback.mediumImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? '✅ Logo actualizado correctamente'
                : '❌ Error al actualizar el logo',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: success ? AppColors.success : AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.all(12),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<ProductoCarrusel>>(
      valueListenable: _controller.productosNotifier,
      builder: (context, productos, _) {
        if (productos.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Color(0xFFD32F2F)),
                SizedBox(height: 16),
                Text(
                  'Cargando productos de la vitrina...',
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Verifica que el servidor esté conectado',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          );
        }

        final productosDelArea = productos
            .where((p) => p.areaId == _selectedAreaId)
            .toList();
        final productosA = productosDelArea.where((p) => p.carrusel == 'A').toList();
        final productosB = productosDelArea.where((p) => p.carrusel == 'B').toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ═══════════════════════════════════════
              // SELECTOR DE ÁREA
              // ═══════════════════════════════════════
              ValueListenableBuilder<List<dynamic>>(
                valueListenable: widget.queueManager.areasNotifier,
                builder: (context, areas, _) {
                  if (areas.isEmpty) return const SizedBox.shrink();
                  // Asegurarse de que el área seleccionada existe
                  final areaIds = areas.map((a) => a['id'] as String).toList();
                  final currentAreaId = areaIds.contains(_selectedAreaId)
                      ? _selectedAreaId
                      : areaIds.first;
                  return Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.store_rounded, color: Color(0xFF0046AD), size: 20),
                          const SizedBox(width: 10),
                          const Text(
                            'Área de la vitrina:',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: currentAreaId,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              items: areas.map<DropdownMenuItem<String>>((area) {
                                return DropdownMenuItem<String>(
                                  value: area['id'] as String,
                                  child: Text(area['nombre'] as String? ?? area['id'] as String),
                                );
                              }).toList(),
                              onChanged: (newAreaId) {
                                if (newAreaId != null) {
                                  setState(() {
                                    _selectedAreaId = newAreaId;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // ═══════════════════════════════════════
              // SECCIÓN: COLORES DEL VISOR LED TV
              // ═══════════════════════════════════════
              _buildLedColorsSection(context),
              const SizedBox(height: 20),

              // ═══════════════════════════════════════
              // SECCIÓN: LOGO DE LA TIENDA
              // ═══════════════════════════════════════
              _buildLogoSection(context),
              const SizedBox(height: 20),

              // ═══════════════════════════════════════
              // SECCIÓN: CARRUSEL IZQUIERDO (A)
              // ═══════════════════════════════════════
              _buildSectionHeader(
                context,
                icon: Icons.view_carousel_rounded,
                title: 'CARRUSEL IZQUIERDO',
                subtitle: '${productosA.length} productos',
              ),
              const SizedBox(height: 10),
              ...productosA.map((p) => _buildProductCard(context, p)),
              const SizedBox(height: 20),

              // ═══════════════════════════════════════
              // SECCIÓN: CARRUSEL DERECHO (B)
              // ═══════════════════════════════════════
              _buildSectionHeader(
                context,
                icon: Icons.view_carousel_rounded,
                title: 'CARRUSEL DERECHO',
                subtitle: '${productosB.length} productos',
              ),
              const SizedBox(height: 10),
              ...productosB.map((p) => _buildProductCard(context, p)),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  /// Muestra el diálogo del selector de color y llama al callback con el color elegido.
  void _showColorPicker(BuildContext context, Color initialColor, String title, void Function(Color) onColorSelected) {
    Color pickerColor = initialColor;
    final hexController = TextEditingController(text: colorToHex(initialColor, includeHashSign: true));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.palette_rounded, color: Color(0xFF0046AD)),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Color Picker visual
              ColorPicker(
                pickerColor: pickerColor,
                onColorChanged: (c) {
                  pickerColor = c;
                  hexController.text = colorToHex(c, includeHashSign: true);
                },
                enableAlpha: false,
                labelTypes: const [],
              ),
              const SizedBox(height: 12),
              // Campo de texto HEX
              TextField(
                controller: hexController,
                decoration: const InputDecoration(
                  labelText: 'Código HEX',
                  hintText: '#FF0000',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.tag),
                  isDense: true,
                ),
                onSubmitted: (val) {
                  try {
                    final hex = val.replaceAll('#', '');
                    final parsed = Color(int.parse('FF$hex', radix: 16));
                    pickerColor = parsed;
                    hexController.text = colorToHex(parsed, includeHashSign: true);
                  } catch (_) {}
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0046AD), foregroundColor: Colors.white),
            onPressed: () {
              onColorSelected(pickerColor);
              Navigator.pop(ctx);
            },
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
  }

  /// Construye la sección de colores del Visor LED TV para el área seleccionada.
  Widget _buildLedColorsSection(BuildContext context) {
    return ValueListenableBuilder<List<dynamic>>(
      valueListenable: widget.queueManager.areasNotifier,
      builder: (context, areas, _) {
        final areaData = areas.firstWhere(
          (a) => a['id'] == _selectedAreaId,
          orElse: () => <String, dynamic>{},
        );
        if (areaData.isEmpty) return const SizedBox.shrink();

        // Parsear los colores guardados (formato 0xFFRRGGBB)
        Color parsedPrimary;
        Color parsedSecondary;
        try {
          final pStr = (areaData['ledColorPrimary'] as String? ?? '0xFFD32F2F').replaceFirst('0x', '');
          parsedPrimary = Color(int.parse(pStr, radix: 16));
        } catch (_) { parsedPrimary = const Color(0xFFD32F2F); }
        try {
          final sStr = (areaData['ledColorSecondary'] as String? ?? '0xFFFFD600').replaceFirst('0x', '');
          parsedSecondary = Color(int.parse(sStr, radix: 16));
        } catch (_) { parsedSecondary = const Color(0xFFFFD600); }

        return Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                const Row(
                  children: [
                    Icon(Icons.tv_rounded, color: Color(0xFF0046AD), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'COLORES DEL VISOR LED TV',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Personaliza los colores de la pantalla de televisión para esta área.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 16),

                // Botones de selección de color
                Row(
                  children: [
                    // Color Primario
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Color Primario', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          const Text('Bordes, luces, divisores', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          const SizedBox(height: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              _showColorPicker(context, parsedPrimary, 'Color Primario', (newColor) {
                                final hex = '0xFF${newColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                                final secondary = '0xFF${parsedSecondary.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                                widget.queueManager.updateAreaColors(_selectedAreaId, hex, secondary);
                              });
                            },
                            child: Container(
                              height: 56,
                              decoration: BoxDecoration(
                                color: parsedPrimary,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.black12),
                                boxShadow: [BoxShadow(color: parsedPrimary.withValues(alpha: 0.5), blurRadius: 8, offset: const Offset(0, 3))],
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.colorize_rounded, color: Colors.white, size: 18),
                                  SizedBox(width: 6),
                                  Text('Cambiar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Color Secundario
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Color Secundario', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          const Text('Títulos y etiquetas', style: TextStyle(fontSize: 10, color: Colors.grey)),
                          const SizedBox(height: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              _showColorPicker(context, parsedSecondary, 'Color Secundario', (newColor) {
                                final primary = '0xFF${parsedPrimary.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                                final hex = '0xFF${newColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                                widget.queueManager.updateAreaColors(_selectedAreaId, primary, hex);
                              });
                            },
                            child: Container(
                              height: 56,
                              decoration: BoxDecoration(
                                color: parsedSecondary,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.black12),
                                boxShadow: [BoxShadow(color: parsedSecondary.withValues(alpha: 0.5), blurRadius: 8, offset: const Offset(0, 3))],
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.colorize_rounded, color: Colors.black54, size: 18),
                                  SizedBox(width: 6),
                                  Text('Cambiar', style: TextStyle(color: Colors.black54, fontWeight: FontWeight.bold, fontSize: 12)),
                                ],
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
    );
  }

  /// Construye la sección de gestión del logo.
  Widget _buildLogoSection(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            const Row(
              children: [
                Icon(
                  Icons.storefront_rounded,
                  color: Color(0xFFD32F2F),
                  size: 20,
                ),
                SizedBox(width: 8),
                Text(
                  'LOGO DE LA TIENDA',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Sube el logo que aparecerá en la barra superior de la TV.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 14),

            // Preview del logo
            Row(
              children: [
                // Logo actual o seleccionado
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _buildLogoPreview(),
                ),
                const SizedBox(width: 16),

                // Botones
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Botón seleccionar imagen
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF424242),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: _pickLogoImage,
                        icon: const Icon(Icons.photo_library_rounded, size: 18),
                        label: Text(
                          _selectedLogo != null
                              ? 'CAMBIAR SELECCIÓN'
                              : 'SELECCIONAR LOGO',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      if (_selectedLogo != null) ...[
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD32F2F),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: _isSavingLogo ? null : _saveLogo,
                          icon: _isSavingLogo
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.cloud_upload_rounded, size: 18),
                          label: Text(
                            _isSavingLogo ? 'SUBIENDO...' : 'SUBIR LOGO',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Construye el preview del logo (seleccionado localmente o desde el servidor).
  Widget _buildLogoPreview() {
    const double size = 72;

    if (_selectedLogo != null) {
      return kIsWeb
          ? Image.network(
              _selectedLogo!.path,
              width: size,
              height: size,
              fit: BoxFit.cover,
            )
          : Image.file(
              File(_selectedLogo!.path),
              width: size,
              height: size,
              fit: BoxFit.cover,
            );
    }

    return ValueListenableBuilder<String>(
      valueListenable: _controller.logoUrlNotifier,
      builder: (context, logoUrl, _) {
        if (logoUrl.isNotEmpty) {
          return CachedNetworkImage(
            imageUrl: logoUrl,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (context, url) => Container(
              width: size,
              height: size,
              color: Colors.grey[200],
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFD32F2F),
                  ),
                ),
              ),
            ),
            errorWidget: (context, url, error) => _buildDefaultLogoPlaceholder(size),
          );
        }
        return _buildDefaultLogoPlaceholder(size);
      },
    );
  }

  Widget _buildDefaultLogoPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.add_photo_alternate_rounded,
        color: Colors.grey,
        size: 32,
      ),
    );
  }

  /// Construye el header de una sección de carrusel.
  Widget _buildSectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFD32F2F), size: 22),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            letterSpacing: 0.5,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFD32F2F).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFFD32F2F),
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  /// Construye la tarjeta de edición para un producto individual.
  Widget _buildProductCard(BuildContext context, ProductoCarrusel producto) {
    final bool isSaving = _savingProductIds.contains(producto.id);
    final XFile? selectedImage = _selectedImages[producto.id];

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: isSaving
            ? const BorderSide(color: Color(0xFFD32F2F), width: 2)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row: Preview de imagen + botón seleccionar
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thumbnail del producto
                GestureDetector(
                  onTap: () => _pickImageForProduct(producto.id),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      children: [
                        _buildProductImage(producto, selectedImage),
                        // Overlay de edición
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Campos de texto
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Tag
                      _buildCompactTextField(
                        controller: _textControllers['tag_${producto.id}']!,
                        label: 'Etiqueta',
                        icon: Icons.label_rounded,
                      ),
                      const SizedBox(height: 6),
                      // Nombre
                      _buildCompactTextField(
                        controller: _textControllers['nombre_${producto.id}']!,
                        label: 'Nombre',
                        icon: Icons.title_rounded,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Descripción (fila completa)
            _buildCompactTextField(
              controller: _textControllers['desc_${producto.id}']!,
              label: 'Descripción',
              icon: Icons.description_rounded,
              maxLines: 2,
            ),
            const SizedBox(height: 6),

            // Precio + Botón guardar
            Row(
              children: [
                Expanded(
                  child: _buildCompactTextField(
                    controller: _textControllers['precio_${producto.id}']!,
                    label: 'Precio',
                    icon: Icons.attach_money_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 38,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD32F2F),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: isSaving ? null : () => _saveProduct(producto),
                    icon: isSaving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded, size: 16),
                    label: Text(
                      isSaving ? '...' : 'GUARDAR',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Indicador de imagen seleccionada pendiente
            if (selectedImage != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Nueva imagen seleccionada — presiona GUARDAR para subir',
                      style: TextStyle(
                        color: AppColors.accent,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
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

  /// Construye la imagen del producto (seleccionada localmente o del servidor).
  Widget _buildProductImage(ProductoCarrusel producto, XFile? selectedImage) {
    const double imgSize = 80;

    if (selectedImage != null) {
      return kIsWeb
          ? Image.network(
              selectedImage.path,
              width: imgSize,
              height: imgSize,
              fit: BoxFit.cover,
            )
          : Image.file(
              File(selectedImage.path),
              width: imgSize,
              height: imgSize,
              fit: BoxFit.cover,
            );
    }

    return CachedNetworkImage(
      imageUrl: producto.imagenUrl,
      width: imgSize,
      height: imgSize,
      fit: BoxFit.cover,
      placeholder: (context, url) => Container(
        width: imgSize,
        height: imgSize,
        color: Colors.grey[200],
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFFD32F2F),
            ),
          ),
        ),
      ),
      errorWidget: (context, url, error) => Container(
        width: imgSize,
        height: imgSize,
        color: Colors.grey[200],
        child: const Icon(
          Icons.broken_image_rounded,
          color: Colors.grey,
          size: 28,
        ),
      ),
    );
  }

  /// Construye un TextField compacto estilizado.
  Widget _buildCompactTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        prefixIcon: Icon(icon, size: 16, color: const Color(0xFFD32F2F)),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 32,
          minHeight: 0,
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 8,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: Color(0xFFD32F2F),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
