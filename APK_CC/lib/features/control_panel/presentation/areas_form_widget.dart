import 'package:flutter/material.dart';
import '../../../core/services/queue_manager.dart';
import '../../../theme/app_colors.dart';

class AreasFormWidget extends StatefulWidget {
  final QueueManager queueManager;

  const AreasFormWidget({super.key, required this.queueManager});

  @override
  State<AreasFormWidget> createState() => _AreasFormWidgetState();
}

class _AreasFormWidgetState extends State<AreasFormWidget> {
  void _showAreaDialog([Map<String, dynamic>? area]) {
    final isEditing = area != null;
    final idController = TextEditingController(text: area?['id'] ?? '');
    final nameController = TextEditingController(text: area?['nombre'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEditing ? 'Editar Área' : 'Nueva Área'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: idController,
              enabled: !isEditing,
              decoration: const InputDecoration(
                labelText: 'ID (sin espacios, ej: turnero)',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Nombre visible (ej: Turnero)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final id = idController.text.trim();
              final nombre = nameController.text.trim();
              if (id.isEmpty || nombre.isEmpty) return;

              if (isEditing) {
                widget.queueManager.updateArea({'id': id, 'nombre': nombre});
              } else {
                widget.queueManager.addArea({'id': id, 'nombre': nombre});
              }
              Navigator.pop(ctx);
            },
            child: Text(isEditing ? 'Guardar' : 'Crear'),
          ),
        ],
      ),
    );
  }

  void _deleteArea(String areaId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Área'),
        content: const Text('¿Estás seguro de eliminar esta área? Los turnos se perderán.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              widget.queueManager.deleteArea(areaId);
              Navigator.pop(ctx);
            },
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<dynamic>>(
      valueListenable: widget.queueManager.areasNotifier,
      builder: (context, areas, _) {
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showAreaDialog(),
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text('Nueva Área', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          body: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: areas.length,
            itemBuilder: (context, index) {
              final area = areas[index];
              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.blueAccent,
                    child: Icon(Icons.category, color: Colors.white),
                  ),
                  title: Text(
                    area['nombre'] ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('ID: ${area['id']} | Turno actual: ${area['currentTicket']}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showAreaDialog(area),
                      ),
                      if (areas.length > 1)
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteArea(area['id']),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
