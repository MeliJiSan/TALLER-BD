-- Deja únicamente 2 membresías y reasigna los clientes existentes a id_tipo 1 o 2
BEGIN;

SET search_path TO datashelf;

-- Asegurar que exista la columna descuento
ALTER TABLE datashelf.tipo_membresia
    ADD COLUMN IF NOT EXISTS descuento numeric(5,2) DEFAULT 0.00 NOT NULL;

-- Insertar o actualizar las 2 membresías definitivas (id_tipo 1 y 2)
INSERT INTO datashelf.tipo_membresia (id_tipo, nombre, limite_prestamos, dias_prestamo, multa_dia, descuento)
VALUES
    (1, 'Básica', 3, 7, 15.00, 0.00),
    (2, 'Premium', 6, 15, 10.00, 20.00)
ON CONFLICT (id_tipo) DO UPDATE
SET nombre = EXCLUDED.nombre,
    limite_prestamos = EXCLUDED.limite_prestamos,
    dias_prestamo = EXCLUDED.dias_prestamo,
    multa_dia = EXCLUDED.multa_dia,
    descuento = EXCLUDED.descuento;

-- Reasignar cualquier cliente con id_tipo fuera de {1, 2} hacia 1 o 2
UPDATE datashelf.cliente
SET id_tipo = CASE WHEN id_tipo % 2 = 0 THEN 2 ELSE 1 END
WHERE id_tipo NOT IN (1, 2);

-- Eliminar cualquier otro tipo de membresía extra
DELETE FROM datashelf.tipo_membresia
WHERE id_tipo NOT IN (1, 2);

SELECT pg_catalog.setval('datashelf.tipo_membresia_id_tipo_seq', 2, true);

COMMIT;