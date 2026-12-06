--
-- PostgreSQL database dump
--

\restrict gq1LCYFL4ZcPvoCDokx9jVuZIyYB4XHZGswmqYAc7bkgpkBB3Xv9woEFn80BlLs

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: datashelf; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA datashelf;


ALTER SCHEMA datashelf OWNER TO postgres;

--
-- Name: fn_reactivar_cliente_multa(); Type: FUNCTION; Schema: datashelf; Owner: postgres
--

CREATE FUNCTION datashelf.fn_reactivar_cliente_multa() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_id_cliente INT;
    v_multas_pendientes INT;
BEGIN
    IF OLD.estado_pago = 'Pendiente' AND NEW.estado_pago IN ('Pagada', 'Condonada') THEN
        
        SELECT p.id_cliente INTO v_id_cliente
        FROM datashelf.detalle_prestamo dp
        JOIN datashelf.prestamo p ON dp.id_prestamo = p.id_prestamo
        WHERE dp.id_detalle = NEW.id_detalle;

        SELECT COUNT(*) INTO v_multas_pendientes
        FROM datashelf.multa m
        JOIN datashelf.detalle_prestamo dp ON m.id_detalle = dp.id_detalle
        JOIN datashelf.prestamo p ON dp.id_prestamo = p.id_prestamo
        WHERE p.id_cliente = v_id_cliente
          AND m.estado_pago = 'Pendiente';

        IF v_multas_pendientes = 0 THEN
            UPDATE datashelf.cliente
            SET estado = 'Activo'
            WHERE id_cliente = v_id_cliente;
        END IF;

    END IF;

    RETURN NEW;
END;
$$;


ALTER FUNCTION datashelf.fn_reactivar_cliente_multa() OWNER TO postgres;

--
-- Name: fn_registrar_devolucion(); Type: FUNCTION; Schema: datashelf; Owner: postgres
--

CREATE FUNCTION datashelf.fn_registrar_devolucion() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_fecha_limite DATE;
    v_id_cliente INT;
    v_multa_dia NUMERIC(10, 2);
    v_dias_retraso INT;
    v_monto_total NUMERIC(10, 2);
    v_pendientes INT;
BEGIN
    IF OLD.fecha_devolucion IS NULL AND NEW.fecha_devolucion IS NOT NULL THEN
        
        UPDATE datashelf.libro
        SET numero_ejemplares = numero_ejemplares + 1
        WHERE id_libro = NEW.id_libro;

        SELECT p.fecha_limite, p.id_cliente, tm.multa_dia
        INTO v_fecha_limite, v_id_cliente, v_multa_dia
        FROM datashelf.prestamo p
        JOIN datashelf.cliente c ON p.id_cliente = c.id_cliente
        JOIN datashelf.tipo_membresia tm ON c.id_tipo = tm.id_tipo
        WHERE p.id_prestamo = NEW.id_prestamo;

        v_dias_retraso := NEW.fecha_devolucion - v_fecha_limite;

        IF v_dias_retraso > 0 THEN
            v_monto_total := v_dias_retraso * v_multa_dia;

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


ALTER FUNCTION datashelf.fn_registrar_devolucion() OWNER TO postgres;

--
-- Name: fn_registrar_prestamo(); Type: FUNCTION; Schema: datashelf; Owner: postgres
--

CREATE FUNCTION datashelf.fn_registrar_prestamo() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_stock INT;
    v_estado_cliente VARCHAR(20);
BEGIN
    SELECT c.estado INTO v_estado_cliente
    FROM datashelf.prestamo p
    JOIN datashelf.cliente c ON p.id_cliente = c.id_cliente
    WHERE p.id_prestamo = NEW.id_prestamo;

    IF v_estado_cliente <> 'Activo' THEN
        RAISE EXCEPTION 'Operación rechazada: El cliente tiene estado "%" y no puede solicitar préstamos.', v_estado_cliente;
    END IF;

    SELECT numero_ejemplares INTO v_stock
    FROM datashelf.libro
    WHERE id_libro = NEW.id_libro
    FOR UPDATE;

    IF v_stock <= 0 THEN
        RAISE EXCEPTION 'Operación rechazada: No hay ejemplares disponibles para el libro con ID %.', NEW.id_libro;
    END IF;

    UPDATE datashelf.libro
    SET numero_ejemplares = numero_ejemplares - 1
    WHERE id_libro = NEW.id_libro;

    RETURN NEW;
END;
$$;


ALTER FUNCTION datashelf.fn_registrar_prestamo() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: autor; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.autor (
    id_autor integer NOT NULL,
    nombre_autor character varying(100) NOT NULL,
    apellido_autor character varying(100) NOT NULL,
    nacionalidad character varying(80)
);


ALTER TABLE datashelf.autor OWNER TO postgres;

--
-- Name: autor_id_autor_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.autor_id_autor_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.autor_id_autor_seq OWNER TO postgres;

--
-- Name: autor_id_autor_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.autor_id_autor_seq OWNED BY datashelf.autor.id_autor;


