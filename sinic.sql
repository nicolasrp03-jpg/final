-- =============================================================
--  SINIC V1.0  |  Modelo LADM-COL  |  Base de Datos Catastral
--  Sistema Nacional de Información Catastral - Colombia (IGAC)
-- =============================================================
--
--  CONEXIÓN DESDE LA PÁGINA WEB:
--    Host:     localhost
--    Puerto:   5432
--    Usuario:  postgres
--    Contraseña: postgres
--    Base de datos: sinic_catastro
--
--  INSTRUCCIONES PARA IMPORTAR EN pgAdmin:
--    1. Clic derecho en "Databases" → Create → Database
--    2. Nombre: sinic_catastro  →  Save
--    3. Clic derecho en "sinic_catastro" → Query Tool
--    4. File → Open → seleccionar este archivo  (o pegar el contenido)
--    5. Ejecutar con F5
-- =============================================================


-- ─────────────────────────────────────────────────────────────
-- 1. EXTENSIÓN ESPACIAL PostGIS
-- ─────────────────────────────────────────────────────────────
CREATE EXTENSION IF NOT EXISTS postgis;


-- ─────────────────────────────────────────────────────────────
-- 2. ELIMINAR TABLAS SI EXISTEN (permite reimportar limpio)
-- ─────────────────────────────────────────────────────────────
DROP TABLE IF EXISTS lc_derecho          CASCADE;
DROP TABLE IF EXISTS lc_unidad_espacial  CASCADE;
DROP TABLE IF EXISTS lc_topografia       CASCADE;
DROP TABLE IF EXISTS lc_cartografia      CASCADE;
DROP TABLE IF EXISTS lc_interesado       CASCADE;
DROP TABLE IF EXISTS lc_predio           CASCADE;


-- ─────────────────────────────────────────────────────────────
-- 3. TABLAS DEL MODELO (idénticas a las que usa la página web)
-- ─────────────────────────────────────────────────────────────

-- ▸ Tabla 1: UNIDAD ADMINISTRATIVA (Predio)
--   Ruta API: GET/POST/PUT/DELETE  /api/predios
CREATE TABLE lc_predio (
    id                     SERIAL        PRIMARY KEY,
    numero_predial         VARCHAR(30)   UNIQUE NOT NULL,
    matricula_inmobiliaria VARCHAR(20)   UNIQUE,
    nombre                 VARCHAR(100),
    departamento           VARCHAR(50)   DEFAULT 'Cundinamarca',
    municipio              VARCHAR(50)   DEFAULT 'Bogotá D.C.',
    tipo_predio            VARCHAR(20)   NOT NULL
        CHECK (tipo_predio IN ('Urbano','Rural')),
    avaluo_catastral       NUMERIC(15,2) NOT NULL DEFAULT 0.00,
    area_registrada_m2     NUMERIC(12,2) NOT NULL DEFAULT 0.00,
    estado                 VARCHAR(20)   DEFAULT 'Activo'
);

-- ▸ Tabla 2: INTERESADOS (Party)
--   Ruta API: GET/POST/PUT/DELETE  /api/interesados
CREATE TABLE lc_interesado (
    id               SERIAL        PRIMARY KEY,
    tipo_documento   VARCHAR(10)   NOT NULL
        CHECK (tipo_documento IN ('CC','NIT','CE','TI','PAS')),
    documento        VARCHAR(20)   UNIQUE NOT NULL,
    nombre           VARCHAR(150)  NOT NULL,
    correo           VARCHAR(100),
    telefono         VARCHAR(20),
    tipo_interesado  VARCHAR(20)   NOT NULL
        CHECK (tipo_interesado IN ('Persona Natural','Persona Jurídica'))
);

-- ▸ Tabla 3: DERECHOS / RRR (Rights, Restrictions & Responsibilities)
--   Ruta API: POST /api/interesados/derechos
CREATE TABLE lc_derecho (
    id             SERIAL        PRIMARY KEY,
    predio_id      INT           REFERENCES lc_predio(id)     ON DELETE CASCADE,
    interesado_id  INT           REFERENCES lc_interesado(id) ON DELETE CASCADE,
    tipo_derecho   VARCHAR(50)   NOT NULL
        CHECK (tipo_derecho IN ('Propietario','Poseedor','Usufructuario','Arrendatario','Nudo Propietario')),
    participacion  NUMERIC(5,2)  NOT NULL DEFAULT 100.00
        CHECK (participacion > 0 AND participacion <= 100),
    fecha_registro TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_predio_interesado UNIQUE (predio_id, interesado_id)
);

