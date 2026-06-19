-- Script 2 de 4: DML
-- Carga de datos representativos y consistentes
-- IMPORTANTE: ejecutar DESPUES del script DDL (01_ddl_biblioteca.sql)
-- y ANTES de crear los triggers (script 4)

-- editorial: 12 casas editoriales
INSERT INTO editorial (nombre, pais) VALUES
('Editorial Santillana', 'España'),
('Fondo de Cultura Economica', 'Mexico'),
('Editorial Planeta', 'España'),
('Alfaguara', 'España'),
('Penguin Random House', 'Estados Unidos'),
('Anagrama', 'España'),
('Tusquets Editores', 'España'),
('Editorial Oceano', 'Mexico'),
('Editorial Norma', 'Colombia'),
('Siglo XXI Editores', 'Mexico'),
('Ediciones SM', 'España'),
('Catedra', 'España');

-- categoria: 10 categorias tematicas
INSERT INTO categoria (nombre, descripcion) VALUES
('Novela', 'Obras narrativas de ficcion extensa'),
('Cuento', 'Narraciones breves de ficcion'),
('Poesia', 'Obras en verso'),
('Historia', 'Textos sobre hechos historicos'),
('Ciencia', 'Divulgacion y textos cientificos'),
('Tecnologia', 'Informatica e ingenieria'),
('Infantil', 'Literatura para ninos'),
('Biografia', 'Relatos de vida de personas reales'),
('Ensayo', 'Textos argumentativos y de opinion'),
('Arte', 'Pintura, musica y artes visuales');

-- autor: 60 autores generados a partir de arreglos de nombres
INSERT INTO autor (nombre, apellido, nacionalidad)
SELECT (ARRAY['Maria','Jose','Carlos','Ana','Luis','Sofia','Jorge','Carmen','Diego','Lucia'])[1 + (g % 10)],
    (ARRAY['Hernandez','Lopez','Martinez','Garcia','Rodriguez','Gonzalez','Perez','Ramirez','Flores','Rivera','Gomez','Diaz'])[1 + (g % 12)],
    (ARRAY['Salvadoreña','Mexicana','Argentina','Española','Colombiana','Chilena'])[1 + (g % 6)]
FROM generate_series(1, 60) AS g;

-- socio: 120 socios. El DUI cumple el formato 8 digitos - 1 digito;
-- el email y el DUI son unicos gracias al contador g
INSERT INTO socio (nombre, apellido, dui, email, telefono, fecha_registro)
SELECT (ARRAY['Maria','Jose','Carlos','Ana','Luis','Sofia','Jorge','Carmen','Diego','Lucia'])[1 + (g % 10)],
    (ARRAY['Hernandez','Lopez','Martinez','Garcia','Rodriguez','Gonzalez','Perez','Ramirez','Flores','Rivera','Gomez','Diaz'])[1 + (g % 12)],
    LPAD(g::text, 8, '0') || '-' || (g % 10)::text,
    'socio' || g || '@correo.com',
       '7' || LPAD(((g * 37) % 9999999)::text, 7, '0'),
       CURRENT_DATE - ((g * 5) % 1000)
FROM generate_series(1, 120) AS g;

-- empleado: 8 empleados de la biblioteca
INSERT INTO empleado (nombre, apellido, cargo, fecha_contratacion) VALUES
('Roberto', 'Mejia',     'Bibliotecario',          '2019-03-15'),
('Patricia', 'Cruz',     'Auxiliar de biblioteca', '2020-07-01'),
('Fernando', 'Aguilar',  'Encargado de prestamos', '2018-01-20'),
('Gabriela', 'Castro',   'Bibliotecaria',          '2021-09-10'),
('Mauricio', 'Romero',   'Auxiliar de biblioteca', '2022-02-14'),
('Andrea',   'Valencia', 'Encargada de catalogo',  '2017-11-05'),
('Oscar',    'Pineda',   'Administrador',          '2016-06-30'),
('Veronica', 'Salinas',  'Auxiliar de biblioteca', '2023-01-09');

-- libro: 120 libros. titulo armado con arreglos para dar variedad;
-- isbn unico; editorial (1-12) y categoria (1-10) validas
INSERT INTO libro (isbn, titulo, anio_publicacion, id_editorial, id_categoria)
SELECT '978-' || LPAD(g::text, 9, '0'),
    (ARRAY['El misterio de','La sombra de','Cronica de','Historia de','El viaje a',
            'Cartas desde','La casa de','El jardin de','Memorias de','El ultimo'])[1 + (g % 10)]
    || ' ' ||
    (ARRAY['la montaña','el rio','Macondo','la luna','los sueños','la frontera',
            'el silencio','la primavera','la ciudad','el norte','los espejos','el tiempo'])[1 + (g % 12)],
    1950 + (g % 75),
    1 + (g % 12),
    1 + (g % 10)