--
-- Name: catalogo; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.catalogo (
    id_catalogo integer NOT NULL,
    nombre character varying(100) NOT NULL
);


ALTER TABLE datashelf.catalogo OWNER TO postgres;

--
-- Name: catalogo_id_catalogo_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.catalogo_id_catalogo_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.catalogo_id_catalogo_seq OWNER TO postgres;

--
-- Name: catalogo_id_catalogo_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.catalogo_id_catalogo_seq OWNED BY datashelf.catalogo.id_catalogo;


--
-- Name: cliente; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.cliente (
    id_cliente integer NOT NULL,
    nombre_cliente character varying(100) NOT NULL,
    apellido_cliente character varying(100) NOT NULL,
    estado character varying(20) DEFAULT 'Activo'::character varying NOT NULL,
    fecha_registro date DEFAULT CURRENT_DATE NOT NULL,
    id_tipo integer NOT NULL
);


ALTER TABLE datashelf.cliente OWNER TO postgres;

--
-- Name: cliente_id_cliente_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.cliente_id_cliente_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.cliente_id_cliente_seq OWNER TO postgres;

--
-- Name: cliente_id_cliente_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.cliente_id_cliente_seq OWNED BY datashelf.cliente.id_cliente;


--
-- Name: detalle_prestamo; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.detalle_prestamo (
    id_detalle integer NOT NULL,
    id_prestamo integer NOT NULL,
    id_libro integer NOT NULL,
    fecha_detalle date DEFAULT CURRENT_DATE NOT NULL,
    fecha_devolucion date
);


ALTER TABLE datashelf.detalle_prestamo OWNER TO postgres;

--
-- Name: detalle_prestamo_id_detalle_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.detalle_prestamo_id_detalle_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.detalle_prestamo_id_detalle_seq OWNER TO postgres;

--
-- Name: detalle_prestamo_id_detalle_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.detalle_prestamo_id_detalle_seq OWNED BY datashelf.detalle_prestamo.id_detalle;


--
-- Name: editorial; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.editorial (
    id_editorial integer NOT NULL,
    nombre_editorial character varying(100) NOT NULL
);


ALTER TABLE datashelf.editorial OWNER TO postgres;

--
-- Name: editorial_id_editorial_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.editorial_id_editorial_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.editorial_id_editorial_seq OWNER TO postgres;

--
-- Name: editorial_id_editorial_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.editorial_id_editorial_seq OWNED BY datashelf.editorial.id_editorial;


--
-- Name: empleado; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.empleado (
    id_empleado integer NOT NULL,
    nombre_empleado character varying(100) NOT NULL,
    primer_apellido character varying(100) NOT NULL,
    cargo character varying(80) NOT NULL,
    id_sucursal integer NOT NULL
);


ALTER TABLE datashelf.empleado OWNER TO postgres;

--
-- Name: empleado_id_empleado_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.empleado_id_empleado_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.empleado_id_empleado_seq OWNER TO postgres;

--
-- Name: empleado_id_empleado_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.empleado_id_empleado_seq OWNED BY datashelf.empleado.id_empleado;


--
-- Name: libro; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.libro (
    id_libro integer NOT NULL,
    titulo_libro character varying(255) NOT NULL,
    anio_publicacion integer,
    isbn character varying(20) NOT NULL,
    numero_ejemplares integer DEFAULT 1 NOT NULL,
    id_editorial integer NOT NULL,
    id_catalogo integer NOT NULL,
    id_sucursal integer NOT NULL,
    CONSTRAINT libro_numero_ejemplares_check CHECK ((numero_ejemplares >= 0))
);


ALTER TABLE datashelf.libro OWNER TO postgres;

--
-- Name: libro_autor; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.libro_autor (
    id_libro integer NOT NULL,
    id_autor integer NOT NULL
);


ALTER TABLE datashelf.libro_autor OWNER TO postgres;

--
-- Name: libro_id_libro_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.libro_id_libro_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.libro_id_libro_seq OWNER TO postgres;

--
-- Name: libro_id_libro_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.libro_id_libro_seq OWNED BY datashelf.libro.id_libro;


--
-- Name: multa; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.multa (
    id_multa integer NOT NULL,
    id_detalle integer NOT NULL,
    monto numeric(10,2) NOT NULL,
    motivo character varying(150) NOT NULL,
    fecha_generacion date DEFAULT CURRENT_DATE NOT NULL,
    estado_pago character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL
);


ALTER TABLE datashelf.multa OWNER TO postgres;

--
-- Name: multa_id_multa_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.multa_id_multa_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.multa_id_multa_seq OWNER TO postgres;

--
-- Name: multa_id_multa_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.multa_id_multa_seq OWNED BY datashelf.multa.id_multa;


--
-- Name: prestamo; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.prestamo (
    id_prestamo integer NOT NULL,
    fecha_prestamo date DEFAULT CURRENT_DATE NOT NULL,
    fecha_limite date NOT NULL,
    estado character varying(30) DEFAULT 'Activo'::character varying NOT NULL,
    id_cliente integer NOT NULL,
    id_empleado integer NOT NULL
);