-- ▸ Tabla 4: UNIDAD ESPACIAL (SpatialUnit)
--   Ruta API: GET/POST/PUT/DELETE  /api/unidades-espaciales
--   La columna "geom" aparece en el mapa como polígono azul (Terreno) o verde (Construcción)
CREATE TABLE lc_unidad_espacial (
    id                   SERIAL        PRIMARY KEY,
    predio_id            INT           REFERENCES lc_predio(id) ON DELETE CASCADE,
    codigo_unidad        VARCHAR(50)   UNIQUE NOT NULL,
    tipo_unidad_espacial VARCHAR(30)   NOT NULL
        CHECK (tipo_unidad_espacial IN ('Terreno','Construcción','Unidad de Construcción')),
    area_m2              NUMERIC(12,2) NOT NULL,
    piso                 INT           DEFAULT 1,
    geom                 GEOMETRY(Geometry, 4326) NOT NULL
);
CREATE INDEX idx_unidad_espacial_geom ON lc_unidad_espacial USING gist(geom);

-- ▸ Tabla 5: TOPOGRAFÍA Y REPRESENTACIÓN
--   Ruta API: GET/POST/PUT/DELETE  /api/topografia
--   Puntos (rojo) y líneas de lindero (rojo punteado) en el mapa
CREATE TABLE lc_topografia (
    id                   SERIAL       PRIMARY KEY,
    predio_id            INT          REFERENCES lc_predio(id) ON DELETE CASCADE,
    codigo_punto         VARCHAR(50)  NOT NULL,
    tipo_elemento        VARCHAR(30)  NOT NULL
        CHECK (tipo_elemento IN ('Punto de Límite','Línea de Colindancia','Punto de Control')),
    metodo_levantamiento VARCHAR(50)  NOT NULL
        CHECK (metodo_levantamiento IN ('GPS/GNSS','Estación Total','Digitalización','Aerofotogrametría')),
    precision_m          NUMERIC(4,2) DEFAULT 0.05,
    geom                 GEOMETRY(Geometry, 4326) NOT NULL
);
CREATE INDEX idx_topografia_geom ON lc_topografia USING gist(geom);

-- ▸ Tabla 6: CARTOGRAFÍA CATASTRAL
--   Ruta API: GET/POST/PUT/DELETE  /api/cartografia
--   Sectores (morado) y manzanas (gris) en el mapa
CREATE TABLE lc_cartografia (
    id             SERIAL       PRIMARY KEY,
    codigo_sector  VARCHAR(50)  NOT NULL,
    escala         VARCHAR(15)  DEFAULT '1:1000',
    fecha_edicion  DATE         DEFAULT CURRENT_DATE,
    tipo_capa      VARCHAR(30)  NOT NULL
        CHECK (tipo_capa IN ('Límite de Sector','Manzana Catastral','Zona Homogénea')),
    geom           GEOMETRY(Geometry, 4326) NOT NULL
);
CREATE INDEX idx_cartografia_geom ON lc_cartografia USING gist(geom);


-- ─────────────────────────────────────────────────────────────
-- 4. DATOS INICIALES
--    Zona: Chapinero Norte, Bogotá D.C. — WGS84 (EPSG:4326)
-- ─────────────────────────────────────────────────────────────

-- 4.1  Predios ─────────────────────────────────────────────────
INSERT INTO lc_predio
    (numero_predial, matricula_inmobiliaria, nombre, departamento, municipio,
     tipo_predio, avaluo_catastral, area_registrada_m2, estado)
VALUES
    ('110010102000300040005000000001','50C-1234567',
     'Finca El Chapinero',       'Cundinamarca','Bogotá D.C.','Rural',  450000000, 1200, 'Activo'),
    ('110010102000300040005000000002','50C-7654321',
     'Predio Urbano Los Nogales','Cundinamarca','Bogotá D.C.','Urbano', 890000000,  350, 'Activo'),
    ('110010102000300040005000000003','50C-9876543',
     'Edificio Santa Fe',        'Cundinamarca','Bogotá D.C.','Urbano',1200000000, 500, 'Activo');

-- 4.2  Interesados ─────────────────────────────────────────────
INSERT INTO lc_interesado
    (tipo_documento, documento, nombre, correo, telefono, tipo_interesado)
