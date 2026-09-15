const express = require('express');
const WebSocket = require('ws');
const http = require('http');
const os = require('os');
const path = require('path');
const fs = require('fs');
const multer = require('multer');

// Configuración del servidor
const PORT = 3005;
const app = express();
const server = http.createServer(app);
const wss = new WebSocket.Server({ server });

// Crear carpeta de uploads si no existe
const UPLOADS_DIR = path.join(__dirname, 'uploads');
if (!fs.existsSync(UPLOADS_DIR)) {
  fs.mkdirSync(UPLOADS_DIR, { recursive: true });
}

// Configuración de Multer para subida de archivos
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, UPLOADS_DIR);
  },
  filename: (req, file, cb) => {
    // Genera un nombre único: timestamp-originalname
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1E9);
    const ext = path.extname(file.originalname);
    cb(null, uniqueSuffix + ext);
  }
});

const upload = multer({
  storage,
  limits: { fileSize: 150 * 1024 * 1024 }, // 150 MB máximo para soportar videos de 60s
  fileFilter: (req, file, cb) => {
    // Aceptar si el mimetype es de imagen o video soportado
    const allowedExtensions = /\.(jpeg|jpg|png|gif|webp|mp4|webm)$/i;
    const isImageOrVideoMime = file.mimetype && (file.mimetype.startsWith('image/') || file.mimetype.startsWith('video/'));
    const isAllowedExt = allowedExtensions.test(file.originalname);
    
    if (isImageOrVideoMime || isAllowedExt) {
      cb(null, true);
    } else {
      cb(new Error(`Tipo de archivo no soportado: ${file.mimetype} (${file.originalname})`));
    }
  }
});

// Middleware CORS — Permite que cualquier origen acceda a la API y archivos
// Necesario para que imágenes y API funcionen correctamente en red local
app.use((req, res, next) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Methods', 'GET, PUT, POST, DELETE, OPTIONS');
  res.header('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') {
    return res.sendStatus(200);
  }
  next();
});

// Middleware para parsear JSON
app.use(express.json());

// Servir archivos estáticos (uploads e imágenes)
// Se configuran headers explícitos para evitar problemas de cache/MIME type
app.use('/uploads', express.static(UPLOADS_DIR, {
  setHeaders: (res, filePath) => {
    // Asegurar MIME types correctos para imágenes
    const ext = path.extname(filePath).toLowerCase();
    const mimeTypes = {
      '.jpg': 'image/jpeg',
      '.jpeg': 'image/jpeg',
      '.png': 'image/png',
      '.gif': 'image/gif',
      '.webp': 'image/webp',
      '.mp4': 'video/mp4',
      '.webm': 'video/webm'
    };
    if (mimeTypes[ext]) {
      res.setHeader('Content-Type', mimeTypes[ext]);
    }
    // Cache de 1 hora para imágenes
    res.setHeader('Cache-Control', 'public, max-age=3600');
  }
}));

// Configurar ruta para archivos web de Flutter
// Busca en múltiples ubicaciones para flexibilidad en producción
const FLUTTER_WEB_CANDIDATES = [
  path.join(__dirname, 'public'),                  // ./public/ (estructura de producción)
  path.join(__dirname, 'web'),                     // ./web/
  path.join(__dirname, 'build', 'web'),            // ./build/web/
  path.join(__dirname, '../APK_CC/build/web'),     // ../APK_CC/build/web/ (estructura de desarrollo)
  path.join(__dirname, '../build/web'),             // ../build/web/
];

let FLUTTER_WEB_PATH = null;
for (const candidate of FLUTTER_WEB_CANDIDATES) {
  if (fs.existsSync(path.join(candidate, 'index.html'))) {
    FLUTTER_WEB_PATH = candidate;
    break;
  }
}

