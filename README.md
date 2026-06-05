# Sistema de Gestión Catastral - SINIC V1.0 (LADM-COL)

Este proyecto es una aplicación web espacial interactiva (Frontend + Backend + Base de Datos Espacial) para la gestión de datos catastrales bajo el estándar obligatorio colombiano **LADM-COL / SINIC V1.0** (Modelo de Aplicación para el Sistema Nacional de Información Catastral).

Permite administrar de forma integral:
1. **Unidades Administrativas (Predios)**: Información alfanumérica, jurídica y económica del predio.
2. **Interesados y Derechos (RRR)**: Propietarios, poseedores, y usufructuarios vinculados con sus porcentajes de participación.
3. **Unidades Espaciales**: Representación geográfica de terrenos y construcciones.
4. **Topografía y Representación**: Vértices, linderos y puntos de control geodésicos del levantamiento.
5. **Cartografía Catastral**: Sectores catastrales, manzanas y zonas físicas homogéneas.

---

## Estructura del Repositorio

```text
/final
├── docker-compose.yml       # Orquestación de base de datos PostGIS (Opcional)
├── .gitignore               # Configuración de exclusión para Git
├── README.md                # Manual de instalación y uso (este archivo)
├── db/
│   ├── init.sql             # Script DDL de creación de tablas y activación de PostGIS
│   └── sample_data.sql      # Datos semilla espaciales realistas en Bogotá, Colombia
├── backend/
│   ├── package.json         # Dependencias del backend (Express, pg, cors)
│   ├── server.js            # Servidor API principal y estadísticas del Dashboard
│   ├── db.js                # Conector a base de datos (Pool de PostgreSQL)
│   ├── .env                 # Variables de entorno (credenciales de base de datos)
│   └── routes/              # Endpoints CRUD con salida GeoJSON espacial
└── frontend/
    ├── package.json         # Dependencias (React, Leaflet, Lucide)
    ├── vite.config.js       # Configuración de empaquetado de Vite
    ├── index.html           # Plantilla base HTML con cargue de estilos Leaflet
    └── src/
        ├── main.jsx         # Punto de entrada de React
        ├── App.jsx          # Enrutamiento de vistas y Sidebar de navegación
        ├── App.css          # Estilos CSS de alta fidelidad con glassmorphism
        └── components/      # Componentes (Dashboard, Visor de Mapas y CRUDs)
```

---

## Guía de Configuración Paso a Paso

### 1. Configuración de la Base de Datos Espacial en pgAdmin

Para abrir y configurar la base de datos catastral en **pgAdmin**:

1. Abra **pgAdmin** y conéctese a su servidor PostgreSQL local.
2. Haga clic derecho en **Databases** y seleccione **Create** -> **Database...**
3. Nombre la base de datos como **`sinic_catastro`** y haga clic en **Save**.
4. Seleccione la base de datos creada, haga clic derecho y abra la herramienta **Query Tool**.
5. Abra el archivo **`db/init.sql`** en pgAdmin (o copie y pegue su contenido en la consola de consultas) y ejecútelo (F5). Esto activará la extensión espacial **PostGIS** y creará las tablas con índices espaciales.
6. Abra el archivo **`db/sample_data.sql`** en pgAdmin y ejecútelo (F5) para poblar la base de datos con los registros catastrales y geometrías espaciales de prueba (ubicadas en Bogotá).

### 2. Configurar y Ejecutar el Backend (Node.js)

1. Abra una terminal en la carpeta `backend`:
   ```bash
   cd backend
   ```
2. Instale las dependencias de Node.js:
   ```bash
   npm install
   ```
3. Abra el archivo **`backend/.env`** y modifique las variables según la configuración de su PostgreSQL local en pgAdmin (ejemplo: cambiar el puerto a `5432` si su PostgreSQL local corre en ese puerto predeterminado):
   ```env
   PORT=5000
   DB_HOST=localhost
   DB_PORT=5432  # Cambie a 5433 si usa la base de datos Docker
   DB_USER=su_usuario_postgres
   DB_PASSWORD=su_contraseña
   DB_NAME=sinic_catastro
   ```
4. Inicie el servidor de la API:
   ```bash
   npm start
   ```
   El servidor se ejecutará en [http://localhost:5000](http://localhost:5000).

### 3. Configurar y Ejecutar el Frontend (React + Vite)

1. Abra otra terminal en la carpeta `frontend`:
   ```bash
   cd frontend
   ```
2. Instale las dependencias del frontend:
   ```bash
   npm install
   ```
3. Inicie el servidor de desarrollo de Vite:
   ```bash
   npm run dev
   ```
4. Abra su navegador web en la dirección indicada (generalmente [http://localhost:5173](http://localhost:5173)).

---

## Características Especiales de la Aplicación

- **Modo Demostración Offline Automático**: Si el backend o la base de datos están apagados, la aplicación continuará funcionando en modo simulado local. Podrá interactuar con las tablas, editar datos, crear registros y ver las geometrías en el visor de mapas sin que la aplicación falle.
- **Visualizador Geográfico**: Leaflet permite alternar entre mapa de calles, mapa oscuro y vista satelital híbrida, desplegando capas diferenciadas para Unidades Espaciales, Linderos y Cartografía con popups informativos interactivos.
- **Conformidad con LADM-COL**: Estructura de tablas coherente con las clases centrales del modelo núcleo e interrelaciones de derechos (RRR).