ALTER TABLE datashelf.prestamo OWNER TO postgres;

--
-- Name: prestamo_id_prestamo_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.prestamo_id_prestamo_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.prestamo_id_prestamo_seq OWNER TO postgres;

--
-- Name: prestamo_id_prestamo_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.prestamo_id_prestamo_seq OWNED BY datashelf.prestamo.id_prestamo;


--
-- Name: reserva; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.reserva (
    id_reserva integer NOT NULL,
    id_cliente integer NOT NULL,
    id_libro integer NOT NULL,
    fecha_reserva date DEFAULT CURRENT_DATE NOT NULL,
    estado character varying(20) DEFAULT 'Pendiente'::character varying NOT NULL
);


ALTER TABLE datashelf.reserva OWNER TO postgres;

--
-- Name: reserva_id_reserva_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.reserva_id_reserva_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.reserva_id_reserva_seq OWNER TO postgres;

--
-- Name: reserva_id_reserva_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.reserva_id_reserva_seq OWNED BY datashelf.reserva.id_reserva;


--
-- Name: sucursal; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.sucursal (
    id_sucursal integer NOT NULL,
    nombre character varying(100) NOT NULL,
    direccion character varying(200) NOT NULL,
    telefono character varying(20)
);


ALTER TABLE datashelf.sucursal OWNER TO postgres;

--
-- Name: sucursal_id_sucursal_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.sucursal_id_sucursal_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.sucursal_id_sucursal_seq OWNER TO postgres;

--
-- Name: sucursal_id_sucursal_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.sucursal_id_sucursal_seq OWNED BY datashelf.sucursal.id_sucursal;


--
-- Name: tipo_membresia; Type: TABLE; Schema: datashelf; Owner: postgres
--

CREATE TABLE datashelf.tipo_membresia (
    id_tipo integer NOT NULL,
    nombre character varying(50) NOT NULL,
    limite_prestamos integer DEFAULT 3 NOT NULL,
    dias_prestamo integer DEFAULT 7 NOT NULL,
    multa_dia numeric(10,2) NOT NULL
);


ALTER TABLE datashelf.tipo_membresia OWNER TO postgres;

--
-- Name: tipo_membresia_id_tipo_seq; Type: SEQUENCE; Schema: datashelf; Owner: postgres
--

CREATE SEQUENCE datashelf.tipo_membresia_id_tipo_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE datashelf.tipo_membresia_id_tipo_seq OWNER TO postgres;

--
-- Name: tipo_membresia_id_tipo_seq; Type: SEQUENCE OWNED BY; Schema: datashelf; Owner: postgres
--

ALTER SEQUENCE datashelf.tipo_membresia_id_tipo_seq OWNED BY datashelf.tipo_membresia.id_tipo;


--
-- Name: vw_libros_disponibles; Type: VIEW; Schema: datashelf; Owner: postgres
--

CREATE VIEW datashelf.vw_libros_disponibles AS
 SELECT l.id_libro,
    l.isbn,
    l.titulo_libro,
    l.anio_publicacion,
    c.nombre AS categoria,
    e.nombre_editorial AS editorial,
    s.nombre AS sucursal,
    l.numero_ejemplares AS ejemplares_disponibles
   FROM (((datashelf.libro l
     JOIN datashelf.catalogo c ON ((l.id_catalogo = c.id_catalogo)))
     JOIN datashelf.editorial e ON ((l.id_editorial = e.id_editorial)))
     JOIN datashelf.sucursal s ON ((l.id_sucursal = s.id_sucursal)))
  WHERE (l.numero_ejemplares > 0);


ALTER VIEW datashelf.vw_libros_disponibles OWNER TO postgres;

--
-- Name: vw_libros_mas_prestados; Type: VIEW; Schema: datashelf; Owner: postgres
--

CREATE VIEW datashelf.vw_libros_mas_prestados AS
 SELECT l.id_libro,
    l.isbn,
    l.titulo_libro,
    c.nombre AS categoria,
    count(dp.id_detalle) AS total_prestamos
   FROM ((datashelf.libro l
     JOIN datashelf.catalogo c ON ((l.id_catalogo = c.id_catalogo)))
     LEFT JOIN datashelf.detalle_prestamo dp ON ((l.id_libro = dp.id_libro)))
  GROUP BY l.id_libro, l.isbn, l.titulo_libro, c.nombre
  ORDER BY (count(dp.id_detalle)) DESC;


ALTER VIEW datashelf.vw_libros_mas_prestados OWNER TO postgres;

--
-- Name: vw_multas_pendientes; Type: VIEW; Schema: datashelf; Owner: postgres
--

