const express = require('express');
const WebSocket = require('ws');
const http = require('http');
const os = require('os');

// Configuración del servidor
const PORT = 3005;
const app = express();
const server = http.createServer(app);
const wss = new WebSocket.Server({ server });

// Estado global de la tienda (en memoria)
const storeState = {
  currentTicket: 0,
  lastTicket: 0,
  kioskEnabled: true,
  promoImages: [
    'https://images.unsplash.com/photo-1544025162-d76694265947?w=800&auto=format&fit=crop&q=60',
    'https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=800&auto=format&fit=crop&q=60',
    'https://images.unsplash.com/photo-1551028150-64b9f398f678?w=800&auto=format&fit=crop&q=60'
  ],
  colorsMap: {
    primaryColor: '24306E',
    secondaryColor: '001756',
    backgroundColor: 'EFF0F4',
    surfaceColor: 'FFFFFF',
    accentColor: '4880FF',
    darkBackgroundColor: '010A23'
  },
  // Nuevo: Mapa de cédulas por número de turno
  ticketIdCards: new Map(), // {ticketNumber: idCard}
  connectedClients: new Set()
};

// Función para obtener la IP local de la máquina
function getLocalIP() {
  const interfaces = os.networkInterfaces();
  for (const interfaceName in interfaces) {
    for (const iface of interfaces[interfaceName]) {
      // Ignorar direcciones internas y no IPv4
      if (iface.family === 'IPv4' && !iface.internal) {
        return iface.address;
      }
    }
  }
  return '127.0.0.1';
}

// Función para broadcast a todos los clientes conectados
function broadcast(message) {
  const messageStr = JSON.stringify(message);
  storeState.connectedClients.forEach(client => {
    if (client.readyState === WebSocket.OPEN) {
      client.send(messageStr);
    }
  });
}

// Función para enviar el estado completo a un cliente específico
function sendFullState(client) {
  // Convertir Map a objeto para JSON
  const ticketIdCardsObj = {};
  storeState.ticketIdCards.forEach((value, key) => {
    ticketIdCardsObj[key] = value;
  });
  
  client.send(JSON.stringify({
    type: 'FULL_STATE',
    data: {
      currentTicket: storeState.currentTicket,
      lastTicket: storeState.lastTicket,
      kioskEnabled: storeState.kioskEnabled,
      promoImages: storeState.promoImages,
      colorsMap: storeState.colorsMap,
      ticketIdCards: ticketIdCardsObj
    }
  }));
}

