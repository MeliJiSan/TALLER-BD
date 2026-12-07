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