CREATE VIEW datashelf.vw_multas_pendientes AS
 SELECT m.id_multa,
    c.id_cliente,
    (((c.nombre_cliente)::text || ' '::text) || (c.apellido_cliente)::text) AS cliente,
    c.estado AS estado_cliente,
    l.titulo_libro,
    m.monto,
    m.motivo,
    m.fecha_generacion
   FROM ((((datashelf.multa m
     JOIN datashelf.detalle_prestamo dp ON ((m.id_detalle = dp.id_detalle)))
     JOIN datashelf.prestamo p ON ((dp.id_prestamo = p.id_prestamo)))
     JOIN datashelf.cliente c ON ((p.id_cliente = c.id_cliente)))
     JOIN datashelf.libro l ON ((dp.id_libro = l.id_libro)))
  WHERE ((m.estado_pago)::text = 'Pendiente'::text);


ALTER VIEW datashelf.vw_multas_pendientes OWNER TO postgres;

--
-- Name: vw_prestamos_activos; Type: VIEW; Schema: datashelf; Owner: postgres
--

CREATE VIEW datashelf.vw_prestamos_activos AS
 SELECT p.id_prestamo,
    (((c.nombre_cliente)::text || ' '::text) || (c.apellido_cliente)::text) AS cliente,
    l.titulo_libro,
    s.nombre AS sucursal,
    p.fecha_prestamo,
    p.fecha_limite,
    (((emp.nombre_empleado)::text || ' '::text) || (emp.primer_apellido)::text) AS atendido_por
   FROM (((((datashelf.prestamo p
     JOIN datashelf.cliente c ON ((p.id_cliente = c.id_cliente)))
     JOIN datashelf.empleado emp ON ((p.id_empleado = emp.id_empleado)))
     JOIN datashelf.detalle_prestamo dp ON ((p.id_prestamo = dp.id_prestamo)))
     JOIN datashelf.libro l ON ((dp.id_libro = l.id_libro)))
     JOIN datashelf.sucursal s ON ((l.id_sucursal = s.id_sucursal)))
  WHERE (dp.fecha_devolucion IS NULL);


ALTER VIEW datashelf.vw_prestamos_activos OWNER TO postgres;

--
-- Name: vw_prestamos_vencidos; Type: VIEW; Schema: datashelf; Owner: postgres
--

CREATE VIEW datashelf.vw_prestamos_vencidos AS
 SELECT p.id_prestamo,
    c.id_cliente,
    (((c.nombre_cliente)::text || ' '::text) || (c.apellido_cliente)::text) AS cliente,
    l.titulo_libro,
    p.fecha_prestamo,
    p.fecha_limite,
    (CURRENT_DATE - p.fecha_limite) AS dias_atraso,
    (((CURRENT_DATE - p.fecha_limite))::numeric * tm.multa_dia) AS multa_estimada
   FROM ((((datashelf.prestamo p
     JOIN datashelf.cliente c ON ((p.id_cliente = c.id_cliente)))
     JOIN datashelf.tipo_membresia tm ON ((c.id_tipo = tm.id_tipo)))
     JOIN datashelf.detalle_prestamo dp ON ((p.id_prestamo = dp.id_prestamo)))
     JOIN datashelf.libro l ON ((dp.id_libro = l.id_libro)))
  WHERE ((dp.fecha_devolucion IS NULL) AND (p.fecha_limite < CURRENT_DATE));


ALTER VIEW datashelf.vw_prestamos_vencidos OWNER TO postgres;

--
-- Name: autor id_autor; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.autor ALTER COLUMN id_autor SET DEFAULT nextval('datashelf.autor_id_autor_seq'::regclass);


--
-- Name: catalogo id_catalogo; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.catalogo ALTER COLUMN id_catalogo SET DEFAULT nextval('datashelf.catalogo_id_catalogo_seq'::regclass);


--
-- Name: cliente id_cliente; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.cliente ALTER COLUMN id_cliente SET DEFAULT nextval('datashelf.cliente_id_cliente_seq'::regclass);


--
-- Name: detalle_prestamo id_detalle; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.detalle_prestamo ALTER COLUMN id_detalle SET DEFAULT nextval('datashelf.detalle_prestamo_id_detalle_seq'::regclass);


--
-- Name: editorial id_editorial; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.editorial ALTER COLUMN id_editorial SET DEFAULT nextval('datashelf.editorial_id_editorial_seq'::regclass);


--
-- Name: empleado id_empleado; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.empleado ALTER COLUMN id_empleado SET DEFAULT nextval('datashelf.empleado_id_empleado_seq'::regclass);


--
-- Name: libro id_libro; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro ALTER COLUMN id_libro SET DEFAULT nextval('datashelf.libro_id_libro_seq'::regclass);


--
-- Name: multa id_multa; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.multa ALTER COLUMN id_multa SET DEFAULT nextval('datashelf.multa_id_multa_seq'::regclass);


--
-- Name: prestamo id_prestamo; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.prestamo ALTER COLUMN id_prestamo SET DEFAULT nextval('datashelf.prestamo_id_prestamo_seq'::regclass);


--
-- Name: reserva id_reserva; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.reserva ALTER COLUMN id_reserva SET DEFAULT nextval('datashelf.reserva_id_reserva_seq'::regclass);