VALUES
    ('CC', '1018456789',  'Juan Carlos Pérez Gómez',    'juan.perez@email.com',     '3151234567','Persona Natural'),
    ('NIT','900123456-1', 'Constructora Andina S.A.S.', 'contacto@andinasas.com',   '6013456789','Persona Jurídica'),
    ('CC', '52456789',    'María Helena Restrepo',      'maria.restrepo@email.com', '3109876543','Persona Natural'),
    ('CE', 'E87654321',   'John Doe Smith',             'john.doe@email.com',       '3201112222','Persona Natural');

-- 4.3  Derechos / RRR ──────────────────────────────────────────
INSERT INTO lc_derecho (predio_id, interesado_id, tipo_derecho, participacion) VALUES
    (1, 1, 'Propietario', 100.00),
    (2, 2, 'Propietario',  60.00),
    (2, 3, 'Propietario',  40.00),
    (3, 4, 'Poseedor',    100.00);

-- 4.4  Unidades Espaciales (geometrías visibles en el mapa) ────
-- Terreno Finca El Chapinero  ← polígono azul en el mapa
INSERT INTO lc_unidad_espacial
    (predio_id, codigo_unidad, tipo_unidad_espacial, area_m2, piso, geom)
VALUES (1, 'UE-001-TERRENO', 'Terreno', 1200.00, 1,
    ST_GeomFromText('POLYGON((-74.0620 4.6480,-74.0600 4.6480,-74.0600 4.6495,-74.0620 4.6495,-74.0620 4.6480))',4326));

-- Casa principal (construcción) ← polígono verde en el mapa
INSERT INTO lc_unidad_espacial
    (predio_id, codigo_unidad, tipo_unidad_espacial, area_m2, piso, geom)
VALUES (1, 'UE-001-CASA', 'Construcción', 180.00, 1,
    ST_GeomFromText('POLYGON((-74.0615 4.6483,-74.0605 4.6483,-74.0605 4.6490,-74.0615 4.6490,-74.0615 4.6483))',4326));

-- Terreno Los Nogales
INSERT INTO lc_unidad_espacial
    (predio_id, codigo_unidad, tipo_unidad_espacial, area_m2, piso, geom)
VALUES (2, 'UE-002-TERRENO', 'Terreno', 350.00, 1,
    ST_GeomFromText('POLYGON((-74.0595 4.6480,-74.0580 4.6480,-74.0580 4.6495,-74.0595 4.6495,-74.0595 4.6480))',4326));

-- Terreno Edificio Santa Fe
INSERT INTO lc_unidad_espacial
    (predio_id, codigo_unidad, tipo_unidad_espacial, area_m2, piso, geom)
VALUES (3, 'UE-003-TERRENO', 'Terreno', 500.00, 1,
    ST_GeomFromText('POLYGON((-74.0620 4.6460,-74.0600 4.6460,-74.0600 4.6475,-74.0620 4.6475,-74.0620 4.6460))',4326));

-- 4.5  Topografía (puntos y linderos visibles en el mapa) ──────
-- Vértices del polígono Finca El Chapinero  ← puntos rojos
INSERT INTO lc_topografia
    (predio_id, codigo_punto, tipo_elemento, metodo_levantamiento, precision_m, geom)
VALUES
    (1,'P-101','Punto de Límite','GPS/GNSS',0.02,
        ST_GeomFromText('POINT(-74.0620 4.6480)',4326)),
    (1,'P-102','Punto de Límite','GPS/GNSS',0.02,
        ST_GeomFromText('POINT(-74.0600 4.6480)',4326)),
    (1,'P-103','Punto de Límite','GPS/GNSS',0.02,
        ST_GeomFromText('POINT(-74.0600 4.6495)',4326)),
    (1,'P-104','Punto de Límite','GPS/GNSS',0.02,
        ST_GeomFromText('POINT(-74.0620 4.6495)',4326)),
    -- Punto de control geodésico  ← punto amarillo
    (1,'GPS-REF-01','Punto de Control','GPS/GNSS',0.005,
        ST_GeomFromText('POINT(-74.0610 4.6500)',4326));

-- Linderos (líneas punteadas rojas)
INSERT INTO lc_topografia
    (predio_id, codigo_punto, tipo_elemento, metodo_levantamiento, precision_m, geom)
VALUES
    (1,'LIN-01','Línea de Colindancia','Digitalización',0.05,
        ST_GeomFromText('LINESTRING(-74.0620 4.6480,-74.0600 4.6480)',4326)),
    (1,'LIN-02','Línea de Colindancia','Digitalización',0.05,
        ST_GeomFromText('LINESTRING(-74.0600 4.6480,-74.0600 4.6495)',4326));

