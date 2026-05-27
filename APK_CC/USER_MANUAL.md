# MANUAL DE INSTALACIÓN Y USO - SISTEMA DE TURNOS MULTI-ROL (WEBSOCKET REAL-TIME)

## 📌 1. Introducción y Arquitectura del Sistema

Este sistema de turnos de última generación está diseñado bajo una arquitectura de **APK Único**. Esto significa que el mismo archivo instalador (.apk) sirve para los tres dispositivos clave del local (Kiosco, Panel de Control y Visor LED), optimizando los costos de mantenimiento, actualización e infraestructura.

El sistema de sincronización funciona de forma local en tiempo real sin necesidad de Internet a través de un servidor centralizado de WebSockets que se ejecuta de fondo en la computadora principal del establecimiento comercial.

```mermaid
graph TD
    A[Kiosco Cliente - Tablet/Tlf] -- "1. Envía Cédula + Turno (ws://)" --> B((Servidor WebSocket Local - PC))
    C[Panel de Control - Carnicero] -- "2. Llama Siguiente / Modifica" --> B
    B -- "3. Broadcast en Tiempo Real (ws://)" --> D[Visor LED - Smart TV / TV Box]
    B -- "4. Sincroniza Estados" --> A
    B -- "5. Sincroniza Estados" --> C
```

---

## ⚙️ 2. Requisitos de Hardware y Conectividad Local

Para lograr que los dispositivos se comuniquen de forma instantánea y robusta sin depender de conexiones a Internet (ideal para la estabilidad comercial en Venezuela), se requiere montar una **Red de Área Local (LAN)**:

| Componente | Hardware Recomendado | Sistema Operativo | Conectividad |
| :--- | :--- | :--- | :--- |
| **Servidor Central** | Laptop o Computadora de mostrador / caja | Windows 10/11 o Linux | Cable Ethernet o Wi-Fi |
| **Kiosco Digital** | Tablet de 10" o teléfono inteligente de gran escala | Android 9.0 o superior | Wi-Fi (Misma Red que la PC) |
| **Visor LED (TV)** | Smart TV con Android TV / Fire OS o TV Box genérico | Android TV 9.0 o superior | Wi-Fi / Cable Ethernet |
| **Panel de Control** | Smartphone o tableta en área de carniceros | Android 9.0 o superior | Wi-Fi (Misma Red que la PC) |

> [!IMPORTANT]  
> Todos los dispositivos móviles y la laptop/PC servidora **deben estar conectados obligatoriamente al mismo enrutador o red Wi-Fi local**.

---

## 💻 3. Configuración del Servidor y Red Local (PC)

### Paso A: Obtener la IP Local de la Computadora
Para que las pantallas se conecten, debes averiguar cuál es la dirección IP real de la PC en tu red local:
1. En tu computadora con Windows, presiona las teclas `Win + R`, escribe `cmd` y presiona **Enter**.
2. En la consola negra, escribe el siguiente comando y presiona **Enter**:
   ```bash
   ipconfig
   ```
3. Ubica la sección que corresponda a tu conexión (generalmente **Adaptador de LAN inalámbrica Wi-Fi** o **Adaptador Ethernet**).
4. Busca la línea que dice **Dirección IPv4** (ejemplo: `192.168.1.15`). Anota este número.

### Paso B: Abrir el Puerto 3005 en el Firewall de Windows (Obligatorio)
Por defecto, Windows bloquea conexiones externas para proteger el sistema. Debemos habilitar el puerto `3005` para que el Kiosco, la TV y los teléfonos de los carniceros puedan comunicarse con la PC:
1. Abre el menú Inicio de Windows y escribe **Firewall de Windows Defender con seguridad avanzada**.
2. En la columna izquierda, haz clic en **Reglas de entrada** (Inbound Rules).
3. En la columna derecha, haz clic en **Nueva regla...**
4. Sigue los pasos del asistente:
   * **Tipo de regla:** Selecciona **Puerto** $\rightarrow$ Siguiente.
   * **Protocolo y puertos:** Elige **TCP** y en *Puertos locales específicos* escribe `3005` $\rightarrow$ Siguiente.
   * **Acción:** Selecciona **Permitir la conexión** $\rightarrow$ Siguiente.
   * **Perfil:** Deja marcadas las tres opciones (Dominio, Privado, Público) $\rightarrow$ Siguiente.
   * **Nombre:** Escribe un nombre identificativo (ejemplo: `Servidor de Turnos`) y haz clic en **Finalizar**.

---

## 🚀 4. Puesta en Marcha del Servidor en Producción (PM2)

