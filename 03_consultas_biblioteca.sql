-- Script 3 de 4: CONSULTAS SQL
-- Incluye funciones de texto, de fecha, de agregacion y uniones
-- de multiples tablas
-- Ejecutar despues del DDL y el DML

-- CONSULTA 1: Libros mas prestados en los ultimos 3 meses
-- Funciones: INITCAP (texto), INTERVAL/CURRENT_DATE (fecha),
-- COUNT/GROUP BY (agregacion), union de 3 tablas
SELECT l.id_libro,
      INITCAP(l.titulo)        AS titulo,
      COUNT(p.id_prestamo)     AS veces_prestado
FROM libro l
JOIN ejemplar e ON e.id_libro = l.id_libro
JOIN prestamo p ON p.id_ejemplar = e.id_ejemplar
WHERE p.fecha_prestamo >= CURRENT_DATE - INTERVAL '3 months'
GROUP BY l.id_libro, l.titulo
ORDER BY veces_prestado DESC, titulo
LIMIT 10;

-- CONSULTA 2: Socios con multas pendientes y total adeudado
-- Funciones: concatenacion e INITCAP (texto), COUNT/SUM
-- (agregacion), union de 4 tablas
SELECT s.id_socio,
      INITCAP(s.nombre || ' ' || s.apellido) AS socio,
      s.email,
      COUNT(m.id_multa)  AS multas_pendientes,
      SUM(m.monto)       AS total_adeudado
FROM socio s
JOIN prestamo p   ON p.id_socio = s.id_socio
JOIN devolucion d ON d.id_prestamo = p.id_prestamo
JOIN multa m      ON m.id_devolucion = d.id_devolucion
WHERE m.estado = 'pendiente'
GROUP BY s.id_socio, s.nombre, s.apellido, s.email
ORDER BY total_adeudado DESC;

-- CONSULTA 3: Autores con mayor numero de titulos en el catalogo
-- Funciones: UPPER y concatenacion (texto), COUNT/GROUP BY
-- (agregacion), union con la tabla intermedia N:M
SELECT a.id_autor,
      UPPER(a.apellido) || ', ' || a.nombre AS autor,
      a.nacionalidad,
      COUNT(la.id_libro) AS total_titulos
FROM autor a
JOIN libro_autor la ON la.id_autor = a.id_autor
GROUP BY a.id_autor, a.apellido, a.nombre, a.nacionalidad
ORDER BY total_titulos DESC, autor
LIMIT 10;

-- CONSULTA 4: Ejemplares que nunca han sido prestados
-- Funciones: INITCAP (texto), union de 2 tablas, subconsulta con NOT EXISTS
SELECT e.id_ejemplar,
      e.codigo,
      INITCAP(l.titulo) AS titulo,
      e.estado
FROM ejemplar e
JOIN libro l ON l.id_libro = e.id_libro
WHERE NOT EXISTS (
    SELECT 1 FROM prestamo p WHERE p.id_ejemplar = e.id_ejemplar
)
ORDER BY e.id_ejemplar;

-- CONSULTA 5: Empleado que ha procesado mas prestamos en el mes actual
-- Funciones: DATE_TRUNC (fecha), concatenacion (texto),
-- COUNT/GROUP BY (agregacion), union de 2 tablas
SELECT em.id_empleado,
      em.nombre || ' ' || em.apellido AS empleado,
      em.cargo,
      COUNT(p.id_prestamo) AS prestamos_procesados
FROM empleado em
JOIN prestamo p ON p.id_empleado = em.id_empleado
WHERE DATE_TRUNC('month', p.fecha_prestamo) = DATE_TRUNC('month', CURRENT_DATE)
GROUP BY em.id_empleado, em.nombre, em.apellido, em.cargo
ORDER BY prestamos_procesados DESC
LIMIT 1;

-- CONSULTA 6: Prestamos vencidos que aun no se devuelven, con los
-- dias de atraso acumulados
-- Funciones: resta de fechas (fecha), INITCAP/concatenacion (texto), union de 4 tablas
SELECT p.id_prestamo,
      INITCAP(s.nombre || ' ' || s.apellido) AS socio,
      l.titulo,
      p.fecha_limite,
      (CURRENT_DATE - p.fecha_limite) AS dias_de_atraso
FROM prestamo p
JOIN socio s    ON s.id_socio = p.id_socio
JOIN ejemplar e ON e.id_ejemplar = p.id_ejemplar
JOIN libro l    ON l.id_libro = e.id_libro
WHERE p.estado = 'activo'
  AND p.fecha_limite < CURRENT_DATE
ORDER BY dias_de_atraso DESC;

-- CONSULTA 7: Busqueda de libros cuyo titulo contiene "luna"
-- Funciones de texto: ILIKE (busqueda sin distinguir mayusculas), INITCAP, LENGTH
SELECT id_libro,
      INITCAP(titulo)  AS titulo,
      LENGTH(titulo)   AS largo_titulo,
      anio_publicacion
FROM libro
WHERE titulo ILIKE '%luna%'
ORDER BY titulo;

-- CONSULTA 8: Recaudacion de multas agrupada por mes
-- Funciones: TO_CHAR (fecha a texto), COUNT/SUM/AVG/ROUND (agregacion)
SELECT TO_CHAR(fecha_generacion, 'YYYY-MM')   AS mes,
      COUNT(*)                               AS cantidad_multas,
      SUM(monto)                             AS total_recaudado,
      ROUND(AVG(dias_retraso), 1)            AS promedio_dias_retraso
FROM multa
GROUP BY TO_CHAR(fecha_generacion, 'YYYY-MM')
ORDER BY mes;

-- CONSULTA 9: Cantidad de socios inscritos por año
-- Funciones: EXTRACT (fecha), COUNT/GROUP BY (agregacion)
SELECT EXTRACT(YEAR FROM fecha_registro)::int AS anio,
      COUNT(*) AS socios_inscritos
FROM socio
GROUP BY EXTRACT(YEAR FROM fecha_registro)
ORDER BY anio;

-- CONSULTA 10: Disponibilidad de ejemplares por categoria
-- Funciones: COUNT con FILTER y HAVING (agregacion), union de 3 tablas
SELECT c.nombre AS categoria,
      COUNT(e.id_ejemplar) AS total_ejemplares,
      COUNT(*) FILTER (WHERE e.estado = 'disponible') AS disponibles,
      COUNT(*) FILTER (WHERE e.estado = 'prestado')   AS prestados
FROM categoria c
JOIN libro l    ON l.id_categoria = c.id_categoria
JOIN ejemplar e ON e.id_libro = l.id_libro
GROUP BY c.nombre
HAVING COUNT(e.id_ejemplar) > 0
ORDER BY total_ejemplares DESC;
