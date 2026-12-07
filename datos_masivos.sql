-- Reemplazo de la sección 5 y 7 para trabajar exclusivamente con 2 membresías preestablecidas:
-- Asegura que solo existan 2 membresías y obtiene sus IDs
INSERT INTO datashelf.tipo_membresia (nombre, limite_prestamos, dias_prestamo, multa_dia, descuento)
VALUES
    ('Básica', 3, 7, 15.00, 0.00),
    ('Premium', 6, 15, 10.00, 20.00)
ON CONFLICT (nombre) DO UPDATE
SET limite_prestamos = EXCLUDED.limite_prestamos,
    dias_prestamo = EXCLUDED.dias_prestamo,
    multa_dia = EXCLUDED.multa_dia,
    descuento = EXCLUDED.descuento;

UPDATE datashelf.cliente
SET id_tipo = CASE WHEN id_tipo % 2 = 0 THEN 2 ELSE 1 END
WHERE id_tipo NOT IN (
    SELECT id_tipo FROM datashelf.tipo_membresia WHERE nombre IN ('Básica', 'Premium')
);

DELETE FROM datashelf.tipo_membresia
WHERE nombre NOT IN ('Básica', 'Premium');

SELECT array_agg(id_tipo ORDER BY id_tipo) INTO a_tipo
FROM datashelf.tipo_membresia;