FROM generate_series(1, 120) AS g;

-- libro_autor: cada libro tiene un autor principal; uno de cada
-- tres libros tiene un segundo autor (demuestra la relacion N:M)
INSERT INTO libro_autor (id_libro, id_autor)
SELECT g, 1 + (g % 60)
FROM generate_series(1, 120) AS g;

INSERT INTO libro_autor (id_libro, id_autor)
SELECT g, 1 + ((g + 30) % 60)
FROM generate_series(1, 120) AS g
WHERE g % 3 = 0;

-- ejemplar: 250 copias fisicas. (g*13)%120 reparte las copias
-- entre los 120 libros (cada libro queda con ~2 ejemplares)
-- Los ejemplares 201-250 quedaran sin prestarse nunca (a proposito,
-- para la consulta de "ejemplares nunca prestados")
INSERT INTO ejemplar (id_libro, codigo, estado, fecha_adquisicion)
SELECT 1 + ((g * 13) % 120),
    'EJ-' || LPAD(g::text, 5, '0'),
    'disponible',
       CURRENT_DATE - ((g * 11) % 800)
FROM generate_series(1, 250) AS g;

-- prestamo: 200 prestamos. Cada prestamo usa un ejemplar distinto
-- (id_ejemplar = g) para que ningun ejemplar este prestado dos
-- veces a la vez. fecha_limite = fecha_prestamo + 14 dias
-- El 30% queda 'activo' y el 70% 'devuelto'
INSERT INTO prestamo (id_ejemplar, id_socio, id_empleado, fecha_prestamo, fecha_limite, estado)
SELECT g,
    1 + (g % 120),
    1 + (g % 8),
       CURRENT_DATE - ((g * 3) % 330),
       CURRENT_DATE - ((g * 3) % 330) + 14,
    CASE WHEN g % 10 < 3 THEN 'activo' ELSE 'devuelto' END
FROM generate_series(1, 200) AS g;

-- devolucion: solo para los prestamos 'devuelto'. El desfase
-- (id_prestamo % 8) - 5 da fechas entre 5 dias antes y 2 dias
-- despues del limite, por lo que ~25% se devuelven con retraso
INSERT INTO devolucion (id_prestamo, fecha_devolucion, id_empleado)
SELECT p.id_prestamo,
    p.fecha_limite + ((p.id_prestamo % 8) - 5),
    1 + (p.id_prestamo % 8)
FROM prestamo p
WHERE p.estado = 'devuelto';

-- multa: solo para las devoluciones con retraso real. El monto es
-- 0.50 por dia de retraso. Algunas quedan 'pagada' y otras
-- 'pendiente' (las pendientes sirven para varias consultas)
INSERT INTO multa (id_devolucion, dias_retraso, monto, estado, fecha_generacion)
SELECT d.id_devolucion,
    (d.fecha_devolucion - p.fecha_limite),
       (d.fecha_devolucion - p.fecha_limite) * 0.50,
    CASE WHEN d.id_devolucion % 3 = 0 THEN 'pagada' ELSE 'pendiente' END,
    d.fecha_devolucion
FROM devolucion d
JOIN prestamo p ON p.id_prestamo = d.id_prestamo
WHERE d.fecha_devolucion > p.fecha_limite;

-- reserva: 30 reservas sobre ejemplares que estan prestados
-- (un socio distinto al que lo tiene en prestamo), tal como dice
-- la regla "los ejemplares pueden reservarse si estan en prestamo"
INSERT INTO reserva (id_ejemplar, id_socio, fecha_reserva, estado)
SELECT p.id_ejemplar,
    1 + ((p.id_socio + 5) % 120),
    CURRENT_DATE - (p.id_prestamo % 20),
    'activa'
FROM prestamo p
WHERE p.estado = 'activo'
LIMIT 30;

-- AJUSTE DE CONSISTENCIA:
-- los ejemplares que tienen un prestamo activo deben quedar con
-- estado 'prestado' (los demas siguen 'disponible')
UPDATE ejemplar
SET estado = 'prestado'
WHERE id_ejemplar IN (SELECT id_ejemplar FROM prestamo WHERE estado = 'activo');