-- 4.6  Cartografía Catastral ───────────────────────────────────
-- Límite de Sector  ← polígono morado punteado
INSERT INTO lc_cartografia
    (codigo_sector, escala, fecha_edicion, tipo_capa, geom)
VALUES
    ('SEC-0201','1:2000','2026-01-15','Límite de Sector',
        ST_GeomFromText('POLYGON((-74.0640 4.6450,-74.0570 4.6450,-74.0570 4.6510,-74.0640 4.6510,-74.0640 4.6450))',4326));

-- Manzana Catastral  ← polígono gris claro
INSERT INTO lc_cartografia
    (codigo_sector, escala, fecha_edicion, tipo_capa, geom)
VALUES
    ('SEC-0201-MANZ01','1:1000','2026-02-20','Manzana Catastral',
        ST_GeomFromText('POLYGON((-74.0625 4.6478,-74.0575 4.6478,-74.0575 4.6498,-74.0625 4.6498,-74.0625 4.6478))',4326));

-- Zona Homogénea
INSERT INTO lc_cartografia
    (codigo_sector, escala, fecha_edicion, tipo_capa, geom)
VALUES
    ('SEC-0201-ZH05','1:1000','2026-03-10','Zona Homogénea',
        ST_GeomFromText('POLYGON((-74.0625 4.6455,-74.0595 4.6455,-74.0595 4.6475,-74.0625 4.6475,-74.0625 4.6455))',4326));


-- ─────────────────────────────────────────────────────────────
-- 5. VERIFICACIÓN — conteo de registros por tabla
-- ─────────────────────────────────────────────────────────────
SELECT 'lc_predio'           AS tabla, COUNT(*) AS registros FROM lc_predio          UNION ALL
SELECT 'lc_interesado'       AS tabla, COUNT(*) AS registros FROM lc_interesado       UNION ALL
SELECT 'lc_derecho'          AS tabla, COUNT(*) AS registros FROM lc_derecho          UNION ALL
SELECT 'lc_unidad_espacial'  AS tabla, COUNT(*) AS registros FROM lc_unidad_espacial  UNION ALL
SELECT 'lc_topografia'       AS tabla, COUNT(*) AS registros FROM lc_topografia       UNION ALL
SELECT 'lc_cartografia'      AS tabla, COUNT(*) AS registros FROM lc_cartografia;


-- ─────────────────────────────────────────────────────────────
-- 6. CONSULTAS DE EJEMPLO (mismas que devuelve la página web)
-- ─────────────────────────────────────────────────────────────

-- Predios con sus geometrías en GeoJSON (igual que /api/unidades-espaciales)
SELECT
    p.nombre                            AS predio,
    p.tipo_predio,
    u.codigo_unidad,
    u.tipo_unidad_espacial,
    u.area_m2,
    ST_AsGeoJSON(u.geom)::json          AS geojson,
    ST_AsText(u.geom)                   AS wkt
FROM lc_predio p
JOIN lc_unidad_espacial u ON p.id = u.predio_id
ORDER BY p.id;

-- Interesados y sus derechos (igual que /api/interesados)
SELECT
    i.nombre                                AS interesado,
    i.tipo_documento || ' ' || i.documento  AS identificacion,
    i.tipo_interesado,
    d.tipo_derecho,
    d.participacion                         AS porcentaje,
    p.nombre                                AS predio,
    p.numero_predial
FROM lc_interesado i
JOIN lc_derecho d ON i.id = d.interesado_id
JOIN lc_predio  p ON p.id = d.predio_id
ORDER BY i.nombre;

-- Topografía con geometrías (igual que /api/topografia)
SELECT
    p.nombre                   AS predio,
    t.codigo_punto,
    t.tipo_elemento,
    t.metodo_levantamiento,
    t.precision_m,
    GeometryType(t.geom)       AS tipo_geom,
    ST_AsGeoJSON(t.geom)::json AS geojson
FROM lc_topografia t
JOIN lc_predio p ON p.id = t.predio_id
ORDER BY t.id;

-- Cartografía catastral (igual que /api/cartografia)
SELECT
    c.codigo_sector,
    c.tipo_capa,
    c.escala,
    c.fecha_edicion,
    ST_AsGeoJSON(c.geom)::json AS geojson
FROM lc_cartografia c
ORDER BY c.id;
