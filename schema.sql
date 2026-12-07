-- Modificación de estructura, reglas y vistas para 2 membresías con descuento y días establecidos
SET search_path TO datashelf;

ALTER TABLE datashelf.tipo_membresia
    ADD COLUMN IF NOT EXISTS descuento numeric(5,2) DEFAULT 0.00 NOT NULL;

ALTER TABLE datashelf.tipo_membresia
    DROP CONSTRAINT IF EXISTS tipo_membresia_descuento_check,
    DROP CONSTRAINT IF EXISTS tipo_membresia_dias_prestamo_check,
    DROP CONSTRAINT IF EXISTS tipo_membresia_limite_prestamos_check,
    DROP CONSTRAINT IF EXISTS tipo_membresia_multa_dia_check;

ALTER TABLE datashelf.tipo_membresia
    ADD CONSTRAINT tipo_membresia_descuento_check CHECK (((descuento >= (0)::numeric) AND (descuento <= (100)::numeric))),
    ADD CONSTRAINT tipo_membresia_dias_prestamo_check CHECK ((dias_prestamo > 0)),
    ADD CONSTRAINT tipo_membresia_limite_prestamos_check CHECK ((limite_prestamos > 0)),
    ADD CONSTRAINT tipo_membresia_multa_dia_check CHECK ((multa_dia >= (0)::numeric));

CREATE OR REPLACE FUNCTION datashelf.fn_registrar_devolucion() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_fecha_limite DATE;
    v_id_cliente INT;
    v_multa_dia NUMERIC(10, 2);
    v_descuento NUMERIC(5, 2);
    v_dias_retraso INT;
    v_monto_total NUMERIC(10, 2);
    v_pendientes INT;
BEGIN
    IF OLD.fecha_devolucion IS NULL AND NEW.fecha_devolucion IS NOT NULL THEN

        UPDATE datashelf.libro
        SET numero_ejemplares = numero_ejemplares + 1
        WHERE id_libro = NEW.id_libro;

        SELECT p.fecha_limite, p.id_cliente, tm.multa_dia, tm.descuento
        INTO v_fecha_limite, v_id_cliente, v_multa_dia, v_descuento
        FROM datashelf.prestamo p
        JOIN datashelf.cliente c ON p.id_cliente = c.id_cliente
        JOIN datashelf.tipo_membresia tm ON c.id_tipo = tm.id_tipo
        WHERE p.id_prestamo = NEW.id_prestamo;

        v_dias_retraso := NEW.fecha_devolucion - v_fecha_limite;

        IF v_dias_retraso > 0 THEN
            v_monto_total := ROUND((v_dias_retraso * v_multa_dia) * (1 - (v_descuento / 100.0)), 2);

            INSERT INTO datashelf.multa (id_detalle, monto, motivo, fecha_generacion, estado_pago)
            VALUES (
                NEW.id_detalle,
                v_monto_total,
                'Retraso de ' || v_dias_retraso || ' día(s) en la devolución',
                NEW.fecha_devolucion,
                'Pendiente'
            );

            UPDATE datashelf.cliente
            SET estado = 'Suspendido'
            WHERE id_cliente = v_id_cliente;
        END IF;

        SELECT COUNT(*) INTO v_pendientes
        FROM datashelf.detalle_prestamo
        WHERE id_prestamo = NEW.id_prestamo
          AND fecha_devolucion IS NULL;

        IF v_pendientes = 0 THEN
            UPDATE datashelf.prestamo
            SET estado = 'Devuelto'
            WHERE id_prestamo = NEW.id_prestamo;
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE VIEW datashelf.vw_prestamos_vencidos AS
 SELECT p.id_prestamo,
    c.id_cliente,
    (((c.nombre_cliente)::text || ' '::text) || (c.apellido_cliente)::text) AS cliente,
    l.titulo_libro,
    p.fecha_prestamo,
    p.fecha_limite,
    (CURRENT_DATE - p.fecha_limite) AS dias_atraso,
    (((CURRENT_DATE - p.fecha_limite))::numeric * tm.multa_dia) AS multa_estimada,
    tm.descuento AS descuento_membresia,
    round(((((CURRENT_DATE - p.fecha_limite))::numeric * tm.multa_dia) * ((1)::numeric - (tm.descuento / (100)::numeric))), 2) AS multa_estimada_con_descuento
   FROM ((((datashelf.prestamo p
     JOIN datashelf.cliente c ON ((p.id_cliente = c.id_cliente)))
     JOIN datashelf.tipo_membresia tm ON ((c.id_tipo = tm.id_tipo)))
     JOIN datashelf.detalle_prestamo dp ON ((p.id_prestamo = dp.id_prestamo)))
     JOIN datashelf.libro l ON ((dp.id_libro = l.id_libro)))
  WHERE ((dp.fecha_devolucion IS NULL) AND (p.fecha_limite < CURRENT_DATE));


