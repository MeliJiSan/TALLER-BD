-- ============================================================================
-- DATOS MASIVOS: agrega 500 filas nuevas a CADA tabla del esquema datashelf
-- Ejecutar UNA sola vez (los nombres únicos chocarían si se repite).
-- Todo corre en una sola transacción: si algo falla, no se guarda nada.
-- ============================================================================
SET client_encoding TO 'UTF8';
SET search_path TO datashelf;
SELECT setseed(0.42);   -- datos reproducibles

-- Ayudante: devuelve un número aleatorio entre 1 y k
CREATE OR REPLACE FUNCTION pg_temp.rnd(k int) RETURNS int AS
$$ SELECT 1 + floor(random() * k)::int $$ LANGUAGE sql;

DO $do$
DECLARE
    n CONSTANT int := 500;

    nombres   text[] := ARRAY['María','José','Ana','Luis','Carmen','Jorge','Elena','Fernando','Laura','Roberto',
        'Sofía','Diego','Patricia','Miguel','Daniela','Carlos','Valeria','Andrés','Paola','Ricardo',
        'Gabriela','Alejandro','Fernanda','Héctor','Mariana','Iván','Lucía','Raúl','Camila','Óscar',
        'Julia','Pablo','Natalia','Sergio','Adriana','Emilio','Rosa','Tomás','Verónica','Hugo'];
    apellidos text[] := ARRAY['González','Martínez','Sánchez','Torres','Flores','Vargas','Castro','Ruiz','Mendoza','Gómez',
        'Ramírez','Hernández','López','Pérez','Cruz','Reyes','Morales','Ortiz','Jiménez','Rojas',
        'Díaz','Gutiérrez','Silva','Aguilar','Ríos','Medina','Herrera','Salazar','Navarro','Ramos',
        'Cortés','Ibarra','Guzmán','Luna','Mora','Soto','Vega','Campos','Domínguez','Fuentes'];
    nacion    text[] := ARRAY['Mexicana','Colombiana','Chilena','Argentina','Española','Peruana','Uruguaya',
        'Estadounidense','Francesa','Británica','Alemana','Italiana','Brasileña','Cubana','Venezolana'];
    colonias  text[] := ARRAY['Centro','Reforma','Candiani','Xoxocotlán','Jalatlaco','Volcanes','Estrella','Montoya',
        'Santa Rosa','San Felipe','Palomares','Pueblo Nuevo','Cinco Señores','Del Maestro','Azucenas'];
    calles    text[] := ARRAY['Av. Independencia','Calz. Porfirio Díaz','Av. Universidad','Calle Morelos','Av. Juárez',
        'Calle Hidalgo','Av. Símbolos Patrios','Calle Macedonio Alcalá','Av. Ferrocarril','Calle Allende'];
    cargos    text[] := ARRAY['Bibliotecario','Auxiliar de Préstamos','Encargado de Sucursal','Catalogador',
        'Auxiliar de Sala','Coordinador de Acervo','Recepcionista','Archivista'];
    planes    text[] := ARRAY['Oro','Plata','Bronce','Familiar','Senior','Juvenil','Infantil','Corporativo'];
    temas_cat text[] := ARRAY['Literatura','Ciencia Ficción','Historia','Política','Computación','Psicología',
        'Divulgación Científica','Matemáticas','Física','Química','Biología','Filosofía','Economía','Derecho',
        'Arte','Música','Cocina','Viajes','Poesía','Teatro','Medicina','Ingeniería','Educación','Novela Policiaca','Cuento'];
    palabras  text[] := ARRAY['Horizonte','Aurora','Meridiano','Cumbre','Albatros','Faro','Mixteca','Zapoteca','Monte Albán','Jacaranda',
        'Tehuana','Cantera','Guelaguetza','Papalote','Colibrí','Quetzal','Ocelote','Nopal','Maguey','Agave',
        'Tlayuda','Rebozo','Alebrije','Barro','Cobalto','Esmeralda','Ámbar','Turquesa','Granate','Marfil',
        'Caoba','Cedro','Ceiba','Encino','Fresno','Olmo','Roble','Sauce','Pino','Laurel',
        'Estrella','Luna','Sol','Nube','Río','Valle','Sierra','Costa','Isla','Desierto'];
    tipos_lib text[] := ARRAY['Introducción a','Historia de','Manual de','Fundamentos de','Los secretos de',
        'Crónicas de','Guía práctica de','Principios de','Ensayos sobre','Atlas de'];
    temas_lib text[] := ARRAY['la Astronomía','el Álgebra','la Geometría','la Química Orgánica','la Genética',
        'la Ecología','la Psicología Social','la Filosofía Antigua','la Economía Moderna','el Derecho Civil',
        'la Pintura','la Música Barroca','la Cocina Oaxaqueña','los Viajes en Tren','la Poesía Mexicana',
        'el Teatro Clásico','la Medicina Preventiva','la Ingeniería Civil','la Pedagogía','el Cuento Latinoamericano',
        'la Programación','las Bases de Datos','las Redes de Computadoras','la Inteligencia Artificial','la Ciberseguridad',
        'la Revolución Mexicana','el Imperio Romano','la Edad Media','la Segunda Guerra Mundial','las Civilizaciones Antiguas',
        'la Física Cuántica','la Termodinámica','la Oceanografía','la Geología','la Meteorología',
        'la Arquitectura','la Fotografía','el Cine','la Danza','la Escultura',
        'la Mitología','la Lingüística','la Sociología','la Antropología','la Arqueología',
        'la Nutrición','el Deporte','la Botánica','la Zoología','las Matemáticas Discretas'];

    a_suc int[]; a_cat int[]; a_edi int[]; a_aut int[]; a_tipo int[]; a_emp int[];
    a_cli_new int[]; a_lib_new int[]; a_lib_all int[];
    o_cli int; o_lib int; o_det int;

    i int; v_cli int; v_dias int; v_multa numeric; v_fp date; v_fl date; v_pend boolean;
    v_pre int; v_lib_a int; v_lib_b int; v_ret int; v_det int; v_r numeric;