--
-- Name: sucursal id_sucursal; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.sucursal ALTER COLUMN id_sucursal SET DEFAULT nextval('datashelf.sucursal_id_sucursal_seq'::regclass);


--
-- Name: tipo_membresia id_tipo; Type: DEFAULT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.tipo_membresia ALTER COLUMN id_tipo SET DEFAULT nextval('datashelf.tipo_membresia_id_tipo_seq'::regclass);


--
-- Data for Name: autor; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.autor (id_autor, nombre_autor, apellido_autor, nacionalidad) FROM stdin;
1	Gabriel	García Márquez	Colombiana
2	Juan	Rulfo	Mexicana
3	Isabel	Allende	Chilena
4	Isaac	Asimov	Estadounidense
5	Yuval Noah	Harari	Israelí
6	Octavio	Paz	Mexicana
7	Carl	Sagan	Estadounidense
8	Robert C.	Martin	Estadounidense
\.


--
-- Data for Name: catalogo; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.catalogo (id_catalogo, nombre) FROM stdin;
1	Literatura Latinoamericana
2	Ciencia Ficción y Fantasía
3	Historia y Política
4	Ciencias Computacionales
5	Psicología y Desarrollo Personal
6	Divulgación Científica
\.


--
-- Data for Name: cliente; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.cliente (id_cliente, nombre_cliente, apellido_cliente, estado, fecha_registro, id_tipo) FROM stdin;
1	María	González	Activo	2025-01-15	2
2	José	Martínez	Activo	2025-02-20	1
3	Ana	Sánchez	Activo	2025-03-10	3
6	Jorge	Vargas	Activo	2026-01-09	2
7	Elena	Castro	Activo	2026-02-14	1
8	Fernando	Ruiz	Activo	2026-04-01	3
5	Carmen	Flores	Activo	2025-08-12	1
4	Luis	Torres	Activo	2025-05-05	2
\.


--
-- Data for Name: detalle_prestamo; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.detalle_prestamo (id_detalle, id_prestamo, id_libro, fecha_detalle, fecha_devolucion) FROM stdin;
1	1	1	2026-11-29	\N
2	1	2	2026-11-29	\N
3	2	4	2026-11-16	\N
4	3	5	2026-11-11	2026-11-23
5	4	8	2026-11-13	2026-12-01
6	5	7	2026-11-06	2026-11-16
7	6	2	2026-12-01	\N
\.


--
-- Data for Name: editorial; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.editorial (id_editorial, nombre_editorial) FROM stdin;
1	Fondo de Cultura Económica
2	Editorial Planeta
3	Penguin Random House
4	Anagrama
5	O'Reilly Media
6	Porrúa
\.


--
-- Data for Name: empleado; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.empleado (id_empleado, nombre_empleado, primer_apellido, cargo, id_sucursal) FROM stdin;
1	Laura	Mendoza	Bibliotecaria Principal	1
2	Roberto	Gómez	Auxiliar de Préstamos	1
3	Sofía	Ramírez	Encargada de Sucursal	2
4	Diego	Hernández	Auxiliar de Préstamos	3
\.


--
-- Data for Name: libro; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.libro (id_libro, titulo_libro, anio_publicacion, isbn, numero_ejemplares, id_editorial, id_catalogo, id_sucursal) FROM stdin;
3	La casa de los espíritus	1982	978-8401352898	4	2	1	2
6	El laberinto de la soledad	1950	978-9681603014	4	1	3	3
9	Yo, Robot	1950	978-8435018159	2	4	2	3
10	El amor en los tiempos del cólera	1985	978-0307387264	4	3	1	1
1	Cien años de soledad	1967	978-0307474728	5	3	1	1
4	Fundación	1951	978-8497599245	2	3	2	1
5	Sapiens: De animales a dioses	2011	978-8499926223	7	3	3	2
8	Clean Code	2008	978-0132350884	5	5	4	2
7	Cosmos	1980	978-8408053040	3	2	6	1
2	Pedro Páramo	1955	978-9681600112	3	1	1	1
\.


--
-- Data for Name: libro_autor; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.libro_autor (id_libro, id_autor) FROM stdin;
1	1
2	2
3	3
4	4
5	5
6	6
7	7
8	8
9	4
10	1
\.


--
-- Data for Name: multa; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.multa (id_multa, id_detalle, monto, motivo, fecha_generacion, estado_pago) FROM stdin;
2	6	45.00	Retraso de 3 día(s) en la devolución	2026-11-16	Pagada
1	5	40.00	Retraso de 4 día(s) en la devolución	2026-12-01	Pagada
\.


--
-- Data for Name: prestamo; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.prestamo (id_prestamo, fecha_prestamo, fecha_limite, estado, id_cliente, id_empleado) FROM stdin;
1	2026-11-29	2026-12-06	Activo	1	1
2	2026-11-16	2026-11-23	Activo	2	2
3	2026-11-11	2026-11-25	Devuelto	3	3
4	2026-11-13	2026-11-27	Devuelto	4	1
5	2026-11-06	2026-11-13	Devuelto	5	4
6	2026-12-01	2026-12-15	Activo	1	1
\.