Para asegurar que el servidor web nunca se apague al cerrar la ventana del Símbolo del Sistema o la consola, utilizaremos **PM2**, la herramienta líder de nivel profesional para procesos de Node.js en segundo plano:

1. Instala PM2 de forma global en tu máquina (solo se requiere hacer una vez):
   ```bash
   npm install -g pm2
   ```
2. Accede a la carpeta del servidor e inicia la aplicación de forma persistente:
   ```bash
   # Dentro de la carpeta "server" de tu servidor
   pm2 start server.js --name "api-turnos"
   ```
3. El servidor ya está corriendo invisible de fondo. Puedes cerrar todas las consolas tranquilamente.
   * **Ver estado en vivo:** `pm2 status`
   * **Ver logs / registros en tiempo real:** `pm2 logs api-turnos`
   * **Detener el servidor:** `pm2 stop api-turnos`
   * **Iniciar con Windows:** Si deseas que arranque automáticamente al encender la PC, puedes usar la herramienta `pm2-windows-startup`.

---

## 📱 5. Instalación y Configuración de los Dispositivos (APK)

1. Transfiere e instala el archivo APK generado (`app-release.apk`) en todos los dispositivos de la tienda.
2. Al iniciar la app por primera vez, verás la pantalla de **Configuración de Red**.
3. **Ingresa la IP del Servidor:**
   * **IP del Servidor:** Ingresa la IP de tu PC que anotaste en el *Paso A* (ej: `192.168.1.15`).
   * **Puerto:** Mantén el valor por defecto: `3005`.
4. Presiona **CONECTAR**.
   * *La aplicación ahora validará de manera estricta y real la conexión física con la computadora servidora. Si hay un bloqueo de Firewall o error de IP, la app te lo advertirá explícitamente.*
5. Una vez conectado exitosamente, la app te guiará al menú de **Selección de Roles** para asignar la función de ese dispositivo.

---

## 📖 6. Guía de Uso por Rol Comercial

### 📱 A. Kiosco Digital (Pantalla de Clientes)
* **Ingreso:** El cliente introduce su cédula usando el teclado táctil de alta visibilidad (máximo 8 dígitos). El sistema formatea automáticamente agregando los puntos de separación.
* **Confirmación:** Al presionar confirmar (✔), la app valida que el formato sea correcto. Si es correcto, emite de forma instantánea el número de ticket y lo asocia a su cédula en el servidor de forma síncrona.
* **Seguridad:** Si el mostrador suspende la cola por alta saturación o cierre de jornada, el kiosco cambia de inmediato y de forma autónoma a la pantalla de **"COLA SUSPENDIDA"**, bloqueando el teclado físico.

### 📺 B. Visor LED (Pantalla de TV / Clientes)
* **Monitoreo:** Presenta en la televisión el turno que se está atendiendo en formato gigante con efecto neón de alto contraste para visibilidad a larga distancia.
* **Animación e Indicador:** Cada vez que el carnicero llama a un nuevo cliente, el número en pantalla realiza una animación fluida de escala (latido) combinada con una alerta acústica para notificar a los clientes en el local comercial.
* **Publicidad Dinámica:** Muestra un carrusel publicitario lateral con ofertas de la tienda que se cambian de forma instantánea desde el mostrador.

### 👨‍🍳 C. Panel de Control (Pantalla de Carnicero / Administrador)
* **Operación Diaria (Pestaña 1):** Un botón gigante para **LLAMAR SIGUIENTE**. Al pulsarlo, avanza la cola y emite el broadcast al visor LED instantáneamente.
* **Emergencias:** Si por algún motivo el carnicero necesita cambiar el turno a un número en particular, cuenta con la herramienta de **Controles de Emergencia** ("Cambiar turno actual a: [ XX ]") que fuerza la numeración en la TV de forma manual en tiempo real.
* **Gestión Comercial (Pestaña 2):** Permite cambiar las imágenes de la TV pegando enlaces separados por comas, suspender la cola del kiosco de forma remota o hacer el reinicio a cero de los contadores al iniciar el día.

---

## 🔄 7. Gesto de Seguridad de Reconfiguración de Rol

Si en algún momento requieres cambiar la función de un dispositivo (ejemplo: cambiar un celular de mostrador para que actúe como kiosco temporal):
1. **En Smartphones y Tablets:** Realiza una **presión larga y sostenida de 3 segundos (Long Press)** en la barra de título superior de la pantalla. La aplicación vibrará fuertemente, borrará su rol almacenado y te devolverá a la selección inicial.
2. **En Televisores/Smart TVs:** Conecta un ratón USB temporal y haz un click largo sostenido en la barra superior o usa el botón de reconfiguración del menú oculto.
