import 'package:shared_preferences/shared_preferences.dart';

/// Roles disponibles para el dispositivo en el sistema de turnos.
enum DeviceRole {
  kiosk('kiosk'),
  led('led'),
  control('control'),
  publicidad('publicidad');

  final String value;
  const DeviceRole(this.value);

  /// Obtiene un [DeviceRole] a partir de su representación en String.
  static DeviceRole? fromString(String? val) {
    if (val == null) return null;
    return DeviceRole.values.firstWhere(
      (element) => element.value == val,
      orElse: () => DeviceRole.kiosk,
    );
  }
}

/// Servicio para gestionar la persistencia y lectura del rol del dispositivo.
class RoleService {
  static const String _roleKey = 'device_role_key';
  final SharedPreferences _prefs;

  RoleService(this._prefs);

  /// Obtiene el rol configurado actualmente en el dispositivo.
  DeviceRole? getSelectedRole() {
    final String? roleStr = _prefs.getString(_roleKey);
    return DeviceRole.fromString(roleStr);
  }

  /// Guarda el rol seleccionado del dispositivo de forma persistente.
  Future<bool> saveRole(DeviceRole role) async {
    return await _prefs.setString(_roleKey, role.value);
  }

  /// Borra el rol del dispositivo, forzando la pantalla de selección al iniciar.
  Future<bool> clearRole() async {
    return await _prefs.remove(_roleKey);
  }

  /// Verifica si el dispositivo ya tiene un rol asignado.
  bool hasAssignedRole() {
    return _prefs.containsKey(_roleKey);
  }

  /// Getter para acceder a las preferencias compartidas
  SharedPreferences get prefs => _prefs;
}