--
-- Data for Name: reserva; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.reserva (id_reserva, id_cliente, id_libro, fecha_reserva, estado) FROM stdin;
1	6	1	2026-11-30	Pendiente
2	7	4	2026-12-01	Pendiente
3	8	8	2026-11-28	Completada
\.


--
-- Data for Name: sucursal; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.sucursal (id_sucursal, nombre, direccion, telefono) FROM stdin;
1	Sucursal Centro	Av. Independencia 405, Col. Centro	9511112233
2	Sucursal Norte	Calz. Porfirio Díaz 120, Reforma	9514445566
3	Sucursal Sur	Av. Universidad 890, Ex-Hacienda Candiani	9517778899
\.


--
-- Data for Name: tipo_membresia; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.tipo_membresia (id_tipo, nombre, limite_prestamos, dias_prestamo, multa_dia) FROM stdin;
1	Básica	2	7	15.00
2	Estudiante	4	14	10.00
3	Investigador	8	30	20.00
\.


--
-- Name: autor_id_autor_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.autor_id_autor_seq', 8, true);


--
-- Name: catalogo_id_catalogo_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.catalogo_id_catalogo_seq', 6, true);


--
-- Name: cliente_id_cliente_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.cliente_id_cliente_seq', 8, true);


--
-- Name: detalle_prestamo_id_detalle_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.detalle_prestamo_id_detalle_seq', 11, true);


--
-- Name: editorial_id_editorial_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.editorial_id_editorial_seq', 6, true);


--
-- Name: empleado_id_empleado_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.empleado_id_empleado_seq', 4, true);


--
-- Name: libro_id_libro_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.libro_id_libro_seq', 10, true);


--
-- Name: multa_id_multa_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.multa_id_multa_seq', 2, true);


--
-- Name: prestamo_id_prestamo_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.prestamo_id_prestamo_seq', 8, true);


--
-- Name: reserva_id_reserva_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.reserva_id_reserva_seq', 3, true);


--
-- Name: sucursal_id_sucursal_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.sucursal_id_sucursal_seq', 3, true);


--
-- Name: tipo_membresia_id_tipo_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.tipo_membresia_id_tipo_seq', 3, true);


--
-- Name: autor autor_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.autor
    ADD CONSTRAINT autor_pkey PRIMARY KEY (id_autor);


--
-- Name: catalogo catalogo_nombre_key; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.catalogo
    ADD CONSTRAINT catalogo_nombre_key UNIQUE (nombre);


--
-- Name: catalogo catalogo_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.catalogo
    ADD CONSTRAINT catalogo_pkey PRIMARY KEY (id_catalogo);


--
-- Name: cliente cliente_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.cliente
    ADD CONSTRAINT cliente_pkey PRIMARY KEY (id_cliente);


--
-- Name: detalle_prestamo detalle_prestamo_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.detalle_prestamo
    ADD CONSTRAINT detalle_prestamo_pkey PRIMARY KEY (id_detalle);


--
-- Name: editorial editorial_nombre_editorial_key; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.editorial
    ADD CONSTRAINT editorial_nombre_editorial_key UNIQUE (nombre_editorial);


--
-- Name: editorial editorial_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.editorial
    ADD CONSTRAINT editorial_pkey PRIMARY KEY (id_editorial);


--
-- Name: empleado empleado_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.empleado
    ADD CONSTRAINT empleado_pkey PRIMARY KEY (id_empleado);


--
-- Name: libro_autor libro_autor_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro_autor
    ADD CONSTRAINT libro_autor_pkey PRIMARY KEY (id_libro, id_autor);


--
-- Name: libro libro_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro
    ADD CONSTRAINT libro_pkey PRIMARY KEY (id_libro);


--
-- Name: multa multa_id_detalle_key; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.multa
    ADD CONSTRAINT multa_id_detalle_key UNIQUE (id_detalle);


--
-- Name: multa multa_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.multa
    ADD CONSTRAINT multa_pkey PRIMARY KEY (id_multa);


--
-- Name: prestamo prestamo_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.prestamo
    ADD CONSTRAINT prestamo_pkey PRIMARY KEY (id_prestamo);


--
-- Name: reserva reserva_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.reserva
    ADD CONSTRAINT reserva_pkey PRIMARY KEY (id_reserva);


--
-- Name: sucursal sucursal_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.sucursal
    ADD CONSTRAINT sucursal_pkey PRIMARY KEY (id_sucursal);


--
-- Name: tipo_membresia tipo_membresia_nombre_key; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.tipo_membresia
    ADD CONSTRAINT tipo_membresia_nombre_key UNIQUE (nombre);


--
-- Name: tipo_membresia tipo_membresia_pkey; Type: CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.tipo_membresia
    ADD CONSTRAINT tipo_membresia_pkey PRIMARY KEY (id_tipo);


--
-- Name: detalle_prestamo trg_al_devolver_libro; Type: TRIGGER; Schema: datashelf; Owner: postgres
--