BEGIN
    -- Sin esto el trigger de préstamo exigiría cliente 'Activo' y descontaría stock
    -- sobre datos históricos que aquí ya insertamos consistentes.
    ALTER TABLE datashelf.detalle_prestamo DISABLE TRIGGER trg_al_prestar_libro;

    -- 1. SUCURSAL ------------------------------------------------------------
    INSERT INTO datashelf.sucursal (nombre, direccion, telefono)
    SELECT 'Sucursal ' || colonias[1 + (g-1) % array_length(colonias,1)] || ' ' || g,
           calles[pg_temp.rnd(array_length(calles,1))] || ' ' || (100 + pg_temp.rnd(900)) ||
               ', Col. ' || colonias[pg_temp.rnd(array_length(colonias,1))],
           '951' || lpad(floor(random()*10000000)::int::text, 7, '0')
    FROM generate_series(1, n) g;
    SELECT array_agg(id_sucursal) INTO a_suc FROM datashelf.sucursal;

    -- 2. CATALOGO (nombre único) ---------------------------------------------
    INSERT INTO datashelf.catalogo (nombre)
    SELECT temas_cat[1 + (g-1) % array_length(temas_cat,1)] || ' - Sección ' || ((g-1) / array_length(temas_cat,1) + 1)
    FROM generate_series(1, n) g;
    SELECT array_agg(id_catalogo) INTO a_cat FROM datashelf.catalogo;

    -- 3. EDITORIAL (nombre único: 5 prefijos x 50 palabras x 2 sufijos) -------
    INSERT INTO datashelf.editorial (nombre_editorial)
    SELECT (ARRAY['Ediciones','Editorial','Grupo Editorial','Casa Editora','Publicaciones'])[1 + (g-1) % 5]
           || ' ' || palabras[1 + ((g-1) / 5) % 50]
           || CASE WHEN (g-1) / 250 = 1 THEN ' del Sur' ELSE '' END
    FROM generate_series(1, n) g;
    SELECT array_agg(id_editorial) INTO a_edi FROM datashelf.editorial;

    -- 4. AUTOR -----------------------------------------------------------------
    INSERT INTO datashelf.autor (nombre_autor, apellido_autor, nacionalidad)
    SELECT nombres[pg_temp.rnd(array_length(nombres,1))],
           apellidos[pg_temp.rnd(array_length(apellidos,1))] || ' ' || apellidos[pg_temp.rnd(array_length(apellidos,1))],
           nacion[pg_temp.rnd(array_length(nacion,1))]
    FROM generate_series(1, n) g;
    SELECT array_agg(id_autor) INTO a_aut FROM datashelf.autor;

    -- 5. TIPO_MEMBRESIA (nombre único) ------------------------------------------
    INSERT INTO datashelf.tipo_membresia (nombre, limite_prestamos, dias_prestamo, multa_dia)
    SELECT 'Plan ' || planes[1 + (g-1) % array_length(planes,1)] || ' ' || g,
           2 + floor(random()*9)::int,          -- 2 a 10 préstamos
           7 + floor(random()*24)::int,         -- 7 a 30 días
           round((5 + random()*25)::numeric, 2) -- multa 5 a 30 por día
    FROM generate_series(1, n) g;
    SELECT array_agg(id_tipo) INTO a_tipo FROM datashelf.tipo_membresia;

    -- 6. EMPLEADO ----------------------------------------------------------------
    INSERT INTO datashelf.empleado (nombre_empleado, primer_apellido, cargo, id_sucursal)
    SELECT nombres[pg_temp.rnd(array_length(nombres,1))],
           apellidos[pg_temp.rnd(array_length(apellidos,1))],
           cargos[pg_temp.rnd(array_length(cargos,1))],
           a_suc[pg_temp.rnd(array_length(a_suc,1))]
    FROM generate_series(1, n) g;
    SELECT array_agg(id_empleado) INTO a_emp FROM datashelf.empleado;

    -- 7. CLIENTE (registrados hace 400 a 1000 días, antes de sus préstamos) ------
    SELECT COALESCE(MAX(id_cliente), 0) INTO o_cli FROM datashelf.cliente;
    INSERT INTO datashelf.cliente (nombre_cliente, apellido_cliente, estado, fecha_registro, id_tipo)
    SELECT nombres[pg_temp.rnd(array_length(nombres,1))],
           apellidos[pg_temp.rnd(array_length(apellidos,1))],
           'Activo',
           CURRENT_DATE - (400 + floor(random()*600)::int),
           a_tipo[pg_temp.rnd(array_length(a_tipo,1))]
    FROM generate_series(1, n) g;
    SELECT array_agg(id_cliente) INTO a_cli_new FROM datashelf.cliente WHERE id_cliente > o_cli;

    -- 8. LIBRO (títulos únicos: 10 tipos x 50 temas) ---------------------------------
    SELECT COALESCE(MAX(id_libro), 0) INTO o_lib FROM datashelf.libro;
    INSERT INTO datashelf.libro (titulo_libro, anio_publicacion, isbn, numero_ejemplares, id_editorial, id_catalogo, id_sucursal)
    SELECT tipos_lib[1 + (g-1) % 10] || ' ' || temas_lib[1 + ((g-1) / 10) % 50],
           1900 + floor(random()*126)::int,
           '978-' || lpad((5000000000 + g * 7919)::text, 10, '0'),
           5 + floor(random()*8)::int,          -- stock inicial 5 a 12
           a_edi[pg_temp.rnd(array_length(a_edi,1))],
           a_cat[pg_temp.rnd(array_length(a_cat,1))],
           a_suc[pg_temp.rnd(array_length(a_suc,1))]
    FROM generate_series(1, n) g;
    SELECT array_agg(id_libro) INTO a_lib_new FROM datashelf.libro WHERE id_libro > o_lib;
    SELECT array_agg(id_libro) INTO a_lib_all FROM datashelf.libro;

    -- 9. LIBRO_AUTOR: 1 autor por libro nuevo + un 2.º autor en la mitad -----------
    INSERT INTO datashelf.libro_autor (id_libro, id_autor)
    SELECT l, a_aut[pg_temp.rnd(array_length(a_aut,1))] FROM unnest(a_lib_new) l
    ON CONFLICT DO NOTHING;
    INSERT INTO datashelf.libro_autor (id_libro, id_autor)
    SELECT l, a_aut[pg_temp.rnd(array_length(a_aut,1))] FROM unnest(a_lib_new) WITH ORDINALITY AS t(l, ord)
    WHERE ord % 2 = 0
    ON CONFLICT DO NOTHING;

    -- 10-12. PRESTAMO + DETALLE_PRESTAMO + MULTA ------------------------------------
    -- Cada préstamo tiene 2 libros:
    --   libro A: devuelto con retraso  -> genera 1 multa (500 multas en total)
    --   libro B: devuelto a tiempo (60%) o aún sin devolver (40%)
    SELECT COALESCE(MAX(id_detalle), 0) INTO o_det FROM datashelf.detalle_prestamo;

    FOR i IN 1..n LOOP
        v_cli := a_cli_new[pg_temp.rnd(array_length(a_cli_new,1))];
        SELECT tm.dias_prestamo, tm.multa_dia INTO v_dias, v_multa
        FROM datashelf.cliente c JOIN datashelf.tipo_membresia tm ON tm.id_tipo = c.id_tipo
        WHERE c.id_cliente = v_cli;

        v_fp   := CURRENT_DATE - (60 + floor(random()*300)::int);
        v_fl   := v_fp + v_dias;
        v_pend := (i % 5) IN (0, 1);   -- 40% con un libro pendiente de devolver

        INSERT INTO datashelf.prestamo (fecha_prestamo, fecha_limite, estado, id_cliente, id_empleado)
        VALUES (v_fp, v_fl, CASE WHEN v_pend THEN 'Activo' ELSE 'Devuelto' END,
                v_cli, a_emp[pg_temp.rnd(array_length(a_emp,1))])
        RETURNING id_prestamo INTO v_pre;

        v_lib_a := a_lib_new[pg_temp.rnd(array_length(a_lib_new,1))];
        LOOP
            v_lib_b := a_lib_new[pg_temp.rnd(array_length(a_lib_new,1))];
            EXIT WHEN v_lib_b <> v_lib_a;
        END LOOP;

        -- Libro A: devuelto con 1 a 20 días de retraso + su multa
        v_ret := pg_temp.rnd(20);
        INSERT INTO datashelf.detalle_prestamo (id_prestamo, id_libro, fecha_detalle, fecha_devolucion)
        VALUES (v_pre, v_lib_a, v_fp, v_fl + v_ret)
        RETURNING id_detalle INTO v_det;

        v_r := random();
        INSERT INTO datashelf.multa (id_detalle, monto, motivo, fecha_generacion, estado_pago)
        VALUES (v_det, v_ret * v_multa,
                'Retraso de ' || v_ret || ' día(s) en la devolución',
                v_fl + v_ret,
                CASE WHEN v_r < 0.65 THEN 'Pagada' WHEN v_r < 0.80 THEN 'Condonada' ELSE 'Pendiente' END);

        -- Libro B: a tiempo o sin devolver
        INSERT INTO datashelf.detalle_prestamo (id_prestamo, id_libro, fecha_detalle, fecha_devolucion)
        VALUES (v_pre, v_lib_b, v_fp,
                CASE WHEN v_pend THEN NULL ELSE v_fp + 1 + floor(random()*v_dias)::int END);
    END LOOP;

    -- Stock: descontar los ejemplares que siguen prestados
    UPDATE datashelf.libro l
    SET numero_ejemplares = GREATEST(l.numero_ejemplares - x.c, 0)
    FROM (SELECT id_libro, COUNT(*) AS c
          FROM datashelf.detalle_prestamo
          WHERE id_detalle > o_det AND fecha_devolucion IS NULL
          GROUP BY id_libro) x
    WHERE l.id_libro = x.id_libro;

    -- Clientes con multa pendiente quedan Suspendidos (misma regla de tus triggers)
    UPDATE datashelf.cliente
    SET estado = 'Suspendido'
    WHERE id_cliente IN (
        SELECT p.id_cliente
        FROM datashelf.multa m
        JOIN datashelf.detalle_prestamo dp ON dp.id_detalle = m.id_detalle
        JOIN datashelf.prestamo p ON p.id_prestamo = dp.id_prestamo
        WHERE m.id_detalle > o_det AND m.estado_pago = 'Pendiente');

    -- 13. RESERVA ------------------------------------------------------------------
    INSERT INTO datashelf.reserva (id_cliente, id_libro, fecha_reserva, estado)
    SELECT a_cli_new[pg_temp.rnd(array_length(a_cli_new,1))],
           a_lib_all[pg_temp.rnd(array_length(a_lib_all,1))],
           CURRENT_DATE - floor(random()*300)::int,
           (ARRAY['Pendiente','Completada','Cancelada'])[pg_temp.rnd(3)]
    FROM generate_series(1, n) g;

    ALTER TABLE datashelf.detalle_prestamo ENABLE TRIGGER trg_al_prestar_libro;
    RAISE NOTICE 'Listo: se agregaron % filas a cada tabla (detalle_prestamo: %).', n, 2*n;
END
$do$;

-- Verificación: filas por tabla
SELECT 'sucursal' AS tabla, count(*) FROM datashelf.sucursal
UNION ALL SELECT 'catalogo', count(*) FROM datashelf.catalogo
UNION ALL SELECT 'editorial', count(*) FROM datashelf.editorial
UNION ALL SELECT 'autor', count(*) FROM datashelf.autor
UNION ALL SELECT 'tipo_membresia', count(*) FROM datashelf.tipo_membresia
UNION ALL SELECT 'empleado', count(*) FROM datashelf.empleado
UNION ALL SELECT 'cliente', count(*) FROM datashelf.cliente
UNION ALL SELECT 'libro', count(*) FROM datashelf.libro
UNION ALL SELECT 'libro_autor', count(*) FROM datashelf.libro_autor
UNION ALL SELECT 'prestamo', count(*) FROM datashelf.prestamo
UNION ALL SELECT 'detalle_prestamo', count(*) FROM datashelf.detalle_prestamo
UNION ALL SELECT 'multa', count(*) FROM datashelf.multa
UNION ALL SELECT 'reserva', count(*) FROM datashelf.reserva;