-- ============================================================================
-- COMPLEMENTO PARA RÚBRICA: TALLER DE BASE DE DATOS (ESQUEMA datashelf)
-- Cubre: RBAC (roles, REVOKE PUBLIC, GRANT, ALTER DEFAULT PRIVILEGES),
--        Operadores SET (UNION/UNION ALL, INTERSECT, EXCEPT),
--        Funciones PL/pgSQL, Procedimientos Almacenados y Auditoría.
-- ============================================================================

SET search_path TO datashelf, public;

-- ----------------------------------------------------------------------------
-- 1. SEGURIDAD Y ROLES (RBAC)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_admin') THEN
        CREATE ROLE rol_admin NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_app') THEN
        CREATE ROLE rol_app LOGIN PASSWORD 'CambiarClaveApp_2026!';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'rol_auditor') THEN
        CREATE ROLE rol_auditor LOGIN PASSWORD 'CambiarClaveAuditor_2026!';
    END IF;
END
$$;

-- Revocar permisos por defecto a PUBLIC
REVOKE ALL ON SCHEMA datashelf FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA datashelf FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA datashelf FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA datashelf FROM PUBLIC;

-- Permisos para rol_admin
GRANT USAGE, CREATE ON SCHEMA datashelf TO rol_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA datashelf TO rol_admin;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA datashelf TO rol_admin;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA datashelf TO rol_admin;

-- Permisos de mínimo privilegio para rol_app (uso de aplicación)
GRANT USAGE ON SCHEMA datashelf TO rol_app;
GRANT SELECT, INSERT, UPDATE ON
    datashelf.cliente,
    datashelf.prestamo,
    datashelf.detalle_prestamo,
    datashelf.reserva,
    datashelf.multa
TO rol_app;
GRANT SELECT ON
    datashelf.tipo_membresia,
    datashelf.libro,
    datashelf.libro_autor,
    datashelf.autor,
    datashelf.editorial,
    datashelf.catalogo,
    datashelf.sucursal,
    datashelf.empleado,
    datashelf.vw_libros_disponibles,
    datashelf.vw_libros_mas_prestados,
    datashelf.vw_multas_pendientes,
    datashelf.vw_prestamos_activos,
    datashelf.vw_prestamos_vencidos
TO rol_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA datashelf TO rol_app;

-- Permisos de consulta/auditoría para rol_auditor (solo lectura)
GRANT USAGE ON SCHEMA datashelf TO rol_auditor;
GRANT SELECT ON ALL TABLES IN SCHEMA datashelf TO rol_auditor;

-- Privilegios por defecto para objetos futuros en datashelf
ALTER DEFAULT PRIVILEGES IN SCHEMA datashelf
    GRANT SELECT, INSERT, UPDATE ON TABLES TO rol_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA datashelf
    GRANT SELECT ON TABLES TO rol_auditor;
ALTER DEFAULT PRIVILEGES IN SCHEMA datashelf
    GRANT USAGE, SELECT ON SEQUENCES TO rol_app;

-- ----------------------------------------------------------------------------
-- 2. OPERADORES DE CONJUNTOS (SET): UNION / UNION ALL, INTERSECT, EXCEPT
-- ----------------------------------------------------------------------------

-- 2.1 UNION ALL: Historial combinado de préstamos y reservas de clientes
CREATE OR REPLACE VIEW datashelf.vw_set_actividad_clientes AS
SELECT
    p.id_cliente,
    'PRESTAMO' AS tipo_movimiento,
    p.fecha_prestamo AS fecha_movimiento,
    p.estado
FROM datashelf.prestamo p
UNION ALL
SELECT
    r.id_cliente,
    'RESERVA' AS tipo_movimiento,
    r.fecha_reserva AS fecha_movimiento,
    r.estado
FROM datashelf.reserva r;

-- 2.2 INTERSECT: Clientes que tienen tanto préstamos registrados como reservas registradas
CREATE OR REPLACE VIEW datashelf.vw_set_clientes_prestamo_y_reserva AS
SELECT id_cliente
FROM datashelf.prestamo
INTERSECT
SELECT id_cliente
FROM datashelf.reserva;