CREATE TRIGGER trg_al_devolver_libro AFTER UPDATE OF fecha_devolucion ON datashelf.detalle_prestamo FOR EACH ROW EXECUTE FUNCTION datashelf.fn_registrar_devolucion();


--
-- Name: multa trg_al_pagar_multa; Type: TRIGGER; Schema: datashelf; Owner: postgres
--

CREATE TRIGGER trg_al_pagar_multa AFTER UPDATE OF estado_pago ON datashelf.multa FOR EACH ROW EXECUTE FUNCTION datashelf.fn_reactivar_cliente_multa();


--
-- Name: detalle_prestamo trg_al_prestar_libro; Type: TRIGGER; Schema: datashelf; Owner: postgres
--

CREATE TRIGGER trg_al_prestar_libro BEFORE INSERT ON datashelf.detalle_prestamo FOR EACH ROW EXECUTE FUNCTION datashelf.fn_registrar_prestamo();


--
-- Name: cliente fk_cliente_membresia; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.cliente
    ADD CONSTRAINT fk_cliente_membresia FOREIGN KEY (id_tipo) REFERENCES datashelf.tipo_membresia(id_tipo) ON UPDATE CASCADE;


--
-- Name: detalle_prestamo fk_detalle_libro; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.detalle_prestamo
    ADD CONSTRAINT fk_detalle_libro FOREIGN KEY (id_libro) REFERENCES datashelf.libro(id_libro);


--
-- Name: detalle_prestamo fk_detalle_prestamo; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.detalle_prestamo
    ADD CONSTRAINT fk_detalle_prestamo FOREIGN KEY (id_prestamo) REFERENCES datashelf.prestamo(id_prestamo) ON DELETE CASCADE;


--
-- Name: empleado fk_empleado_sucursal; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.empleado
    ADD CONSTRAINT fk_empleado_sucursal FOREIGN KEY (id_sucursal) REFERENCES datashelf.sucursal(id_sucursal) ON UPDATE CASCADE;


--
-- Name: libro_autor fk_la_autor; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro_autor
    ADD CONSTRAINT fk_la_autor FOREIGN KEY (id_autor) REFERENCES datashelf.autor(id_autor) ON DELETE CASCADE;


--
-- Name: libro_autor fk_la_libro; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro_autor
    ADD CONSTRAINT fk_la_libro FOREIGN KEY (id_libro) REFERENCES datashelf.libro(id_libro) ON DELETE CASCADE;


--
-- Name: libro fk_libro_catalogo; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro
    ADD CONSTRAINT fk_libro_catalogo FOREIGN KEY (id_catalogo) REFERENCES datashelf.catalogo(id_catalogo);


--
-- Name: libro fk_libro_editorial; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro
    ADD CONSTRAINT fk_libro_editorial FOREIGN KEY (id_editorial) REFERENCES datashelf.editorial(id_editorial);


--
-- Name: libro fk_libro_sucursal; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.libro
    ADD CONSTRAINT fk_libro_sucursal FOREIGN KEY (id_sucursal) REFERENCES datashelf.sucursal(id_sucursal);


--
-- Name: multa fk_multa_detalle; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.multa
    ADD CONSTRAINT fk_multa_detalle FOREIGN KEY (id_detalle) REFERENCES datashelf.detalle_prestamo(id_detalle);


--
-- Name: prestamo fk_prestamo_cliente; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.prestamo
    ADD CONSTRAINT fk_prestamo_cliente FOREIGN KEY (id_cliente) REFERENCES datashelf.cliente(id_cliente);


--
-- Name: prestamo fk_prestamo_empleado; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.prestamo
    ADD CONSTRAINT fk_prestamo_empleado FOREIGN KEY (id_empleado) REFERENCES datashelf.empleado(id_empleado);


--
-- Name: reserva fk_reserva_cliente; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.reserva
    ADD CONSTRAINT fk_reserva_cliente FOREIGN KEY (id_cliente) REFERENCES datashelf.cliente(id_cliente);


--
-- Name: reserva fk_reserva_libro; Type: FK CONSTRAINT; Schema: datashelf; Owner: postgres
--

ALTER TABLE ONLY datashelf.reserva
    ADD CONSTRAINT fk_reserva_libro FOREIGN KEY (id_libro) REFERENCES datashelf.libro(id_libro);


--
-- Name: SCHEMA datashelf; Type: ACL; Schema: -; Owner: postgres
--

GRANT ALL ON SCHEMA datashelf TO rol_admin;
GRANT USAGE ON SCHEMA datashelf TO rol_bibliotecario;


--
-- Name: TABLE autor; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.autor TO rol_admin;
GRANT SELECT ON TABLE datashelf.autor TO rol_bibliotecario;


--
-- Name: SEQUENCE autor_id_autor_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.autor_id_autor_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.autor_id_autor_seq TO rol_bibliotecario;


--
-- Name: TABLE catalogo; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.catalogo TO rol_admin;
GRANT SELECT ON TABLE datashelf.catalogo TO rol_bibliotecario;