// Manejo de conexiones WebSocket
wss.on('connection', (ws) => {
  console.log('Nuevo cliente conectado');
  storeState.connectedClients.add(ws);
  
  // Enviar estado completo al nuevo cliente
  sendFullState(ws);
  
  // Manejo de mensajes del cliente
  ws.on('message', (message) => {
    try {
      const data = JSON.parse(message.toString());
      console.log('Mensaje recibido:', data.type);
      
      switch (data.type) {
        case 'ISSUE_NEW_TICKET':
          // ✅ COLA CIRCULAR: Si pasa de 99, se reinicia a 1
          storeState.lastTicket += 1;
          if (storeState.lastTicket > 99) {
            storeState.lastTicket = 1;
          }
          broadcast({
            type: 'TICKET_ISSUED',
            data: { lastTicket: storeState.lastTicket }
          });
          break;
          
        case 'CALL_NEXT_TICKET':
          // ✅ COLA CIRCULAR: Se puede avanzar si el turno actual no ha alcanzado al último emitido
          if (storeState.currentTicket !== storeState.lastTicket) {
            storeState.currentTicket += 1;
            if (storeState.currentTicket > 99) {
              storeState.currentTicket = 1;
            }
            broadcast({
              type: 'TICKET_CALLED',
              data: { currentTicket: storeState.currentTicket }
            });
          }
          break;
          
        case 'SET_CURRENT_TICKET':
          let targetTicket = data.data.newTicketNumber;
          if (targetTicket > 99) {
            targetTicket = 1;
          }
          storeState.currentTicket = targetTicket;
          
          // Sincronizar el último ticket si el carnicero fuerza un salto de rango
          if (storeState.currentTicket > storeState.lastTicket && storeState.lastTicket !== 0) {
            storeState.lastTicket = storeState.currentTicket;
          }
          
          broadcast({
            type: 'TICKET_UPDATED',
            data: { 
              currentTicket: storeState.currentTicket,
              lastTicket: storeState.lastTicket 
            }
          });
          break;
          
        case 'SET_KIOSK_ENABLED':
          storeState.kioskEnabled = data.data.enabled;
          broadcast({
            type: 'KIOSK_STATUS_CHANGED',
            data: { kioskEnabled: storeState.kioskEnabled }
          });
          break;
          
        case 'UPDATE_PROMO_IMAGES':
          storeState.promoImages = data.data.newUrls;
          broadcast({
            type: 'PROMO_IMAGES_UPDATED',
            data: { promoImages: storeState.promoImages }
          });
          break;
          
        case 'RESET_QUEUE':
          storeState.currentTicket = 0;
          storeState.lastTicket = 0;
          broadcast({
            type: 'QUEUE_RESET',
            data: { 
              currentTicket: storeState.currentTicket,
              lastTicket: storeState.lastTicket 
            }
          });
          break;
          
        case 'UPDATE_COLORS':
          storeState.colorsMap = data.data.colorsMap;
          broadcast({
            type: 'COLORS_UPDATED',
            data: { colorsMap: storeState.colorsMap }
          });
          break;
          
        case 'SET_TICKET_ID_CARD':
          const { ticketNumber, idCard } = data.data;
          storeState.ticketIdCards.set(ticketNumber, idCard);
          broadcast({
            type: 'TICKET_ID_CARD_SET',
            data: { ticketNumber, idCard }
          });
          break;
          
        case 'PING':
          ws.send(JSON.stringify({ type: 'PONG' }));
          break;
      }
    } catch (error) {
      console.error('Error procesando mensaje:', error);
    }
  });
  
  // Manejo de desconexión
  ws.on('close', () => {
    console.log('Cliente desconectado');
    storeState.connectedClients.delete(ws);
  });
  
  ws.on('error', (error) => {
    console.error('Error en WebSocket:', error);
    storeState.connectedClients.delete(ws);
  });
});

// Endpoint HTTP para verificar estado del servidor
app.get('/status', (req, res) => {
  res.json({
    status: 'online',
    connectedClients: storeState.connectedClients.size,
    storeState: storeState
  });
});

// Servir archivos estáticos si es necesario
app.use(express.static('public'));

// Iniciar servidor
server.listen(PORT, () => {
  const localIP = getLocalIP();
  console.log('=========================================');
  console.log('Servidor de Turnos Carnicería');
  console.log('=========================================');
  console.log(`Servidor HTTP corriendo en: http://localhost:${PORT}`);
  console.log(`Servidor WebSocket corriendo en: ws://localhost:${PORT}`);
  console.log(`IP local para dispositivos: ${localIP}:${PORT}`);
  console.log('=========================================');
  console.log('Estado inicial:');
  console.log(`- Turno actual: ${storeState.currentTicket}`);
  console.log(`- Último turno: ${storeState.lastTicket}`);
  console.log(`- Kiosco habilitado: ${storeState.kioskEnabled}`);
  console.log(`- Clientes conectados: ${storeState.connectedClients.size}`);
  console.log('=========================================');
  console.log('Esperando conexiones de dispositivos...');
});

// Manejo de cierre limpio
process.on('SIGINT', () => {
  console.log('\nApagando servidor...');
  wss.close(() => {
    console.log('Servidor WebSocket cerrado');
    server.close(() => {
      console.log('Servidor HTTP cerrado');
      process.exit(0);
    });
  });
});