-- 2.3 EXCEPT: Libros que existen en el catálogo/inventario pero nunca han sido prestados
CREATE OR REPLACE VIEW datashelf.vw_set_libros_sin_prestamos AS
SELECT id_libro
FROM datashelf.libro
EXCEPT
SELECT DISTINCT id_libro
FROM datashelf.detalle_prestamo;

GRANT SELECT ON
    datashelf.vw_set_actividad_clientes,
    datashelf.vw_set_clientes_prestamo_y_reserva,
    datashelf.vw_set_libros_sin_prestamos
TO rol_app, rol_auditor;

-- ----------------------------------------------------------------------------
-- 3. FUNCIONES PL/pgSQL (5.1 y 5.2)
-- ----------------------------------------------------------------------------

-- 3.1 Función 1: Calcula multa con descuento de membresía dados días de retraso y cliente
CREATE OR REPLACE FUNCTION datashelf.fn_calcular_multa_cliente(
    p_id_cliente INT,
    p_dias_retraso INT
) RETURNS NUMERIC(10, 2)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_multa_dia NUMERIC(10, 2);
    v_descuento NUMERIC(5, 2);
    v_total NUMERIC(10, 2);
BEGIN
    IF p_dias_retraso <= 0 THEN
        RETURN 0.00;
    END IF;

    SELECT COALESCE(tm.multa_dia, 0), COALESCE(tm.descuento, 0)
    INTO v_multa_dia, v_descuento
    FROM datashelf.cliente c
    JOIN datashelf.tipo_membresia tm ON tm.id_tipo = c.id_tipo
    WHERE c.id_cliente = p_id_cliente;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Cliente con ID % no encontrado.', p_id_cliente;
    END IF;

    v_total := ROUND((p_dias_retraso * v_multa_dia) * (1 - (v_descuento / 100.0)), 2);
    RETURN GREATEST(v_total, 0.00);
END;
$$;

-- 3.2 Función 2: Retorna conjunto/tabla de préstamos de un cliente específico
CREATE OR REPLACE FUNCTION datashelf.fn_prestamos_por_cliente(
    p_id_cliente INT
) RETURNS TABLE (
    id_prestamo INT,
    fecha_prestamo DATE,
    fecha_limite DATE,
    estado VARCHAR(30),
    total_libros BIGINT
)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        p.id_prestamo,
        p.fecha_prestamo,
        p.fecha_limite,
        p.estado,
        COUNT(dp.id_detalle) AS total_libros
    FROM datashelf.prestamo p
    LEFT JOIN datashelf.detalle_prestamo dp ON dp.id_prestamo = p.id_prestamo
    WHERE p.id_cliente = p_id_cliente
    GROUP BY p.id_prestamo, p.fecha_prestamo, p.fecha_limite, p.estado
    ORDER BY p.fecha_prestamo DESC, p.id_prestamo DESC;
END;
$$;

GRANT EXECUTE ON FUNCTION
    datashelf.fn_calcular_multa_cliente(INT, INT),
    datashelf.fn_prestamos_por_cliente(INT)
TO rol_app, rol_auditor;

-- ----------------------------------------------------------------------------
-- 4. PROCEDIMIENTOS ALMACENADOS (5.3 y 5.4)
-- ----------------------------------------------------------------------------

-- 4.1 Procedimiento 1: Crea un préstamo calculando fecha_limite según membresía y registra 1 libro
CREATE OR REPLACE PROCEDURE datashelf.sp_crear_prestamo_libro(
    IN p_id_cliente INT,
    IN p_id_empleado INT,
    IN p_id_libro INT,
    OUT p_id_prestamo INT
)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_dias INT;
    v_limite INT;
    v_activos INT;
    v_fecha_inicio DATE := CURRENT_DATE;
    v_fecha_limite DATE;