--
-- Name: SEQUENCE catalogo_id_catalogo_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.catalogo_id_catalogo_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.catalogo_id_catalogo_seq TO rol_bibliotecario;


--
-- Name: TABLE cliente; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.cliente TO rol_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE datashelf.cliente TO rol_bibliotecario;


--
-- Name: SEQUENCE cliente_id_cliente_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.cliente_id_cliente_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.cliente_id_cliente_seq TO rol_bibliotecario;


--
-- Name: TABLE detalle_prestamo; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.detalle_prestamo TO rol_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE datashelf.detalle_prestamo TO rol_bibliotecario;


--
-- Name: SEQUENCE detalle_prestamo_id_detalle_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.detalle_prestamo_id_detalle_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.detalle_prestamo_id_detalle_seq TO rol_bibliotecario;


--
-- Name: TABLE editorial; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.editorial TO rol_admin;
GRANT SELECT ON TABLE datashelf.editorial TO rol_bibliotecario;


--
-- Name: SEQUENCE editorial_id_editorial_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.editorial_id_editorial_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.editorial_id_editorial_seq TO rol_bibliotecario;


--
-- Name: TABLE empleado; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.empleado TO rol_admin;
GRANT SELECT ON TABLE datashelf.empleado TO rol_bibliotecario;


--
-- Name: SEQUENCE empleado_id_empleado_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.empleado_id_empleado_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.empleado_id_empleado_seq TO rol_bibliotecario;


--
-- Name: TABLE libro; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.libro TO rol_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE datashelf.libro TO rol_bibliotecario;


--
-- Name: TABLE libro_autor; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.libro_autor TO rol_admin;
GRANT SELECT ON TABLE datashelf.libro_autor TO rol_bibliotecario;


--
-- Name: SEQUENCE libro_id_libro_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.libro_id_libro_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.libro_id_libro_seq TO rol_bibliotecario;


--
-- Name: TABLE multa; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.multa TO rol_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE datashelf.multa TO rol_bibliotecario;


--
-- Name: SEQUENCE multa_id_multa_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.multa_id_multa_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.multa_id_multa_seq TO rol_bibliotecario;


--
-- Name: TABLE prestamo; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.prestamo TO rol_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE datashelf.prestamo TO rol_bibliotecario;


--
-- Name: SEQUENCE prestamo_id_prestamo_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.prestamo_id_prestamo_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.prestamo_id_prestamo_seq TO rol_bibliotecario;


--
-- Name: TABLE reserva; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.reserva TO rol_admin;
GRANT SELECT,INSERT,UPDATE ON TABLE datashelf.reserva TO rol_bibliotecario;


--
-- Name: SEQUENCE reserva_id_reserva_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.reserva_id_reserva_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.reserva_id_reserva_seq TO rol_bibliotecario;


--
-- Name: TABLE sucursal; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.sucursal TO rol_admin;
GRANT SELECT ON TABLE datashelf.sucursal TO rol_bibliotecario;


--
-- Name: SEQUENCE sucursal_id_sucursal_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.sucursal_id_sucursal_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.sucursal_id_sucursal_seq TO rol_bibliotecario;


--
-- Name: TABLE tipo_membresia; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.tipo_membresia TO rol_admin;
GRANT SELECT ON TABLE datashelf.tipo_membresia TO rol_bibliotecario;


--
-- Name: SEQUENCE tipo_membresia_id_tipo_seq; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON SEQUENCE datashelf.tipo_membresia_id_tipo_seq TO rol_admin;
GRANT SELECT,USAGE ON SEQUENCE datashelf.tipo_membresia_id_tipo_seq TO rol_bibliotecario;


--
-- Name: TABLE vw_libros_disponibles; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.vw_libros_disponibles TO rol_admin;
GRANT SELECT ON TABLE datashelf.vw_libros_disponibles TO rol_bibliotecario;


--
-- Name: TABLE vw_libros_mas_prestados; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.vw_libros_mas_prestados TO rol_admin;
GRANT SELECT ON TABLE datashelf.vw_libros_mas_prestados TO rol_bibliotecario;


--
-- Name: TABLE vw_multas_pendientes; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.vw_multas_pendientes TO rol_admin;
GRANT SELECT ON TABLE datashelf.vw_multas_pendientes TO rol_bibliotecario;


--
-- Name: TABLE vw_prestamos_activos; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.vw_prestamos_activos TO rol_admin;
GRANT SELECT ON TABLE datashelf.vw_prestamos_activos TO rol_bibliotecario;


--
-- Name: TABLE vw_prestamos_vencidos; Type: ACL; Schema: datashelf; Owner: postgres
--

GRANT ALL ON TABLE datashelf.vw_prestamos_vencidos TO rol_admin;
GRANT SELECT ON TABLE datashelf.vw_prestamos_vencidos TO rol_bibliotecario;


--
-- PostgreSQL database dump complete
--

\unrestrict gq1LCYFL4ZcPvoCDokx9jVuZIyYB4XHZGswmqYAc7bkgpkBB3Xv9woEFn80BlLs

