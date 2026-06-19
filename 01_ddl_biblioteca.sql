-- PROYECTO FINAL DE BASES DE DATOS
-- Escenario C: Biblioteca Publica
-- Script 1 de 4: DDL
-- Crea la base de datos, las tablas, llaves primarias, llaves
-- foraneas y restricciones de integridad (constraints)
-- Motor: PostgreSQL 17

-- PASO PREVIO: crear la base de datos
-- En psql ejecuta las dos lineas siguientes (quita los guiones)
-- En pgAdmin / DBeaver: crea manualmente la base "biblioteca",
-- conectate a ella y luego ejecuta el resto de este script
-- ----------------------------------------------------------------
-- CREATE DATABASE biblioteca;
-- \c biblioteca

-- LIMPIEZA: elimina las tablas si ya existen (permite re-ejecutar
-- el script sin errores). CASCADE resuelve las dependencias de FK
DROP TABLE IF EXISTS multa, reserva, devolucion, prestamo,
                    libro_autor, ejemplar, libro, autor,
                    categoria, editorial, empleado CASCADE;

-- ================================================================
-- TABLAS CATALOGO (sin dependencias)
-- ================================================================

-- editorial: casas editoriales que publican los libros
CREATE TABLE editorial (
    id_editorial INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre       VARCHAR(100) NOT NULL,
    pais         VARCHAR(60)  NOT NULL
);

-- categoria: clasificacion tematica de los libros
CREATE TABLE categoria (
    id_categoria INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre       VARCHAR(60)  NOT NULL UNIQUE,
    descripcion  VARCHAR(200)
);

-- autor: autores de los libros
CREATE TABLE autor (
    id_autor     INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre       VARCHAR(60) NOT NULL,
    apellido     VARCHAR(60) NOT NULL,
    nacionalidad VARCHAR(60)
);

-- socio: personas registradas que pueden solicitar prestamos
CREATE TABLE socio (
    id_socio       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre         VARCHAR(60)  NOT NULL,
    apellido       VARCHAR(60)  NOT NULL,
    dui            VARCHAR(10)  NOT NULL UNIQUE,
    email          VARCHAR(120) NOT NULL UNIQUE,
    telefono       VARCHAR(15),
    fecha_registro DATE NOT NULL DEFAULT CURRENT_DATE,
    -- Formato de DUI de El Salvador: 8 digitos, guion, 1 digito
    CONSTRAINT chk_socio_dui   CHECK (dui ~ '^[0-9]{8}-[0-9]$'),
    CONSTRAINT chk_socio_email CHECK (email LIKE '%@%.%')
);

-- empleado: personal de la biblioteca que procesa prestamos
-- y devoluciones
CREATE TABLE empleado (
    id_empleado        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre             VARCHAR(60) NOT NULL,
    apellido           VARCHAR(60) NOT NULL,
    cargo              VARCHAR(50) NOT NULL,
    fecha_contratacion DATE NOT NULL DEFAULT CURRENT_DATE
);

-- ================================================================
-- TABLAS CON DEPENDENCIAS
-- ================================================================