// Verificar si se encontró la carpeta web de Flutter
if (FLUTTER_WEB_PATH) {
  console.log(`✅ Sirviendo archivos web de Flutter desde: ${FLUTTER_WEB_PATH}`);
  
  // Listar archivos para debug
  try {
    const files = fs.readdirSync(FLUTTER_WEB_PATH);
    console.log(`Archivos encontrados (${files.length}):`, files.slice(0, 10).join(', '));
    if (files.length > 10) console.log(`... y ${files.length - 10} más`);
  } catch (err) {
    console.log('Error leyendo archivos web:', err.message);
  }
} else {
  console.log('');
  console.log('⚠️  ========================================');
  console.log('⚠️  NO SE ENCONTRÓ LA APP WEB DE FLUTTER');
  console.log('⚠️  ========================================');
  console.log('');
  console.log('Ubicaciones buscadas:');
  FLUTTER_WEB_CANDIDATES.forEach(c => console.log(`  ❌ ${c}`));
  console.log('');
  console.log('SOLUCIÓN: Copia la carpeta "build/web" de Flutter dentro de');
  console.log(`          la carpeta del servidor como "web/"`);
  console.log(`          Ruta esperada: ${path.join(__dirname, 'web')}`);
  console.log('');
  // Asignar un path por defecto para que el código posterior no falle
  FLUTTER_WEB_PATH = path.join(__dirname, 'web');
}

// Estado global de la tienda (en memoria, con persistencia en disco)
const STATE_FILE = path.join(__dirname, 'store_state.json');

// Estado por defecto (se usa si no existe archivo de persistencia)
const DEFAULT_STATE = {
  areas: [
    { id: 'carniceria', nombre: 'Carnicería', currentTicket: 0, lastTicket: 0, kioskEnabled: true, apiEnabled: false, apiUrl: '', ledColorPrimary: '0xFFD32F2F', ledColorSecondary: '0xFFFFD600' }
  ],
  kioskEnabled: true,
  promoImages: [
    'https://cdn.pixabay.com/photo/2021/01/29/14/41/meat-5961273_1280.jpg',
    'https://cdn.pixabay.com/photo/2014/11/05/15/57/salmon-518032_1280.jpg'
  ],
  apiEnabled: false,
  apiUrl: '',
  colorsMap: {
    primaryColor: '24306E',
    secondaryColor: '001756',
    backgroundColor: 'EFF0F4',
    surfaceColor: 'FFFFFF',
    accentColor: '4880FF',
    darkBackgroundColor: '010A23'
  },
  productos: [
    {
      id: 1,
      areaId: 'carniceria',
      tag: 'OFERTA',
      nombre: 'Bistec de Primera',
      descripcion: 'Corte premium seleccionado\nIdeal para parrilla',
      precio: '$4.500',
      imagenUrl: 'https://images.unsplash.com/photo-1690983325551-b922137727be?w=900&h=600&fit=crop&auto=format',
      carrusel: 'A'
    },
    {
      id: 2,
      areaId: 'carniceria',
      tag: 'PREMIUM',
      nombre: 'Lomo Fino Premium',
      descripcion: 'El mejor corte de la casa\nSuave y jugoso',
      precio: '$8.200',
      imagenUrl: 'https://images.unsplash.com/photo-1690983325551-b922137727be?w=900&h=600&fit=crop&auto=format',
      carrusel: 'A'
    },
    {
      id: 3,
      areaId: 'carniceria',
      tag: 'NUEVO',
      nombre: 'Chuleta de Cerdo Ahumada',
      descripcion: 'Ahumada artesanalmente\nSabor inigualable',
      precio: '$3.800',
      imagenUrl: 'https://images.unsplash.com/photo-1603048297172-c92544798d5a?w=900&h=600&fit=crop&auto=format',
      carrusel: 'A'
    },
    {
      id: 4,
      areaId: 'carniceria',
      tag: 'ESPECIAL',
      nombre: 'Pechuga Rellena',
      descripcion: 'Rellena con queso y jamón\nLista para hornear',
      precio: '$5.500',
      imagenUrl: 'https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?w=900&h=1200&fit=crop&auto=format',
      carrusel: 'B'
    },
    {
      id: 5,
      areaId: 'carniceria',
      tag: 'BBQ',
      nombre: 'Costillas BBQ',
      descripcion: 'Marinadas 24 horas\ncon salsa artesanal',
      precio: '$7.900',
      imagenUrl: 'https://images.unsplash.com/photo-1690983330536-3b0089d07cf9?w=900&h=1200&fit=crop&auto=format',
      carrusel: 'B'
    },
    {
      id: 6,
      areaId: 'carniceria',
      tag: 'PROMO',
      nombre: 'Filete de Cerdo',
      descripcion: 'Corte fino premium\nsin grasa, listo para cocinar',
      precio: '$9.100',
      imagenUrl: 'https://images.unsplash.com/photo-1551028150-64b9f398f678?w=900&h=1200&fit=crop&auto=format',
      carrusel: 'B'
    }
  ],
  storeLogo: '',
  ticketIdCards: {},
  publicidadSecciones: [],
  publicidadConfig: {
    tiempoSegundos: 5,
    transicionTipo: 'fade' // fade, slide, none
  }
};

