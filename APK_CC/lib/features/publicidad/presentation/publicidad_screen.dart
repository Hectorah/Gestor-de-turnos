import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/services/role_service.dart';
import '../../../core/services/queue_manager.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../theme/app_colors.dart';
import '../../role_selection/presentation/role_selection_screen.dart';
import 'publicidad_carousel_screen.dart';

class PublicidadScreen extends StatefulWidget {
  final RoleService roleService;
  final QueueManager queueManager;

  const PublicidadScreen({
    super.key,
    required this.roleService,
    required this.queueManager,
  });

  @override
  State<PublicidadScreen> createState() => _PublicidadScreenState();
}

class _PublicidadScreenState extends State<PublicidadScreen> {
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

  void _navigateToCarousel(Map<String, dynamic> seccion) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicidadCarouselScreen(
          seccion: seccion,
          queueManager: widget.queueManager,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.kioskBackground,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 4,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => _resetDeviceRole(context),
          tooltip: 'Volver',
        ),
        title: GestureDetector(
          onLongPress: () => _resetDeviceRole(context),
          behavior: HitTestBehavior.opaque,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PUBLICIDAD',
                style: TextStyle(
                  fontSize: context.isTabletOrTv ? context.sp(1.8) : context.sp(2.5),
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.0,
                ),
              ),
              const Text(
                'Seleccione una categoría',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ValueListenableBuilder<List<dynamic>>(
          valueListenable: widget.queueManager.publicidadSeccionesNotifier,
          builder: (context, secciones, _) {
            if (secciones.isEmpty) {
              return Center(
                child: Text(
                  'No hay categorías de publicidad configuradas.',
                  style: TextStyle(
                    fontSize: context.sp(2.0),
                    color: AppColors.kioskTextSecondary,
                  ),
                ),
              );
            }

            return GridView.builder(
              padding: EdgeInsets.all(context.sp(2.5)),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: context.isTabletOrTv ? 3 : 2,
                crossAxisSpacing: context.sp(2.0),
                mainAxisSpacing: context.sp(2.0),
                childAspectRatio: 1.2,
              ),
              itemCount: secciones.length,
              itemBuilder: (context, index) {
                final seccion = Map<String, dynamic>.from(secciones[index]);
                final nombre = seccion['nombre'] ?? 'Sin nombre';
                final imagenes = seccion['imagenes'] as List<dynamic>? ?? [];

                return Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(context.sp(1.5)),
                  ),
                  child: InkWell(
                    onTap: () => _navigateToCarousel(seccion),
                    borderRadius: BorderRadius.circular(context.sp(1.5)),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(context.sp(1.5)),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.primary,
                            AppColors.secondary,
                          ],
                        ),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.category_rounded,
                              size: context.sp(5.0),
                              color: Colors.white,
                            ),
                            SizedBox(height: context.hp(1.0)),
                            Text(
                              nombre.toString().toUpperCase(),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: context.isTabletOrTv ? context.sp(2.5) : context.sp(3.0),
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 1.0,
                              ),
                            ),
                            SizedBox(height: context.hp(0.5)),
                            Text(
                              '${imagenes.length} imágenes',
                              style: TextStyle(
                                fontSize: context.isTabletOrTv ? context.sp(1.5) : context.sp(1.8),
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