-- libro: titulo o ficha bibliografica. Pertenece a una editorial
-- y a una categoria
CREATE TABLE libro (
    id_libro         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    isbn             VARCHAR(20)  NOT NULL UNIQUE,
    titulo           VARCHAR(150) NOT NULL,
    anio_publicacion INT,
    id_editorial     INT NOT NULL,
    id_categoria     INT NOT NULL,
    CONSTRAINT chk_libro_anio CHECK (anio_publicacion BETWEEN 1450 AND 2100),
    CONSTRAINT fk_libro_editorial FOREIGN KEY (id_editorial)
        REFERENCES editorial (id_editorial)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_libro_categoria FOREIGN KEY (id_categoria)
        REFERENCES categoria (id_categoria)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- libro_autor: tabla intermedia que resuelve la relacion
-- muchos-a-muchos entre libro y autor. Llave primaria compuesta
CREATE TABLE libro_autor (
    id_libro INT NOT NULL,
    id_autor INT NOT NULL,
    CONSTRAINT pk_libro_autor PRIMARY KEY (id_libro, id_autor),
    CONSTRAINT fk_la_libro FOREIGN KEY (id_libro)
        REFERENCES libro (id_libro)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_la_autor FOREIGN KEY (id_autor)
        REFERENCES autor (id_autor)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- ejemplar: copia fisica de un libro. Un libro tiene varios
-- ejemplares. El estado controla su disponibilidad
CREATE TABLE ejemplar (
    id_ejemplar       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_libro          INT NOT NULL,
    codigo            VARCHAR(30) NOT NULL UNIQUE,
    estado            VARCHAR(15) NOT NULL DEFAULT 'disponible',
    fecha_adquisicion DATE NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT chk_ejemplar_estado
        CHECK (estado IN ('disponible', 'prestado', 'reservado', 'baja')),
    CONSTRAINT fk_ejemplar_libro FOREIGN KEY (id_libro)
        REFERENCES libro (id_libro)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- prestamo: registro de un ejemplar prestado a un socio,
-- procesado por un empleado
CREATE TABLE prestamo (
    id_prestamo    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_ejemplar    INT NOT NULL,
    id_socio       INT NOT NULL,
    id_empleado    INT NOT NULL,
    fecha_prestamo DATE NOT NULL DEFAULT CURRENT_DATE,
    fecha_limite   DATE NOT NULL,
    estado         VARCHAR(12) NOT NULL DEFAULT 'activo',
    CONSTRAINT chk_prestamo_estado CHECK (estado IN ('activo', 'devuelto')),
    CONSTRAINT chk_prestamo_fechas CHECK (fecha_limite > fecha_prestamo),
    CONSTRAINT fk_prestamo_ejemplar FOREIGN KEY (id_ejemplar)
        REFERENCES ejemplar (id_ejemplar)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_prestamo_socio FOREIGN KEY (id_socio)
        REFERENCES socio (id_socio)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_prestamo_empleado FOREIGN KEY (id_empleado)
        REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- devolucion: registro de la entrega de un prestamo. Relacion 1:1
-- con prestamo (por eso id_prestamo es UNIQUE)
CREATE TABLE devolucion (
    id_devolucion   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_prestamo     INT NOT NULL UNIQUE,
    fecha_devolucion DATE NOT NULL DEFAULT CURRENT_DATE,
    id_empleado     INT NOT NULL,
    CONSTRAINT fk_devolucion_prestamo FOREIGN KEY (id_prestamo)
        REFERENCES prestamo (id_prestamo)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_devolucion_empleado FOREIGN KEY (id_empleado)
        REFERENCES empleado (id_empleado)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- multa: sancion economica generada cuando una devolucion se
-- realiza despues de la fecha limite. Relacion 1:1 con devolucion
CREATE TABLE multa (
    id_multa         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_devolucion    INT NOT NULL,
    dias_retraso     INT NOT NULL,
    monto            NUMERIC(8,2) NOT NULL,
    estado           VARCHAR(10) NOT NULL DEFAULT 'pendiente',
    fecha_generacion DATE NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT chk_multa_dias   CHECK (dias_retraso > 0),
    CONSTRAINT chk_multa_monto  CHECK (monto >= 0),
    CONSTRAINT chk_multa_estado CHECK (estado IN ('pendiente', 'pagada')),
    CONSTRAINT fk_multa_devolucion FOREIGN KEY (id_devolucion)
        REFERENCES devolucion (id_devolucion)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- reserva: solicitud de un socio para apartar un ejemplar que esta prestado
CREATE TABLE reserva (
    id_reserva    INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_ejemplar   INT NOT NULL,
    id_socio      INT NOT NULL,
    fecha_reserva DATE NOT NULL DEFAULT CURRENT_DATE,
    estado        VARCHAR(12) NOT NULL DEFAULT 'activa',
    CONSTRAINT chk_reserva_estado
        CHECK (estado IN ('activa', 'cumplida', 'cancelada')),
    CONSTRAINT fk_reserva_ejemplar FOREIGN KEY (id_ejemplar)
        REFERENCES ejemplar (id_ejemplar)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_reserva_socio FOREIGN KEY (id_socio)
        REFERENCES socio (id_socio)
        ON UPDATE CASCADE ON DELETE CASCADE
);