// Cargar estado desde disco o usar defaults
function loadState() {
  try {
    if (fs.existsSync(STATE_FILE)) {
      const data = fs.readFileSync(STATE_FILE, 'utf8');
      const saved = JSON.parse(data);
      console.log('Estado restaurado desde store_state.json');
      return saved;
    }
  } catch (e) {
    console.error('Error cargando estado persistido:', e.message);
  }
  console.log('Usando estado por defecto (primera ejecución)');
  return JSON.parse(JSON.stringify(DEFAULT_STATE));
}

// Guardar estado a disco (se llama después de cada mutación importante)
function saveState() {
  try {
    const toSave = {
      areas: storeState.areas.map(a => ({ 
        id: a.id, 
        nombre: a.nombre, 
        currentTicket: 0, 
        lastTicket: 0,
        kioskEnabled: a.kioskEnabled !== undefined ? a.kioskEnabled : true,
        apiEnabled: a.apiEnabled !== undefined ? a.apiEnabled : false,
        apiUrl: a.apiUrl !== undefined ? a.apiUrl : '',
        ledColorPrimary: a.ledColorPrimary || '0xFFD32F2F',
        ledColorSecondary: a.ledColorSecondary || '0xFFFFD600'
      })),
      productos: storeState.productos,
      storeLogo: storeState.storeLogo,
      colorsMap: storeState.colorsMap,
      promoImages: storeState.promoImages,
      publicidadSecciones: storeState.publicidadSecciones,
      publicidadConfig: storeState.publicidadConfig,
      // NI ticketIdCards (son temporales por jornada)
    };
    fs.writeFileSync(STATE_FILE, JSON.stringify(toSave, null, 2), 'utf8');
  } catch (e) {
    console.error('Error guardando estado:', e.message);
  }
}

// Inicializar estado
const loadedState = loadState();
const loadedAreas = (loadedState.areas || DEFAULT_STATE.areas).map(a => ({
  id: a.id,
  nombre: a.nombre,
  currentTicket: a.currentTicket || 0,
  lastTicket: a.lastTicket || 0,
  kioskEnabled: a.kioskEnabled !== undefined ? a.kioskEnabled : true,
  apiEnabled: a.apiEnabled !== undefined ? a.apiEnabled : false,
  apiUrl: a.apiUrl !== undefined ? a.apiUrl : '',
  ledColorPrimary: a.ledColorPrimary || '0xFFD32F2F',
  ledColorSecondary: a.ledColorSecondary || '0xFFFFD600'
}));

const loadedProductos = loadedState.productos || DEFAULT_STATE.productos;
const firstAreaId = loadedAreas.length > 0 ? loadedAreas[0].id : 'carniceria';
loadedProductos.forEach(p => {
  if (!p.areaId) {
    p.areaId = firstAreaId;
  }
});