BEGIN
    SELECT tm.dias_prestamo, tm.limite_prestamos
    INTO v_dias, v_limite
    FROM datashelf.cliente c
    JOIN datashelf.tipo_membresia tm ON tm.id_tipo = c.id_tipo
    WHERE c.id_cliente = p_id_cliente;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No existe el cliente con ID %.', p_id_cliente;
    END IF;

    SELECT COUNT(*)
    INTO v_activos
    FROM datashelf.prestamo p
    JOIN datashelf.detalle_prestamo dp ON dp.id_prestamo = p.id_prestamo
    WHERE p.id_cliente = p_id_cliente
      AND dp.fecha_devolucion IS NULL;

    IF v_activos >= v_limite THEN
        RAISE EXCEPTION 'El cliente % alcanzó su límite de % préstamo(s) activo(s).', p_id_cliente, v_limite;
    END IF;

    v_fecha_limite := v_fecha_inicio + v_dias;

    INSERT INTO datashelf.prestamo (fecha_prestamo, fecha_limite, estado, id_cliente, id_empleado)
    VALUES (v_fecha_inicio, v_fecha_limite, 'Activo', p_id_cliente, p_id_empleado)
    RETURNING id_prestamo INTO p_id_prestamo;

    INSERT INTO datashelf.detalle_prestamo (id_prestamo, id_libro, fecha_detalle, fecha_devolucion)
    VALUES (p_id_prestamo, p_id_libro, v_fecha_inicio, NULL);
END;
$$;

-- 4.2 Procedimiento 2: Paga una multa validando estado y capturando excepciones
CREATE OR REPLACE PROCEDURE datashelf.sp_pagar_multa_seguro(
    IN p_id_multa INT
)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_estado VARCHAR(20);
BEGIN
    IF p_id_multa IS NULL OR p_id_multa <= 0 THEN
        RAISE EXCEPTION 'ID de multa inválido: %.', p_id_multa;
    END IF;

    SELECT estado_pago INTO v_estado
    FROM datashelf.multa
    WHERE id_multa = p_id_multa
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'La multa con ID % no existe.', p_id_multa;
    END IF;

    IF v_estado <> 'Pendiente' THEN
        RAISE EXCEPTION 'La multa % ya se encuentra en estado "%".', p_id_multa, v_estado;
    END IF;

    UPDATE datashelf.multa
    SET estado_pago = 'Pagada'
    WHERE id_multa = p_id_multa;
EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION 'Error en sp_pagar_multa_seguro: %', SQLERRM;
END;
$$;

GRANT EXECUTE ON PROCEDURE
    datashelf.sp_crear_prestamo_libro(INT, INT, INT, OUT INT),
    datashelf.sp_pagar_multa_seguro(INT)
TO rol_app;

-- ----------------------------------------------------------------------------
-- 5. AUDITORÍA (TABLA BITÁCORA + TRIGGER AFTER UPDATE/DELETE) (6.2)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS datashelf.auditoria_log (
    id_auditoria SERIAL PRIMARY KEY,
    tabla_afectada VARCHAR(60) NOT NULL,
    operacion VARCHAR(10) NOT NULL CHECK (operacion IN ('INSERT', 'UPDATE', 'DELETE')),
    usuario_bd VARCHAR(100) NOT NULL DEFAULT current_user,
    fecha_evento TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    datos_anteriores JSONB,
    datos_nuevos JSONB
);

CREATE OR REPLACE FUNCTION datashelf.fn_auditar_cambios() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        INSERT INTO datashelf.auditoria_log (
            tabla_afectada, operacion, usuario_bd, fecha_evento, datos_anteriores, datos_nuevos
        ) VALUES (
            TG_TABLE_NAME, TG_OP, current_user, CURRENT_TIMESTAMP, to_jsonb(OLD), NULL
        );
        RETURN OLD;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO datashelf.auditoria_log (
            tabla_afectada, operacion, usuario_bd, fecha_evento, datos_anteriores, datos_nuevos
        ) VALUES (
            TG_TABLE_NAME, TG_OP, current_user, CURRENT_TIMESTAMP, to_jsonb(OLD), to_jsonb(NEW)
        );
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_auditoria_prestamo ON datashelf.prestamo;
CREATE TRIGGER trg_auditoria_prestamo
    AFTER UPDATE OR DELETE ON datashelf.prestamo
    FOR EACH ROW EXECUTE FUNCTION datashelf.fn_auditar_cambios();

DROP TRIGGER IF EXISTS trg_auditoria_cliente ON datashelf.cliente;
CREATE TRIGGER trg_auditoria_cliente
    AFTER UPDATE OR DELETE ON datashelf.cliente
    FOR EACH ROW EXECUTE FUNCTION datashelf.fn_auditar_cambios();

GRANT INSERT ON datashelf.auditoria_log TO rol_app;
GRANT SELECT ON datashelf.auditoria_log TO rol_auditor, rol_app;
GRANT USAGE, SELECT ON SEQUENCE datashelf.auditoria_log_id_auditoria_seq TO rol_app;
GRANT EXECUTE ON FUNCTION datashelf.fn_auditar_cambios() TO rol_app;