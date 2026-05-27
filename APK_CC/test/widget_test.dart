import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carniceria_turnos/main.dart';
import 'package:carniceria_turnos/core/services/role_service.dart';
import 'package:carniceria_turnos/core/services/queue_manager.dart';
import 'package:carniceria_turnos/core/services/websocket_service.dart';

void main() {
  testWidgets('Prueba de humo del flujo inicial de selección de rol', (WidgetTester tester) async {
    // Configura valores iniciales de prueba para SharedPreferences
    SharedPreferences.setMockInitialValues({});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    
    final roleService = RoleService(prefs);
    final queueManager = QueueManager(prefs);
    final webSocketService = WebSocketService();

    // Renderiza la aplicación
    await tester.pumpWidget(
      MyApp(
        roleService: roleService,
        queueManager: queueManager,
        webSocketService: webSocketService,
      ),
    );

    // Verifica que se muestra la interfaz de selección de rol inicial
    expect(find.text('GESTOR DE TURNOS'), findsOneWidget);
    expect(find.text('Kiosco Digital'), findsOneWidget);
    expect(find.text('Visor LED (TV)'), findsOneWidget);
    expect(find.text('Panel de Control'), findsOneWidget);
  });
}