const storeState = {
  areas: loadedAreas,
  kioskEnabled: true,
  promoImages: loadedState.promoImages || DEFAULT_STATE.promoImages,
  colorsMap: loadedState.colorsMap || DEFAULT_STATE.colorsMap,
  productos: loadedProductos,
  publicidadSecciones: loadedState.publicidadSecciones || DEFAULT_STATE.publicidadSecciones,
  publicidadConfig: loadedState.publicidadConfig || DEFAULT_STATE.publicidadConfig || { tiempoSegundos: 5, transicionTipo: 'fade' },
  storeLogo: loadedState.storeLogo || '',
  ticketIdCards: new Map(),
  connectedClients: new Set()
};

// Función para obtener la IP local de la máquina
function getLocalIP() {
  const interfaces = os.networkInterfaces();
  for (const interfaceName in interfaces) {
    for (const iface of interfaces[interfaceName]) {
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

// Función para construir la URL base del servidor
function getBaseUrl(req) {
  const host = req.headers.host || `${getLocalIP()}:${PORT}`;
  return `http://${host}`;
}

// Función para enviar el estado completo a un cliente específico
function sendFullState(client) {
  const ticketIdCardsObj = {};
  storeState.ticketIdCards.forEach((value, key) => {
    ticketIdCardsObj[key] = value;
  });
  
  client.send(JSON.stringify({
    type: 'FULL_STATE',
    data: {
      areas: storeState.areas,
      kioskEnabled: storeState.kioskEnabled,
      promoImages: storeState.promoImages,
      colorsMap: storeState.colorsMap,
      productos: storeState.productos,
      publicidadSecciones: storeState.publicidadSecciones,
      publicidadConfig: storeState.publicidadConfig,
      storeLogo: storeState.storeLogo,
      ticketIdCards: ticketIdCardsObj
    }
  }));
}

// ==========================================
// API REST — Productos de la Vitrina Digital
// ==========================================

// GET /api/productos — Obtener todos los productos
app.get('/api/productos', (req, res) => {
  res.json({
    success: true,
    data: storeState.productos
  });
});

// PUT /api/productos/update/:id — Actualizar un producto (con imagen opcional)
app.put('/api/productos/update/:id', upload.single('imagen'), (req, res) => {
  try {
    const id = parseInt(req.params.id);
    const productoIndex = storeState.productos.findIndex(p => p.id === id);
    
    if (productoIndex === -1) {
      return res.status(404).json({ success: false, error: 'Producto no encontrado' });
    }
    
    // Actualizar campos de texto si se envían
    const { tag, nombre, descripcion, precio, areaId } = req.body;
    if (tag !== undefined) storeState.productos[productoIndex].tag = tag;
    if (nombre !== undefined) storeState.productos[productoIndex].nombre = nombre;
    if (descripcion !== undefined) storeState.productos[productoIndex].descripcion = descripcion;
    if (precio !== undefined) storeState.productos[productoIndex].precio = precio;
    if (areaId !== undefined) storeState.productos[productoIndex].areaId = areaId;
    
    // Actualizar imagen si se subió una nueva
    if (req.file) {
      // Eliminar la imagen anterior si es local
      const oldUrl = storeState.productos[productoIndex].imagenUrl;
      if (oldUrl && oldUrl.includes('/uploads/')) {
        const oldFilename = path.basename(oldUrl);
        const oldPath = path.join(UPLOADS_DIR, oldFilename);
        if (fs.existsSync(oldPath)) {
          fs.unlinkSync(oldPath);
        }
      }
      
      storeState.productos[productoIndex].imagenUrl = `/uploads/${req.file.filename}`;
    }
    
    console.log(`Producto ${id} actualizado:`, storeState.productos[productoIndex].nombre);
    
    // Persistir cambios a disco
    saveState();
    
    // Broadcast a todos los clientes WebSocket
    broadcast({
      type: 'PRODUCTOS_UPDATED',
      data: { productos: storeState.productos }
    });
    
    res.json({
      success: true,
      data: storeState.productos[productoIndex]
    });
  } catch (error) {
    console.error('Error actualizando producto:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==========================================
// API REST — Logo de la Tienda
// ==========================================

// GET /api/logo — Obtener el logo actual
app.get('/api/logo', (req, res) => {
  res.json({
    success: true,
    data: { logoUrl: storeState.storeLogo }
  });
});

// POST /api/logo/update — Subir nuevo logo
app.post('/api/logo/update', upload.single('logo'), (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, error: 'No se envió ninguna imagen' });
    }
    
    // Eliminar logo anterior si es local
    if (storeState.storeLogo && storeState.storeLogo.includes('/uploads/')) {
      const oldFilename = path.basename(storeState.storeLogo);
      const oldPath = path.join(UPLOADS_DIR, oldFilename);
      if (fs.existsSync(oldPath)) {
        fs.unlinkSync(oldPath);
      }
    }
    
    storeState.storeLogo = `/uploads/${req.file.filename}`;
    
    console.log('Logo actualizado:', storeState.storeLogo);
    
    // Persistir cambios a disco
    saveState();
    
    // Broadcast a todos los clientes
    broadcast({
      type: 'LOGO_UPDATED',
      data: { logoUrl: storeState.storeLogo }
    });
    
    res.json({
      success: true,
      data: { logoUrl: storeState.storeLogo }
    });
  } catch (error) {
    console.error('Error actualizando logo:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==========================================
// API REST — Publicidad
// ==========================================

// POST /api/publicidad/upload — Subir imagen para sección de publicidad
app.post('/api/publicidad/upload', upload.single('imagen'), (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, error: 'No se envió ninguna imagen' });
    }
    const imageUrl = `/uploads/${req.file.filename}`;
    console.log('Imagen de publicidad subida:', imageUrl);
    res.json({
      success: true,
      data: { imageUrl }
    });
  } catch (error) {
    console.error('Error subiendo imagen de publicidad:', error);
    res.status(500).json({ success: false, error: error.message });
  }
});

// ==========================================
// Endpoint de estado
// ==========================================

app.get('/status', (req, res) => {
  res.json({
    status: 'online',
    connectedClients: storeState.connectedClients.size,
    storeState: {
      areas: storeState.areas,
      kioskEnabled: storeState.kioskEnabled,
      productosCount: storeState.productos.length,
      hasLogo: !!storeState.storeLogo
    }
  });
});

// ==========================================
// Endpoint de diagnóstico — para depurar problemas de imágenes
// Acceder desde el navegador: http://IP:3005/api/diagnostico
// ==========================================

app.get('/api/diagnostico', (req, res) => {
  const baseUrl = getBaseUrl(req);
  
  // 1. Verificar carpeta uploads
  const uploadsExists = fs.existsSync(UPLOADS_DIR);
  let uploadsFiles = [];
  if (uploadsExists) {
    try {
      uploadsFiles = fs.readdirSync(UPLOADS_DIR).map(f => ({
        nombre: f,
        tamaño: fs.statSync(path.join(UPLOADS_DIR, f)).size,
        urlAcceso: `${baseUrl}/uploads/${f}`
      }));
    } catch (e) {
      uploadsFiles = [{ error: e.message }];
    }
  }
  
  // 2. Verificar cada imagen de producto
  const productosCheck = storeState.productos.map(p => {
    const esLocal = p.imagenUrl && p.imagenUrl.startsWith('/uploads/');
    const esExterna = p.imagenUrl && (p.imagenUrl.startsWith('http://') || p.imagenUrl.startsWith('https://'));
    let archivoExiste = null;
    
    if (esLocal) {
      const filename = path.basename(p.imagenUrl);
      archivoExiste = fs.existsSync(path.join(UPLOADS_DIR, filename));
    }
    
    return {
      id: p.id,
      nombre: p.nombre,
      imagenUrl: p.imagenUrl,
      tipoUrl: esLocal ? 'LOCAL (/uploads/)' : esExterna ? 'EXTERNA (http/https)' : 'DESCONOCIDA',
      archivoExisteEnDisco: archivoExiste,
      urlCompleta: esLocal ? `${baseUrl}${p.imagenUrl}` : p.imagenUrl
    };
  });
  
  // 3. Verificar logo
  const logoCheck = {
    logoUrl: storeState.storeLogo,
    esLocal: storeState.storeLogo && storeState.storeLogo.startsWith('/uploads/'),
    archivoExiste: null,
    urlCompleta: null
  };
  if (logoCheck.esLocal) {
    const filename = path.basename(storeState.storeLogo);
    logoCheck.archivoExiste = fs.existsSync(path.join(UPLOADS_DIR, filename));
    logoCheck.urlCompleta = `${baseUrl}${storeState.storeLogo}`;
  }
  
  // 4. Verificar Flutter web build
  const flutterWebExists = fs.existsSync(FLUTTER_WEB_PATH);
  const flutterIndexExists = flutterWebExists && fs.existsSync(path.join(FLUTTER_WEB_PATH, 'index.html'));
  
  res.json({
    diagnostico: '🔍 Diagnóstico del servidor',
    baseUrlDetectada: baseUrl,
    timestamp: new Date().toISOString(),
    
    servidor: {
      puerto: PORT,
      ipLocal: getLocalIP(),
      uploadsDir: UPLOADS_DIR,
      flutterWebDir: FLUTTER_WEB_PATH
    },
    
    carpetaUploads: {
      existe: uploadsExists,
      cantidadArchivos: uploadsFiles.length,
      archivos: uploadsFiles
    },
    
    productos: productosCheck,
    
    logo: logoCheck,
    
    flutterWeb: {
      carpetaExiste: flutterWebExists,
      indexHtmlExiste: flutterIndexExists,
      rutaActual: FLUTTER_WEB_PATH,
      rutasBuscadas: FLUTTER_WEB_CANDIDATES.map(c => ({
        ruta: c,
        existe: fs.existsSync(path.join(c, 'index.html'))
      })),
      solucion: !flutterIndexExists 
        ? `Copia el contenido de "build/web" a: ${path.join(__dirname, 'web')}` 
        : 'OK - Flutter web encontrado'
    },
    
    instrucciones: [
      'Si archivoExisteEnDisco es false: el archivo de imagen no está en la carpeta uploads/',
      'Si tipoUrl es EXTERNA: la imagen se carga desde internet (Unsplash, etc.)',
      'Copia las URLs de "urlCompleta" y pégalas directamente en el navegador para probar',
      'Si flutterWeb.indexHtmlExiste es false: copia la carpeta build/web dentro de la carpeta del servidor como "web/"'
    ]
  });
});

// ==========================================
// Middleware de manejo de errores (debe ir DESPUÉS de las rutas)
// ==========================================

app.use((err, req, res, next) => {
  if (err instanceof multer.MulterError) {
    console.error('Error de Multer:', err.message);
    return res.status(400).json({ success: false, error: `Error de subida: ${err.message}` });
  }
  if (err) {
    console.error('Error en middleware:', err.message);
    return res.status(400).json({ success: false, error: err.message });
  }
  next();
});

// ==========================================
// SPA (Single Page Application) Routing
// Para Flutter Web: cualquier ruta no manejada debe devolver index.html
// ==========================================

app.get('*', (req, res, next) => {
  // Si es una ruta de API, continuar con el siguiente middleware
  if (req.path.startsWith('/api/') || 
      req.path.startsWith('/uploads/') || 
      req.path.startsWith('/status')) {
    return next();
  }
  
  // Verificar si el archivo solicitado existe en la carpeta web de Flutter
  if (fs.existsSync(FLUTTER_WEB_PATH)) {
    const requestedPath = path.join(FLUTTER_WEB_PATH, req.path);
    
    // Si el archivo existe, servirlo
    if (fs.existsSync(requestedPath) && fs.statSync(requestedPath).isFile()) {
      return res.sendFile(requestedPath);
    }
    
    // Si no existe el archivo, servir index.html para SPA routing
    const indexPath = path.join(FLUTTER_WEB_PATH, 'index.html');
    if (fs.existsSync(indexPath)) {
      return res.sendFile(indexPath);
    }
  }
  
  // Si no hay archivo web, devolver 404
  res.status(404).send('Página no encontrada. Ejecuta "flutter build web" primero.');
});

// ==========================================
// WebSocket — Manejo de conexiones
// ==========================================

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
        case 'ISSUE_NEW_TICKET': {
          const areaId = data.data?.areaId || 'carniceria';
          const area = storeState.areas.find(a => a.id === areaId);
          if (area) {
            area.lastTicket += 1;
            if (area.lastTicket > 99) area.lastTicket = 1;
            broadcast({
              type: 'TICKET_ISSUED',
              data: { areaId: area.id, lastTicket: area.lastTicket }
            });
          }
          break;
        }
          
        case 'CALL_NEXT_TICKET': {
          const areaId = data.data?.areaId || 'carniceria';
          const area = storeState.areas.find(a => a.id === areaId);
          if (area && area.currentTicket !== area.lastTicket) {
            area.currentTicket += 1;
            if (area.currentTicket > 99) area.currentTicket = 1;
            broadcast({
              type: 'TICKET_CALLED',
              data: { areaId: area.id, currentTicket: area.currentTicket }
            });
          }
          break;
        }
          
        case 'SET_CURRENT_TICKET': {
          const areaId = data.data?.areaId || 'carniceria';
          const area = storeState.areas.find(a => a.id === areaId);
          if (area) {
            let targetTicket = data.data.newTicketNumber;
            if (targetTicket > 99) targetTicket = 1;
            area.currentTicket = targetTicket;
            
            if (area.currentTicket > area.lastTicket && area.lastTicket !== 0) {
              area.lastTicket = area.currentTicket;
            }
            
            broadcast({
              type: 'TICKET_UPDATED',
              data: { 
                areaId: area.id,
                currentTicket: area.currentTicket,
                lastTicket: area.lastTicket 
              }
            });
          }
          break;
        }

        case 'RESET_QUEUE': {
          const areaId = data.data?.areaId;
          if (areaId) {
            const area = storeState.areas.find(a => a.id === areaId);
            if (area) {
              area.currentTicket = 0;
              area.lastTicket = 0;
            }
          } else {
            // Reiniciar todas si no se especifica
            storeState.areas.forEach(a => {
              a.currentTicket = 0;
              a.lastTicket = 0;
            });
          }
          broadcast({
            type: 'QUEUE_RESET',
            data: { areas: storeState.areas }
          });
          break;
        }

        case 'ADD_AREA': {
          const newArea = data.data?.area;
          if (newArea && !storeState.areas.some(a => a.id === newArea.id)) {
            newArea.currentTicket = 0;
            newArea.lastTicket = 0;
            newArea.kioskEnabled = newArea.kioskEnabled !== undefined ? newArea.kioskEnabled : true;
            newArea.apiEnabled = newArea.apiEnabled !== undefined ? newArea.apiEnabled : false;
            newArea.apiUrl = newArea.apiUrl !== undefined ? newArea.apiUrl : '';
            storeState.areas.push(newArea);
            
            // Generar automáticamente los 6 productos de vitrina para esta nueva área
            const baseId = storeState.productos.length > 0 ? Math.max(...storeState.productos.map(p => p.id)) + 1 : 1;
            const carruseles = ['A', 'A', 'A', 'B', 'B', 'B'];
            const tags = ['OFERTA', 'PREMIUM', 'NUEVO', 'ESPECIAL', 'BBQ', 'PROMO'];
            const nombres = [
              'Bistec de Primera', 
              'Lomo Fino Premium', 
              'Chuleta de Cerdo', 
              'Pechuga Rellena', 
              'Costillas BBQ', 
              'Filete de Cerdo'
            ];
            const precios = ['$4.50', '$8.20', '$3.80', '$5.50', '$7.90', '$9.10'];
            
            for (let i = 0; i < 6; i++) {
              storeState.productos.push({
                id: baseId + i,
                areaId: newArea.id,
                tag: tags[i],
                nombre: `${nombres[i]} (${newArea.nombre})`,
                descripcion: `Descripción del producto ${nombres[i]}`,
                precio: precios[i],
                imagenUrl: '',
                carrusel: carruseles[i]
              });
            }
            
            saveState();
            broadcast({ type: 'AREAS_UPDATED', data: { areas: storeState.areas } });
            broadcast({ type: 'PRODUCTOS_UPDATED', data: { productos: storeState.productos } });
          }
          break;
        }

        case 'UPDATE_AREA': {
          const updatedArea = data.data?.area;
          if (updatedArea) {
            const index = storeState.areas.findIndex(a => a.id === updatedArea.id);
            if (index !== -1) {
              if (updatedArea.nombre !== undefined) storeState.areas[index].nombre = updatedArea.nombre;
              if (updatedArea.ledColorPrimary !== undefined) storeState.areas[index].ledColorPrimary = updatedArea.ledColorPrimary;
              if (updatedArea.ledColorSecondary !== undefined) storeState.areas[index].ledColorSecondary = updatedArea.ledColorSecondary;
              saveState();
              broadcast({ type: 'AREAS_UPDATED', data: { areas: storeState.areas } });
            }
          }
          break;
        }

        case 'DELETE_AREA': {
          const areaId = data.data?.areaId;
          if (areaId && storeState.areas.length > 1) {
            storeState.areas = storeState.areas.filter(a => a.id !== areaId);
            storeState.productos = storeState.productos.filter(p => p.areaId !== areaId);
            saveState();
            broadcast({ type: 'AREAS_UPDATED', data: { areas: storeState.areas } });
            broadcast({ type: 'PRODUCTOS_UPDATED', data: { productos: storeState.productos } });
          }
          break;
        }
          
        case 'SET_KIOSK_ENABLED': {
          const areaId = data.data?.areaId;
          const enabled = data.data?.enabled;
          const area = storeState.areas.find(a => a.id === areaId);
          if (area) {
            area.kioskEnabled = enabled;
            saveState();
            broadcast({
              type: 'AREAS_UPDATED',
              data: { areas: storeState.areas }
            });
          }
          break;
        }
          
        case 'UPDATE_PROMO_IMAGES':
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
          
        case 'UPDATE_PUBLICIDAD_SECCIONES':
          storeState.publicidadSecciones = data.data.publicidadSecciones;
          saveState(); // Guardamos porque es algo estático importante
          broadcast({
            type: 'PUBLICIDAD_SECCIONES_UPDATED',
            data: { publicidadSecciones: storeState.publicidadSecciones }
          });
          break;

        case 'UPDATE_PUBLICIDAD_CONFIG':
          storeState.publicidadConfig = data.data.publicidadConfig;
          saveState();
          broadcast({
            type: 'PUBLICIDAD_CONFIG_UPDATED',
            data: { publicidadConfig: storeState.publicidadConfig }
          });
          break;

        case 'UPDATE_API_CONFIG': {
          const areaId = data.data?.areaId;
          const apiEnabled = data.data?.apiEnabled;
          const apiUrl = data.data?.apiUrl;
          const area = storeState.areas.find(a => a.id === areaId);
          if (area) {
            area.apiEnabled = apiEnabled;
            area.apiUrl = apiUrl;
            saveState();
            broadcast({
              type: 'AREAS_UPDATED',
              data: { areas: storeState.areas }
            });
          }
          break;
        }
          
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
  console.log(`- Áreas configuradas: ${storeState.areas.length}`);
  storeState.areas.forEach(a => {
    console.log(`  * [${a.id}] ${a.nombre}: Turno ${a.currentTicket}/${a.lastTicket}`);
  });
  console.log(`- Kiosco habilitado: ${storeState.kioskEnabled}`);
  console.log(`- Productos en vitrina: ${storeState.productos.length}`);
  console.log(`- Logo configurado: ${storeState.storeLogo ? 'Sí' : 'No'}`);
  console.log(`- Clientes conectados: ${storeState.connectedClients.size}`);
  console.log('=========================================');
  console.log('API REST disponible:');
  console.log(`  GET  /api/productos`);
  console.log(`  PUT  /api/productos/update/:id`);
  console.log(`  GET  /api/logo`);
  console.log(`  POST /api/logo/update`);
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