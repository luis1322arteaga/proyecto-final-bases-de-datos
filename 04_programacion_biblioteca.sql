-- Script 4 de 4: PROGRAMACION EN LA BASE DE DATOS
-- Funciones, trigger y procedimiento almacenado, con demostracion
-- Ejecutar despues del DDL y el DML

-- ================================================================
-- FUNCIONES
-- ================================================================

-- FUNCION 1: fn_calcular_monto_multa
-- Devuelve el monto de la multa segun los dias de retraso, a razon
-- de $0.50 por dia. Si no hay retraso, devuelve 0
CREATE OR REPLACE FUNCTION fn_calcular_monto_multa(p_dias_retraso INT)
RETURNS NUMERIC AS $$
DECLARE
    v_tarifa_diaria CONSTANT NUMERIC := 0.50;
BEGIN
    IF p_dias_retraso <= 0 THEN
        RETURN 0;
    END IF;
    RETURN p_dias_retraso * v_tarifa_diaria;
END;
$$ LANGUAGE plpgsql;

-- FUNCION 2: fn_socio_prestamos_activos
-- Devuelve cuantos prestamos activos tiene un socio. La usa el
-- procedimiento para validar el limite de prestamos
CREATE OR REPLACE FUNCTION fn_socio_prestamos_activos(p_id_socio INT)
RETURNS INT AS $$
DECLARE
    v_total INT;
BEGIN
    SELECT COUNT(*) INTO v_total
    FROM prestamo
    WHERE id_socio = p_id_socio AND estado = 'activo';
    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

-- ================================================================
-- TRIGGER
-- ================================================================

-- TRIGGER: tr_devolucion_genera_multa
-- Al insertar una devolucion, marca el prestamo como devuelto,
-- libera el ejemplar y, si la devolucion fue tardia, genera la
-- multa automaticamente usando fn_calcular_monto_multa
CREATE OR REPLACE FUNCTION trg_generar_multa()
RETURNS TRIGGER AS $$
DECLARE
    v_fecha_limite DATE;
    v_id_ejemplar  INT;
    v_dias_retraso INT;
BEGIN
    -- Obtener datos del prestamo asociado a la devolucion
    SELECT fecha_limite, id_ejemplar
    INTO v_fecha_limite, v_id_ejemplar
    FROM prestamo
    WHERE id_prestamo = NEW.id_prestamo;

    -- Marcar el prestamo como devuelto y liberar el ejemplar
    UPDATE prestamo SET estado = 'devuelto' WHERE id_prestamo = NEW.id_prestamo;
    UPDATE ejemplar SET estado = 'disponible' WHERE id_ejemplar = v_id_ejemplar;

    -- Calcular los dias de retraso
    v_dias_retraso := NEW.fecha_devolucion - v_fecha_limite;

    -- Si hubo retraso, generar la multa automaticamente
    IF v_dias_retraso > 0 THEN
        INSERT INTO multa (id_devolucion, dias_retraso, monto, estado, fecha_generacion)
        VALUES (NEW.id_devolucion,
                v_dias_retraso,
                fn_calcular_monto_multa(v_dias_retraso),
                'pendiente',
                NEW.fecha_devolucion);
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS tr_devolucion_genera_multa ON devolucion;

CREATE TRIGGER tr_devolucion_genera_multa
AFTER INSERT ON devolucion
FOR EACH ROW
EXECUTE FUNCTION trg_generar_multa();

-- ================================================================
-- PROCEDIMIENTO ALMACENADO
-- ================================================================

-- PROCEDIMIENTO: sp_procesar_prestamo
-- Procesa el prestamo de un ejemplar validando las tres reglas de
-- negocio: (1) el ejemplar debe estar disponible, (2) el socio no
-- debe tener multas pendientes y (3) no debe exceder 3 prestamos
-- activos. Si todo pasa, registra el prestamo y marca el ejemplar
-- como prestado. Si alguna regla falla, lanza un error
CREATE OR REPLACE PROCEDURE sp_procesar_prestamo(
    p_id_ejemplar INT,
    p_id_socio    INT,
    p_id_empleado INT
)
LANGUAGE plpgsql AS $$
DECLARE
    v_estado_ejemplar VARCHAR(15);
    v_multas_pend     INT;
    v_prestamos_act   INT;
BEGIN
    -- 1) Verificar que el ejemplar exista y este disponible
    SELECT estado INTO v_estado_ejemplar
    FROM ejemplar WHERE id_ejemplar = p_id_ejemplar;

    IF v_estado_ejemplar IS NULL THEN
        RAISE EXCEPTION 'El ejemplar % no existe.', p_id_ejemplar;
    END IF;
    IF v_estado_ejemplar <> 'disponible' THEN
        RAISE EXCEPTION 'El ejemplar % no esta disponible (estado actual: %).',
            p_id_ejemplar, v_estado_ejemplar;
    END IF;

    -- 2) Verificar que el socio no tenga multas pendientes
    SELECT COUNT(*) INTO v_multas_pend
    FROM multa m
    JOIN devolucion d ON d.id_devolucion = m.id_devolucion
    JOIN prestamo  p ON p.id_prestamo   = d.id_prestamo
    WHERE p.id_socio = p_id_socio AND m.estado = 'pendiente';

    IF v_multas_pend > 0 THEN
        RAISE EXCEPTION 'El socio % tiene % multa(s) pendiente(s); no puede solicitar prestamos.',
            p_id_socio, v_multas_pend;
    END IF;

    -- 3) Verificar que no exceda el limite de 3 prestamos activos
    v_prestamos_act := fn_socio_prestamos_activos(p_id_socio);
    IF v_prestamos_act >= 3 THEN
        RAISE EXCEPTION 'El socio % ya tiene 3 prestamos activos (limite alcanzado).',
            p_id_socio;
    END IF;

    -- 4) Registrar el prestamo (limite de 14 dias) y ocupar el ejemplar
    INSERT INTO prestamo (id_ejemplar, id_socio, id_empleado,
                        fecha_prestamo, fecha_limite, estado)
    VALUES (p_id_ejemplar, p_id_socio, p_id_empleado,
            CURRENT_DATE, CURRENT_DATE + 14, 'activo');

    UPDATE ejemplar SET estado = 'prestado' WHERE id_ejemplar = p_id_ejemplar;

    RAISE NOTICE 'Prestamo registrado: ejemplar % entregado al socio %.',
        p_id_ejemplar, p_id_socio;
END;
$$;

-- ================================================================
-- DEMOSTRACION
-- Recomendacion: ejecutar cada bloque por separado para ver bien
-- cada resultado y cada mensaje de error
-- ================================================================

-- ---- DEMO DEL TRIGGER --------------------------------------------
-- El prestamo #10 esta activo y ya vencio. Al registrar su
-- devolucion HOY, el trigger debe: marcarlo devuelto, liberar el
-- ejemplar y generar la multa automaticamente

-- (a) Estado ANTES de la devolucion
SELECT id_prestamo, estado, fecha_limite
FROM prestamo WHERE id_prestamo = 10;

-- (b) Registrar la devolucion (dispara el trigger)
INSERT INTO devolucion (id_prestamo, fecha_devolucion, id_empleado)
VALUES (10, CURRENT_DATE, 1);

-- (c) Estado DESPUES: el prestamo quedo 'devuelto'
SELECT id_prestamo, estado FROM prestamo WHERE id_prestamo = 10;

-- (d) Y la multa se genero sola
SELECT m.id_multa, m.dias_retraso, m.monto, m.estado
FROM multa m
JOIN devolucion d ON d.id_devolucion = m.id_devolucion
WHERE d.id_prestamo = 10;

-- ---- DEMO DEL PROCEDIMIENTO (CASO EXITOSO) -----------------------
-- El socio 100 no tiene multas ni prestamos activos. Presta el
-- ejemplar 205 (disponible). Debe registrarse sin problema
CALL sp_procesar_prestamo(205, 100, 1);

-- Verificacion: el ejemplar quedo 'prestado' y existe el prestamo
SELECT id_ejemplar, estado FROM ejemplar WHERE id_ejemplar = 205;
SELECT id_prestamo, id_socio, estado FROM prestamo WHERE id_ejemplar = 205;

-- ---- DEMO DEL PROCEDIMIENTO (CASOS QUE DEBEN FALLAR) -------------
-- Cada uno de estos CALL debe LANZAR UN ERROR. Eso prueba que las
-- validaciones funcionan. Ejecutalos uno por uno

-- (1) Ejemplar no disponible: el 205 ya esta prestado
CALL sp_procesar_prestamo(205, 101, 1);
-- ESPERADO: error "El ejemplar 205 no esta disponible..."

-- (2) Socio con multa pendiente: el socio 11 quedo con multa tras
-- la demo del trigger (prestamo #10)
CALL sp_procesar_prestamo(206, 11, 1);
-- ESPERADO: error "El socio 11 tiene 1 multa(s) pendiente(s)..."

-- (3) Limite de 3 prestamos: damos al socio 100 dos prestamos mas
-- (ya tiene 1) y al cuarto debe fallar
CALL sp_procesar_prestamo(207, 100, 1);
CALL sp_procesar_prestamo(208, 100, 1);
CALL sp_procesar_prestamo(209, 100, 1);
-- ESPERADO: error "El socio 100 ya tiene 3 prestamos activos..."
