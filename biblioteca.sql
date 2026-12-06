--
-- PostgreSQL database dump
--

\restrict pNo4HUUJFgxbVHce3LVsccg3RFhiZGYY5brKiZfR574HMlFDimkWpJSFVqIFV0V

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
9	Héctor	Ramírez López	Española
10	Miguel	Sánchez Ramos	Chilena
11	Julia	Díaz Rojas	Uruguaya
12	Carmen	Vega Martínez	Argentina
13	Iván	Martínez Castro	Británica
14	Hugo	Soto Hernández	Brasileña
15	Sergio	Ibarra Ramos	Francesa
16	Héctor	Vega Cortés	Española
17	Patricia	Gutiérrez Vargas	Cubana
18	Tomás	Flores Silva	Uruguaya
19	Verónica	Luna Herrera	Cubana
20	Miguel	Castro Ramos	Colombiana
21	Héctor	Guzmán Fuentes	Mexicana
22	Óscar	Ramos Herrera	Venezolana
23	Ricardo	Ortiz Sánchez	Argentina
24	Miguel	Vargas Morales	Estadounidense
25	Verónica	Ibarra Luna	Británica
26	Natalia	Medina Vega	Argentina
27	Rosa	Salazar Soto	Británica
28	Lucía	Flores Domínguez	Argentina
29	Pablo	Reyes Ríos	Peruana
30	Julia	López Díaz	Peruana
31	María	Martínez Vega	Española
32	Héctor	Domínguez Gómez	Peruana
33	Carmen	Fuentes Aguilar	Chilena
34	Carmen	Pérez Aguilar	Brasileña
35	Valeria	Soto Martínez	Cubana
36	Patricia	Ramos Ortiz	Alemana
37	Ricardo	Vargas Ríos	Mexicana
38	Miguel	Sánchez Jiménez	Alemana
39	Héctor	Cruz Salazar	Uruguaya
40	Luis	González Pérez	Peruana
41	Elena	Morales Rojas	Española
42	Pablo	Díaz Ruiz	Venezolana
43	Carlos	López Pérez	Colombiana
44	Camila	Martínez Guzmán	Francesa
45	Carlos	Mendoza Campos	Peruana
46	Ricardo	Torres Salazar	Británica
47	Sergio	Ramírez Guzmán	Peruana
48	Hugo	Herrera Pérez	Alemana
49	Ricardo	Fuentes Martínez	Española
50	Miguel	Gómez Campos	Española
51	Daniela	Ortiz González	Colombiana
52	Laura	Campos Cruz	Chilena
53	Sofía	Díaz Mora	Francesa
54	Verónica	Vega Sánchez	Estadounidense
55	Luis	Mora Ruiz	Brasileña
56	Pablo	Torres Mora	Alemana
57	Rosa	Cruz Ibarra	Argentina
58	Hugo	Fuentes Ramírez	Estadounidense
59	Gabriela	Ibarra López	Francesa
60	Raúl	Campos Jiménez	Brasileña
61	Luis	Mendoza Soto	Francesa
62	José	Navarro Rojas	Venezolana
63	Óscar	González Cruz	Mexicana
64	Laura	Ibarra Hernández	Británica
65	Rosa	Ruiz Jiménez	Estadounidense
66	Laura	Gómez Jiménez	Mexicana
67	María	Torres López	Estadounidense
68	Iván	Torres Aguilar	Uruguaya
69	Mariana	Luna Aguilar	Cubana
70	Laura	Mendoza Flores	Estadounidense
71	Alejandro	Vargas Mora	Británica
72	Fernanda	Pérez Sánchez	Brasileña
73	Ricardo	Hernández Cortés	Brasileña
74	Emilio	Salazar Martínez	Alemana
75	Ricardo	Soto Vargas	Argentina
76	Fernanda	Torres Ortiz	Colombiana
77	Iván	Luna López	Estadounidense
78	Andrés	Ibarra Soto	Cubana
79	Héctor	Mora Sánchez	Italiana
80	Gabriela	Hernández Navarro	Alemana
81	Jorge	Jiménez Hernández	Española
82	Verónica	Herrera Flores	Venezolana
83	Sofía	Ramos Ortiz	Cubana
84	Hugo	González Ramírez	Colombiana
85	Fernanda	Fuentes Rojas	Argentina
86	Tomás	Mendoza Rojas	Brasileña
87	Ricardo	Domínguez Sánchez	Chilena
88	Raúl	Domínguez López	Británica
89	Mariana	Díaz Medina	Uruguaya
90	Laura	Gómez Campos	Estadounidense
91	María	Sánchez Herrera	Estadounidense
92	Fernando	Flores Martínez	Venezolana
93	Iván	Mora Torres	Cubana
94	Lucía	Ibarra Reyes	Peruana
95	Mariana	Navarro Ríos	Chilena
96	Mariana	Soto Ríos	Brasileña
97	Ana	Mendoza Medina	Brasileña
98	Carmen	Navarro Domínguez	Venezolana
99	Hugo	Jiménez Martínez	Cubana
100	Natalia	Mendoza Castro	Británica
101	Julia	Jiménez Soto	Cubana
102	Héctor	Pérez Díaz	Uruguaya
103	Gabriela	Ramírez Ríos	Italiana
104	Diego	Gutiérrez Torres	Española
105	Alejandro	Salazar López	Chilena
106	Ricardo	Cortés Jiménez	Argentina
107	Emilio	Vargas Campos	Estadounidense
108	Lucía	Hernández Gómez	Estadounidense
109	María	Gutiérrez Rojas	Brasileña
110	Hugo	Rojas López	Venezolana
111	Julia	Luna Ortiz	Italiana
112	Sergio	Sánchez Aguilar	Española
113	Lucía	Castro Cortés	Alemana
114	Roberto	Aguilar Castro	Chilena
115	Luis	Jiménez Guzmán	Cubana
116	Laura	Pérez Ríos	Chilena
117	Andrés	González Flores	Cubana
118	Laura	Medina Reyes	Francesa
119	Rosa	Herrera Ortiz	Española
120	Daniela	Morales Vargas	Británica
121	Camila	López Jiménez	Española
122	Sofía	Morales Ruiz	Británica
123	Iván	Cruz Ortiz	Alemana
124	Rosa	Martínez Reyes	Uruguaya
125	Valeria	Flores Medina	Colombiana
126	Roberto	Ruiz Fuentes	Francesa
127	Paola	Mendoza Flores	Mexicana
128	Emilio	Cortés Castro	Colombiana
129	Patricia	Jiménez Gutiérrez	Estadounidense
130	Iván	Torres Cruz	Cubana
131	Adriana	Díaz Díaz	Mexicana
132	Lucía	Medina Ríos	Mexicana
133	Carlos	Morales Castro	Uruguaya
134	Daniela	Ortiz Martínez	Argentina
135	Carmen	Campos Morales	Cubana
136	Valeria	Salazar Soto	Estadounidense
137	Natalia	Ramírez Ramírez	Española
138	Mariana	Gutiérrez Pérez	Chilena
139	Raúl	López Medina	Británica
140	Sergio	Vega Soto	Estadounidense
141	Óscar	González Morales	Argentina
142	Pablo	Pérez Navarro	Cubana
143	Adriana	Pérez Silva	Chilena
144	Luis	Navarro Luna	Cubana
145	Camila	Ruiz Martínez	Argentina
146	Héctor	Fuentes Domínguez	Peruana
147	Diego	Jiménez Luna	Brasileña
148	Ricardo	Mendoza Mendoza	Italiana
149	Rosa	Ríos Castro	Alemana
150	Miguel	Hernández Reyes	Española
151	Mariana	Cruz Castro	Estadounidense
152	Ana	Ríos Ruiz	Brasileña
153	Laura	Gómez Gutiérrez	Británica
154	Lucía	Fuentes Martínez	Mexicana
155	Héctor	Morales López	Española
156	Lucía	Guzmán Medina	Italiana
157	Fernando	Ramos Rojas	Peruana
158	Camila	Mora Ibarra	Mexicana
159	Sofía	Ruiz Domínguez	Estadounidense
160	Patricia	Soto Fuentes	Chilena
161	Hugo	González Pérez	Chilena
162	Valeria	Rojas Hernández	Francesa
163	Alejandro	Sánchez Castro	Mexicana
164	Carlos	Campos Martínez	Mexicana
165	Tomás	Silva Castro	Venezolana
166	Natalia	Morales Silva	Uruguaya
167	Adriana	López Ortiz	Brasileña
168	Paola	Martínez Mora	Venezolana
169	Ricardo	Navarro Fuentes	Francesa
170	Camila	González Cortés	Venezolana
171	Laura	González Castro	Francesa
172	Luis	Vargas Gutiérrez	Alemana
173	Natalia	Mendoza López	Uruguaya
174	Ana	Herrera Salazar	Francesa
175	Laura	Rojas Reyes	Venezolana
176	Miguel	Vega Luna	Italiana
177	Verónica	González Gómez	Peruana
178	Hugo	Soto Hernández	Colombiana
179	Fernanda	Hernández Domínguez	Italiana
180	Roberto	Herrera Ramos	Venezolana
181	Verónica	Torres Ibarra	Peruana
182	Fernando	Morales Flores	Española
183	Carlos	Vega Mendoza	Brasileña
184	Emilio	Ramírez Luna	Estadounidense
185	Tomás	Rojas Medina	Estadounidense
186	Gabriela	Mendoza Vargas	Colombiana
187	Ricardo	Castro Hernández	Venezolana
188	Hugo	Ibarra Ramos	Estadounidense
189	María	Navarro Salazar	Francesa
190	Luis	López Martínez	Argentina
191	Hugo	Campos Mendoza	Uruguaya
192	Laura	Morales Reyes	Argentina
193	Carlos	Campos Herrera	Cubana
194	Óscar	González Vargas	Mexicana
195	Gabriela	Mora Jiménez	Británica
196	Laura	Ibarra Gutiérrez	Española
197	Carlos	Ibarra Silva	Cubana
198	Natalia	Vargas Díaz	Argentina
199	Fernando	López Díaz	Italiana
200	Elena	Soto Ramírez	Chilena
201	Valeria	Domínguez Martínez	Venezolana
202	Mariana	Díaz López	Británica
203	María	Navarro Herrera	Uruguaya
204	Emilio	López Vega	Española
205	Ana	Hernández Cortés	Italiana
206	Adriana	González Hernández	Uruguaya
207	Adriana	Torres Vega	Alemana
208	Rosa	Ibarra Castro	Estadounidense
209	Lucía	Gómez Sánchez	Española
210	José	Luna Vega	Brasileña
211	Tomás	Morales Hernández	Estadounidense
212	Luis	Hernández Díaz	Estadounidense
213	Ricardo	Martínez Rojas	Brasileña
214	Raúl	Aguilar González	Cubana
215	Fernando	Guzmán Vargas	Argentina
216	Adriana	Campos Pérez	Cubana
217	Verónica	Domínguez Torres	Estadounidense
218	Patricia	Castro Mendoza	Chilena
219	Verónica	Fuentes Silva	Uruguaya
220	Julia	Guzmán Mora	Cubana
221	Tomás	Rojas Castro	Mexicana
222	Héctor	Gutiérrez Cortés	Española
223	Fernanda	Salazar Torres	Alemana
224	Hugo	Mora Medina	Argentina
225	Diego	Gómez Aguilar	Colombiana
226	José	Flores Mendoza	Francesa
227	Ana	Torres Guzmán	Española
228	Elena	González Cruz	Estadounidense
229	Sergio	Castro Navarro	Uruguaya
230	Pablo	Gutiérrez Reyes	Estadounidense
231	Adriana	Castro Morales	Española
232	Diego	Flores Martínez	Peruana
233	Sofía	Cruz Morales	Mexicana
234	Fernando	Vega Mendoza	Peruana
235	Rosa	Navarro González	Argentina
236	Sergio	Díaz Ramírez	Cubana
237	Roberto	Díaz Medina	Argentina
238	Luis	Ramírez Gómez	Alemana
239	Natalia	Jiménez Ramos	Venezolana
240	Valeria	González Pérez	Argentina
241	Roberto	Gutiérrez Luna	Francesa
242	Héctor	Díaz Cortés	Alemana
243	Lucía	González Castro	Uruguaya
244	Ana	Domínguez Reyes	Peruana
245	Adriana	Cruz Martínez	Italiana
246	Carmen	Navarro Flores	Argentina
247	Óscar	Fuentes López	Uruguaya
248	María	Medina Domínguez	Uruguaya
249	Tomás	Ríos Navarro	Uruguaya
250	Miguel	Torres Rojas	Uruguaya
251	Pablo	Soto Gómez	Venezolana
252	Miguel	Rojas López	Española
253	Carlos	Flores Morales	Argentina
254	Sergio	Sánchez Ruiz	Italiana
255	Verónica	Cortés Mendoza	Brasileña
256	Hugo	González Salazar	Chilena
257	Laura	Ibarra Campos	Italiana
258	Emilio	Aguilar Domínguez	Española
259	Diego	Mendoza Ibarra	Venezolana
260	Ricardo	Martínez Torres	Uruguaya
261	Diego	Hernández Ramírez	Española
262	Rosa	Mendoza Fuentes	Italiana
263	Carlos	Cruz Hernández	Alemana
264	Luis	Domínguez Ramos	Mexicana
265	Elena	Torres Herrera	Venezolana
266	Andrés	Salazar Pérez	Británica
267	Raúl	Ramírez Sánchez	Venezolana
268	Iván	Mendoza Ríos	Brasileña
269	Paola	Morales Vargas	Chilena
270	Ricardo	Gutiérrez Ramos	Cubana
271	Camila	Sánchez Torres	Venezolana
272	Ricardo	Torres Ortiz	Cubana
273	Adriana	Jiménez Cruz	Mexicana
274	Patricia	Fuentes González	Española
275	Patricia	Soto Ramírez	Uruguaya
276	Fernando	Sánchez Ramírez	Cubana
277	Elena	Pérez Salazar	Brasileña
278	Laura	Ríos Torres	Cubana
279	Tomás	Cortés Luna	Cubana
280	Óscar	Cruz Silva	Uruguaya
281	José	Sánchez Flores	Estadounidense
282	Mariana	Domínguez Aguilar	Venezolana
283	Rosa	Pérez López	Brasileña
284	Ana	Medina Ruiz	Francesa
285	Roberto	Cortés Campos	Francesa
286	María	Reyes Martínez	Cubana
287	Mariana	Luna Mora	Alemana
288	Camila	Mora Pérez	Británica
289	Laura	Navarro Salazar	Brasileña
290	Rosa	Jiménez Pérez	Argentina
291	Julia	Ramírez Gómez	Venezolana
292	Valeria	Campos Mora	Alemana
293	Daniela	Fuentes López	Peruana
294	Héctor	Vargas Medina	Mexicana
295	Patricia	Reyes Sánchez	Española
296	Diego	Mendoza Torres	Mexicana
297	Miguel	Luna Morales	Italiana
298	Camila	Morales Salazar	Venezolana
299	Roberto	Gómez Castro	Argentina
300	Alejandro	Campos Ríos	Estadounidense
301	Daniela	Silva Ibarra	Española
302	Laura	Ramos Ibarra	Cubana
303	Carlos	Vega Mora	Argentina
304	Adriana	Hernández Fuentes	Peruana
305	Carlos	Herrera Vega	Italiana
306	Roberto	Salazar Vargas	Uruguaya
307	Diego	Ruiz Castro	Italiana
308	Rosa	Ramos Medina	Británica
309	Diego	Campos Cruz	Brasileña
310	Valeria	Mendoza González	Española
311	Carmen	Soto Luna	Francesa
312	Gabriela	Gómez Ibarra	Brasileña
313	Mariana	Hernández Sánchez	Española
314	Daniela	Ortiz Ruiz	Cubana
315	Ana	Vargas Ramírez	Brasileña
316	Patricia	Ruiz Soto	Cubana
317	Carmen	Vargas Ortiz	Brasileña
318	Verónica	Ortiz Díaz	Uruguaya
319	Rosa	López López	Colombiana
320	Natalia	Cruz Ríos	Francesa
321	Raúl	Ramos Medina	Española
322	Carmen	Morales Jiménez	Peruana
323	María	Silva Herrera	Chilena
324	Diego	Hernández Díaz	Italiana
325	Mariana	Gómez Morales	Mexicana
326	Camila	Castro Ramos	Española
327	Jorge	Campos Rojas	Brasileña
328	Sofía	Flores Rojas	Francesa
329	Héctor	Navarro Salazar	Uruguaya
330	Raúl	Torres Campos	Española
331	Adriana	Ruiz Flores	Italiana
332	Pablo	Mora Guzmán	Venezolana
333	Patricia	Cortés Aguilar	Chilena
334	Sofía	Morales Mendoza	Británica
335	Roberto	Ríos Jiménez	Venezolana
336	Laura	Gutiérrez Soto	Peruana
337	María	Flores Salazar	Británica
338	Fernando	Silva Ibarra	Argentina
339	Sofía	Jiménez Vega	Española
340	Laura	Ramírez Hernández	Uruguaya
341	María	Pérez Cruz	Alemana
342	Pablo	Medina Campos	Británica
343	Miguel	Flores Morales	Cubana
344	Tomás	Guzmán Martínez	Italiana
345	Ricardo	Vargas Aguilar	Colombiana
346	Natalia	Ibarra Vargas	Británica
347	Natalia	Pérez Vega	Española
348	Paola	Navarro Vargas	Española
349	Patricia	Ortiz Flores	Italiana
350	Fernanda	Aguilar Rojas	Mexicana
351	Iván	Fuentes Mendoza	Colombiana
352	Carlos	Cruz Medina	Uruguaya
353	Rosa	Ramos Ruiz	Chilena
354	Rosa	Cruz Gutiérrez	Chilena
355	María	Salazar Vargas	Española
356	Tomás	Hernández Sánchez	Francesa
357	Hugo	Sánchez Gómez	Italiana
358	Tomás	Hernández Ríos	Británica
359	Gabriela	Gómez Guzmán	Mexicana
360	Tomás	Vargas Díaz	Argentina
361	Hugo	Castro Martínez	Española
362	Roberto	Díaz Ríos	Peruana
363	Sergio	Gutiérrez Torres	Británica
364	Elena	Ramírez Ibarra	Británica
365	Diego	Domínguez Soto	Chilena
366	Andrés	López Medina	Italiana
367	Raúl	Vargas López	Argentina
368	Fernanda	Martínez Ibarra	Chilena
369	Sofía	Ruiz Martínez	Chilena
370	Ricardo	Aguilar Gómez	Argentina
371	Alejandro	Medina Salazar	Francesa
372	Valeria	Silva Cruz	Italiana
373	Rosa	López Reyes	Chilena
374	Roberto	Ríos Silva	Italiana
375	Hugo	Flores Ortiz	Cubana
376	Hugo	Flores Soto	Venezolana
377	Adriana	Martínez Vega	Argentina
378	Sergio	Soto Jiménez	Uruguaya
379	Tomás	Sánchez Ruiz	Francesa
380	Gabriela	Ramírez Guzmán	Estadounidense
381	Mariana	Flores Domínguez	Colombiana
382	José	Soto Ruiz	Alemana
383	Paola	Guzmán Soto	Francesa
384	Carlos	Soto López	Colombiana
385	Laura	Ramos González	Chilena
386	Óscar	Campos Luna	Peruana
387	Pablo	Pérez Campos	Peruana
388	Laura	Campos Luna	Chilena
389	Alejandro	Mora Ibarra	Argentina
390	Adriana	Fuentes Cortés	Alemana
391	Julia	Morales Sánchez	Francesa
392	Laura	Flores Guzmán	Estadounidense
393	Miguel	Aguilar Reyes	Italiana
394	Andrés	Ruiz Navarro	Chilena
395	Roberto	González Hernández	Argentina
396	Andrés	Ruiz Vega	Argentina
397	Mariana	Castro Reyes	Venezolana
398	Mariana	Fuentes Ortiz	Española
399	Rosa	Martínez Rojas	Estadounidense
400	Alejandro	Ramírez Mora	Alemana
401	Sergio	Herrera Ramírez	Española
402	María	Sánchez Pérez	Francesa
403	Rosa	Salazar Mora	Cubana
404	Ana	Reyes Pérez	Uruguaya
405	Hugo	Medina Medina	Italiana
406	Fernando	Soto Navarro	Estadounidense
407	Ricardo	Hernández Sánchez	Estadounidense
408	María	Luna Pérez	Mexicana
409	Tomás	Navarro Gómez	Brasileña
410	Carlos	Campos Luna	Brasileña
411	Diego	Ruiz Ríos	Mexicana
412	José	Jiménez Soto	Italiana
413	Fernando	Ríos González	Alemana
414	Andrés	Jiménez Ruiz	Peruana
415	Roberto	Ramos Vargas	Brasileña
416	Iván	Ibarra Torres	Española
417	Fernando	Campos Soto	Española
418	Natalia	López Guzmán	Alemana
419	Diego	Medina Martínez	Peruana
420	Emilio	Castro Aguilar	Francesa
421	Natalia	Castro Flores	Uruguaya
422	Iván	Torres Gutiérrez	Italiana
423	Ana	Morales Hernández	Británica
424	Carmen	Ríos Ibarra	Británica
425	Iván	Mora Morales	Uruguaya
426	Laura	Fuentes Cortés	Británica
427	Verónica	Luna Vargas	Italiana
428	Lucía	Jiménez Rojas	Brasileña
429	Óscar	Silva Ramos	Cubana
430	Mariana	González Medina	Colombiana
431	Patricia	Gómez Domínguez	Mexicana
432	Alejandro	Mora Torres	Peruana
433	Luis	Silva Aguilar	Uruguaya
434	Fernanda	Soto Domínguez	Uruguaya
435	Camila	Flores Ortiz	Francesa
436	Luis	Ibarra Ortiz	Francesa
437	Adriana	Ibarra Ortiz	Británica
438	Héctor	Ramírez Ramos	Británica
439	Diego	Reyes Gómez	Argentina
440	Carmen	Guzmán Vargas	Uruguaya
441	María	Morales Campos	Francesa
442	Hugo	Mora Salazar	Italiana
443	Iván	Salazar Torres	Mexicana
444	Diego	Mora Reyes	Venezolana
445	Óscar	Castro Vargas	Estadounidense
446	Fernando	González Ramírez	Colombiana
447	Camila	Ríos Flores	Francesa
448	Óscar	Ortiz Martínez	Argentina
449	José	Ramos Rojas	Alemana
450	Lucía	Martínez Navarro	Mexicana
451	Carmen	Vargas Aguilar	Estadounidense
452	Ana	Aguilar Ortiz	Chilena
453	Carmen	Vargas Torres	Colombiana
454	Miguel	Rojas Vega	Venezolana
455	Iván	Cortés Hernández	Chilena
456	Andrés	Flores Ríos	Uruguaya
457	Héctor	Ríos Hernández	Estadounidense
458	Verónica	Cruz Ramírez	Británica
459	Daniela	Díaz Navarro	Brasileña
460	Elena	Torres Flores	Chilena
461	Mariana	Rojas Ramos	Alemana
462	Verónica	López Jiménez	Chilena
463	Roberto	Torres Flores	Francesa
464	Carmen	Ramírez Silva	Mexicana
465	Ana	Salazar Jiménez	Argentina
466	Laura	Ríos Cortés	Alemana
467	Carlos	Mendoza Ramos	Chilena
468	Rosa	Mora Flores	Peruana
469	Adriana	Fuentes Salazar	Colombiana
470	Fernando	Fuentes Navarro	Venezolana
471	Sergio	Jiménez González	Francesa
472	Fernando	Castro Ramos	Italiana
473	Camila	Vargas López	Británica
474	Sergio	Mora Martínez	Venezolana
475	Lucía	Guzmán Cruz	Francesa
476	María	Pérez Torres	Colombiana
477	Julia	Ibarra Gómez	Alemana
478	Carlos	Mendoza Medina	Brasileña
479	Diego	Soto Jiménez	Cubana
480	Ana	Aguilar Salazar	Cubana
481	Carlos	Flores Ramos	Cubana
482	Tomás	Navarro Ríos	Argentina
483	Rosa	Gutiérrez Castro	Uruguaya
484	José	Guzmán Cruz	Argentina
485	Alejandro	Vargas Sánchez	Española
486	Paola	Guzmán Silva	Brasileña
487	Paola	Aguilar Sánchez	Británica
488	Carlos	Luna González	Peruana
489	Camila	González Cortés	Cubana
490	Elena	Pérez Castro	Colombiana
491	Iván	Silva Herrera	Cubana
492	Alejandro	Martínez Navarro	Venezolana
493	Pablo	Morales Ortiz	Estadounidense
494	Sergio	Ibarra López	Peruana
495	Sofía	Luna Medina	Española
496	Pablo	Cruz Reyes	Brasileña
497	Carmen	Gómez Torres	Uruguaya
498	Fernanda	Ríos Ibarra	Estadounidense
499	Alejandro	Flores Vega	Alemana
500	Tomás	Vargas Guzmán	Uruguaya
501	Fernanda	Aguilar Mora	Argentina
502	Pablo	Navarro Herrera	Uruguaya
503	Diego	Ibarra Ortiz	Brasileña
504	Laura	Vega Campos	Británica
505	Emilio	Cortés Morales	Brasileña
506	Daniela	Cortés Gómez	Italiana
507	Laura	Silva Mendoza	Brasileña
508	Andrés	Ramírez Sánchez	Estadounidense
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
7	Literatura - Sección 1
8	Ciencia Ficción - Sección 1
9	Historia - Sección 1
10	Política - Sección 1
11	Computación - Sección 1
12	Psicología - Sección 1
13	Divulgación Científica - Sección 1
14	Matemáticas - Sección 1
15	Física - Sección 1
16	Química - Sección 1
17	Biología - Sección 1
18	Filosofía - Sección 1
19	Economía - Sección 1
20	Derecho - Sección 1
21	Arte - Sección 1
22	Música - Sección 1
23	Cocina - Sección 1
24	Viajes - Sección 1
25	Poesía - Sección 1
26	Teatro - Sección 1
27	Medicina - Sección 1
28	Ingeniería - Sección 1
29	Educación - Sección 1
30	Novela Policiaca - Sección 1
31	Cuento - Sección 1
32	Literatura - Sección 2
33	Ciencia Ficción - Sección 2
34	Historia - Sección 2
35	Política - Sección 2
36	Computación - Sección 2
37	Psicología - Sección 2
38	Divulgación Científica - Sección 2
39	Matemáticas - Sección 2
40	Física - Sección 2
41	Química - Sección 2
42	Biología - Sección 2
43	Filosofía - Sección 2
44	Economía - Sección 2
45	Derecho - Sección 2
46	Arte - Sección 2
47	Música - Sección 2
48	Cocina - Sección 2
49	Viajes - Sección 2
50	Poesía - Sección 2
51	Teatro - Sección 2
52	Medicina - Sección 2
53	Ingeniería - Sección 2
54	Educación - Sección 2
55	Novela Policiaca - Sección 2
56	Cuento - Sección 2
57	Literatura - Sección 3
58	Ciencia Ficción - Sección 3
59	Historia - Sección 3
60	Política - Sección 3
61	Computación - Sección 3
62	Psicología - Sección 3
63	Divulgación Científica - Sección 3
64	Matemáticas - Sección 3
65	Física - Sección 3
66	Química - Sección 3
67	Biología - Sección 3
68	Filosofía - Sección 3
69	Economía - Sección 3
70	Derecho - Sección 3
71	Arte - Sección 3
72	Música - Sección 3
73	Cocina - Sección 3
74	Viajes - Sección 3
75	Poesía - Sección 3
76	Teatro - Sección 3
77	Medicina - Sección 3
78	Ingeniería - Sección 3
79	Educación - Sección 3
80	Novela Policiaca - Sección 3
81	Cuento - Sección 3
82	Literatura - Sección 4
83	Ciencia Ficción - Sección 4
84	Historia - Sección 4
85	Política - Sección 4
86	Computación - Sección 4
87	Psicología - Sección 4
88	Divulgación Científica - Sección 4
89	Matemáticas - Sección 4
90	Física - Sección 4
91	Química - Sección 4
92	Biología - Sección 4
93	Filosofía - Sección 4
94	Economía - Sección 4
95	Derecho - Sección 4
96	Arte - Sección 4
97	Música - Sección 4
98	Cocina - Sección 4
99	Viajes - Sección 4
100	Poesía - Sección 4
101	Teatro - Sección 4
102	Medicina - Sección 4
103	Ingeniería - Sección 4
104	Educación - Sección 4
105	Novela Policiaca - Sección 4
106	Cuento - Sección 4
107	Literatura - Sección 5
108	Ciencia Ficción - Sección 5
109	Historia - Sección 5
110	Política - Sección 5
111	Computación - Sección 5
112	Psicología - Sección 5
113	Divulgación Científica - Sección 5
114	Matemáticas - Sección 5
115	Física - Sección 5
116	Química - Sección 5
117	Biología - Sección 5
118	Filosofía - Sección 5
119	Economía - Sección 5
120	Derecho - Sección 5
121	Arte - Sección 5
122	Música - Sección 5
123	Cocina - Sección 5
124	Viajes - Sección 5
125	Poesía - Sección 5
126	Teatro - Sección 5
127	Medicina - Sección 5
128	Ingeniería - Sección 5
129	Educación - Sección 5
130	Novela Policiaca - Sección 5
131	Cuento - Sección 5
132	Literatura - Sección 6
133	Ciencia Ficción - Sección 6
134	Historia - Sección 6
135	Política - Sección 6
136	Computación - Sección 6
137	Psicología - Sección 6
138	Divulgación Científica - Sección 6
139	Matemáticas - Sección 6
140	Física - Sección 6
141	Química - Sección 6
142	Biología - Sección 6
143	Filosofía - Sección 6
144	Economía - Sección 6
145	Derecho - Sección 6
146	Arte - Sección 6
147	Música - Sección 6
148	Cocina - Sección 6
149	Viajes - Sección 6
150	Poesía - Sección 6
151	Teatro - Sección 6
152	Medicina - Sección 6
153	Ingeniería - Sección 6
154	Educación - Sección 6
155	Novela Policiaca - Sección 6
156	Cuento - Sección 6
157	Literatura - Sección 7
158	Ciencia Ficción - Sección 7
159	Historia - Sección 7
160	Política - Sección 7
161	Computación - Sección 7
162	Psicología - Sección 7
163	Divulgación Científica - Sección 7
164	Matemáticas - Sección 7
165	Física - Sección 7
166	Química - Sección 7
167	Biología - Sección 7
168	Filosofía - Sección 7
169	Economía - Sección 7
170	Derecho - Sección 7
171	Arte - Sección 7
172	Música - Sección 7
173	Cocina - Sección 7
174	Viajes - Sección 7
175	Poesía - Sección 7
176	Teatro - Sección 7
177	Medicina - Sección 7
178	Ingeniería - Sección 7
179	Educación - Sección 7
180	Novela Policiaca - Sección 7
181	Cuento - Sección 7
182	Literatura - Sección 8
183	Ciencia Ficción - Sección 8
184	Historia - Sección 8
185	Política - Sección 8
186	Computación - Sección 8
187	Psicología - Sección 8
188	Divulgación Científica - Sección 8
189	Matemáticas - Sección 8
190	Física - Sección 8
191	Química - Sección 8
192	Biología - Sección 8
193	Filosofía - Sección 8
194	Economía - Sección 8
195	Derecho - Sección 8
196	Arte - Sección 8
197	Música - Sección 8
198	Cocina - Sección 8
199	Viajes - Sección 8
200	Poesía - Sección 8
201	Teatro - Sección 8
202	Medicina - Sección 8
203	Ingeniería - Sección 8
204	Educación - Sección 8
205	Novela Policiaca - Sección 8
206	Cuento - Sección 8
207	Literatura - Sección 9
208	Ciencia Ficción - Sección 9
209	Historia - Sección 9
210	Política - Sección 9
211	Computación - Sección 9
212	Psicología - Sección 9
213	Divulgación Científica - Sección 9
214	Matemáticas - Sección 9
215	Física - Sección 9
216	Química - Sección 9
217	Biología - Sección 9
218	Filosofía - Sección 9
219	Economía - Sección 9
220	Derecho - Sección 9
221	Arte - Sección 9
222	Música - Sección 9
223	Cocina - Sección 9
224	Viajes - Sección 9
225	Poesía - Sección 9
226	Teatro - Sección 9
227	Medicina - Sección 9
228	Ingeniería - Sección 9
229	Educación - Sección 9
230	Novela Policiaca - Sección 9
231	Cuento - Sección 9
232	Literatura - Sección 10
233	Ciencia Ficción - Sección 10
234	Historia - Sección 10
235	Política - Sección 10
236	Computación - Sección 10
237	Psicología - Sección 10
238	Divulgación Científica - Sección 10
239	Matemáticas - Sección 10
240	Física - Sección 10
241	Química - Sección 10
242	Biología - Sección 10
243	Filosofía - Sección 10
244	Economía - Sección 10
245	Derecho - Sección 10
246	Arte - Sección 10
247	Música - Sección 10
248	Cocina - Sección 10
249	Viajes - Sección 10
250	Poesía - Sección 10
251	Teatro - Sección 10
252	Medicina - Sección 10
253	Ingeniería - Sección 10
254	Educación - Sección 10
255	Novela Policiaca - Sección 10
256	Cuento - Sección 10
257	Literatura - Sección 11
258	Ciencia Ficción - Sección 11
259	Historia - Sección 11
260	Política - Sección 11
261	Computación - Sección 11
262	Psicología - Sección 11
263	Divulgación Científica - Sección 11
264	Matemáticas - Sección 11
265	Física - Sección 11
266	Química - Sección 11
267	Biología - Sección 11
268	Filosofía - Sección 11
269	Economía - Sección 11
270	Derecho - Sección 11
271	Arte - Sección 11
272	Música - Sección 11
273	Cocina - Sección 11
274	Viajes - Sección 11
275	Poesía - Sección 11
276	Teatro - Sección 11
277	Medicina - Sección 11
278	Ingeniería - Sección 11
279	Educación - Sección 11
280	Novela Policiaca - Sección 11
281	Cuento - Sección 11
282	Literatura - Sección 12
283	Ciencia Ficción - Sección 12
284	Historia - Sección 12
285	Política - Sección 12
286	Computación - Sección 12
287	Psicología - Sección 12
288	Divulgación Científica - Sección 12
289	Matemáticas - Sección 12
290	Física - Sección 12
291	Química - Sección 12
292	Biología - Sección 12
293	Filosofía - Sección 12
294	Economía - Sección 12
295	Derecho - Sección 12
296	Arte - Sección 12
297	Música - Sección 12
298	Cocina - Sección 12
299	Viajes - Sección 12
300	Poesía - Sección 12
301	Teatro - Sección 12
302	Medicina - Sección 12
303	Ingeniería - Sección 12
304	Educación - Sección 12
305	Novela Policiaca - Sección 12
306	Cuento - Sección 12
307	Literatura - Sección 13
308	Ciencia Ficción - Sección 13
309	Historia - Sección 13
310	Política - Sección 13
311	Computación - Sección 13
312	Psicología - Sección 13
313	Divulgación Científica - Sección 13
314	Matemáticas - Sección 13
315	Física - Sección 13
316	Química - Sección 13
317	Biología - Sección 13
318	Filosofía - Sección 13
319	Economía - Sección 13
320	Derecho - Sección 13
321	Arte - Sección 13
322	Música - Sección 13
323	Cocina - Sección 13
324	Viajes - Sección 13
325	Poesía - Sección 13
326	Teatro - Sección 13
327	Medicina - Sección 13
328	Ingeniería - Sección 13
329	Educación - Sección 13
330	Novela Policiaca - Sección 13
331	Cuento - Sección 13
332	Literatura - Sección 14
333	Ciencia Ficción - Sección 14
334	Historia - Sección 14
335	Política - Sección 14
336	Computación - Sección 14
337	Psicología - Sección 14
338	Divulgación Científica - Sección 14
339	Matemáticas - Sección 14
340	Física - Sección 14
341	Química - Sección 14
342	Biología - Sección 14
343	Filosofía - Sección 14
344	Economía - Sección 14
345	Derecho - Sección 14
346	Arte - Sección 14
347	Música - Sección 14
348	Cocina - Sección 14
349	Viajes - Sección 14
350	Poesía - Sección 14
351	Teatro - Sección 14
352	Medicina - Sección 14
353	Ingeniería - Sección 14
354	Educación - Sección 14
355	Novela Policiaca - Sección 14
356	Cuento - Sección 14
357	Literatura - Sección 15
358	Ciencia Ficción - Sección 15
359	Historia - Sección 15
360	Política - Sección 15
361	Computación - Sección 15
362	Psicología - Sección 15
363	Divulgación Científica - Sección 15
364	Matemáticas - Sección 15
365	Física - Sección 15
366	Química - Sección 15
367	Biología - Sección 15
368	Filosofía - Sección 15
369	Economía - Sección 15
370	Derecho - Sección 15
371	Arte - Sección 15
372	Música - Sección 15
373	Cocina - Sección 15
374	Viajes - Sección 15
375	Poesía - Sección 15
376	Teatro - Sección 15
377	Medicina - Sección 15
378	Ingeniería - Sección 15
379	Educación - Sección 15
380	Novela Policiaca - Sección 15
381	Cuento - Sección 15
382	Literatura - Sección 16
383	Ciencia Ficción - Sección 16
384	Historia - Sección 16
385	Política - Sección 16
386	Computación - Sección 16
387	Psicología - Sección 16
388	Divulgación Científica - Sección 16
389	Matemáticas - Sección 16
390	Física - Sección 16
391	Química - Sección 16
392	Biología - Sección 16
393	Filosofía - Sección 16
394	Economía - Sección 16
395	Derecho - Sección 16
396	Arte - Sección 16
397	Música - Sección 16
398	Cocina - Sección 16
399	Viajes - Sección 16
400	Poesía - Sección 16
401	Teatro - Sección 16
402	Medicina - Sección 16
403	Ingeniería - Sección 16
404	Educación - Sección 16
405	Novela Policiaca - Sección 16
406	Cuento - Sección 16
407	Literatura - Sección 17
408	Ciencia Ficción - Sección 17
409	Historia - Sección 17
410	Política - Sección 17
411	Computación - Sección 17
412	Psicología - Sección 17
413	Divulgación Científica - Sección 17
414	Matemáticas - Sección 17
415	Física - Sección 17
416	Química - Sección 17
417	Biología - Sección 17
418	Filosofía - Sección 17
419	Economía - Sección 17
420	Derecho - Sección 17
421	Arte - Sección 17
422	Música - Sección 17
423	Cocina - Sección 17
424	Viajes - Sección 17
425	Poesía - Sección 17
426	Teatro - Sección 17
427	Medicina - Sección 17
428	Ingeniería - Sección 17
429	Educación - Sección 17
430	Novela Policiaca - Sección 17
431	Cuento - Sección 17
432	Literatura - Sección 18
433	Ciencia Ficción - Sección 18
434	Historia - Sección 18
435	Política - Sección 18
436	Computación - Sección 18
437	Psicología - Sección 18
438	Divulgación Científica - Sección 18
439	Matemáticas - Sección 18
440	Física - Sección 18
441	Química - Sección 18
442	Biología - Sección 18
443	Filosofía - Sección 18
444	Economía - Sección 18
445	Derecho - Sección 18
446	Arte - Sección 18
447	Música - Sección 18
448	Cocina - Sección 18
449	Viajes - Sección 18
450	Poesía - Sección 18
451	Teatro - Sección 18
452	Medicina - Sección 18
453	Ingeniería - Sección 18
454	Educación - Sección 18
455	Novela Policiaca - Sección 18
456	Cuento - Sección 18
457	Literatura - Sección 19
458	Ciencia Ficción - Sección 19
459	Historia - Sección 19
460	Política - Sección 19
461	Computación - Sección 19
462	Psicología - Sección 19
463	Divulgación Científica - Sección 19
464	Matemáticas - Sección 19
465	Física - Sección 19
466	Química - Sección 19
467	Biología - Sección 19
468	Filosofía - Sección 19
469	Economía - Sección 19
470	Derecho - Sección 19
471	Arte - Sección 19
472	Música - Sección 19
473	Cocina - Sección 19
474	Viajes - Sección 19
475	Poesía - Sección 19
476	Teatro - Sección 19
477	Medicina - Sección 19
478	Ingeniería - Sección 19
479	Educación - Sección 19
480	Novela Policiaca - Sección 19
481	Cuento - Sección 19
482	Literatura - Sección 20
483	Ciencia Ficción - Sección 20
484	Historia - Sección 20
485	Política - Sección 20
486	Computación - Sección 20
487	Psicología - Sección 20
488	Divulgación Científica - Sección 20
489	Matemáticas - Sección 20
490	Física - Sección 20
491	Química - Sección 20
492	Biología - Sección 20
493	Filosofía - Sección 20
494	Economía - Sección 20
495	Derecho - Sección 20
496	Arte - Sección 20
497	Música - Sección 20
498	Cocina - Sección 20
499	Viajes - Sección 20
500	Poesía - Sección 20
501	Teatro - Sección 20
502	Medicina - Sección 20
503	Ingeniería - Sección 20
504	Educación - Sección 20
505	Novela Policiaca - Sección 20
506	Cuento - Sección 20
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
9	Daniela	Aguilar	Activo	2024-12-26	88
10	Tomás	Morales	Activo	2025-04-28	395
11	Sofía	Cruz	Activo	2025-10-03	137
12	Tomás	Domínguez	Activo	2025-04-03	428
15	Verónica	Gutiérrez	Activo	2024-06-13	219
16	Julia	Cortés	Activo	2025-07-30	334
17	Sergio	Silva	Activo	2025-06-16	200
18	Andrés	Ibarra	Activo	2024-12-17	173
19	Roberto	Gómez	Activo	2024-05-21	283
20	Verónica	Salazar	Activo	2024-06-09	198
21	Pablo	Castro	Activo	2024-07-26	326
22	Héctor	Ramírez	Activo	2024-07-03	130
23	Pablo	Sánchez	Activo	2025-05-20	393
24	Sofía	Ríos	Activo	2024-05-23	195
25	Carlos	Fuentes	Activo	2024-05-11	38
26	Tomás	Guzmán	Activo	2024-08-13	381
27	Mariana	Salazar	Activo	2025-10-27	441
28	Roberto	Martínez	Activo	2025-01-18	123
29	Carlos	Salazar	Activo	2025-09-22	303
34	María	Gómez	Activo	2025-05-24	460
35	Óscar	Guzmán	Activo	2024-12-06	285
36	Ricardo	Ruiz	Activo	2024-05-16	83
38	Gabriela	Pérez	Activo	2024-12-24	328
40	Patricia	Guzmán	Activo	2024-07-24	387
42	Mariana	Guzmán	Activo	2025-10-14	145
44	Alejandro	Gómez	Activo	2024-11-21	245
45	Ana	Guzmán	Activo	2025-08-03	20
46	Laura	Castro	Activo	2025-08-01	138
47	Roberto	Fuentes	Activo	2024-08-16	282
48	Patricia	Sánchez	Activo	2024-07-21	76
49	Emilio	Medina	Activo	2024-07-26	385
50	Carmen	Ortiz	Activo	2024-07-16	385
51	Pablo	Rojas	Activo	2024-12-19	328
52	Hugo	Gómez	Activo	2025-03-13	135
53	Elena	Mora	Activo	2024-03-24	308
54	Natalia	Gómez	Activo	2025-10-01	259
55	Adriana	Gutiérrez	Activo	2024-10-17	21
56	Patricia	Díaz	Activo	2024-04-12	439
57	Héctor	Mora	Activo	2025-05-31	228
58	Óscar	Ramírez	Activo	2024-08-05	9
60	Daniela	Sánchez	Activo	2025-01-09	467
61	Diego	Ibarra	Activo	2024-10-08	245
62	Sergio	Herrera	Activo	2024-11-04	318
63	Alejandro	Ibarra	Activo	2024-12-10	153
64	Tomás	Morales	Activo	2025-10-26	317
65	Emilio	Castro	Activo	2025-06-19	155
66	Luis	Ramírez	Activo	2024-05-23	271
68	Carmen	Vargas	Activo	2025-10-03	65
69	Héctor	Sánchez	Activo	2025-09-17	86
70	Elena	Reyes	Activo	2024-10-02	110
71	Tomás	Flores	Activo	2025-01-19	72
72	Emilio	Mendoza	Activo	2024-06-15	401
73	Héctor	Ríos	Activo	2024-07-20	189
74	Hugo	Ruiz	Activo	2025-10-12	430
75	Emilio	López	Activo	2024-07-17	160
76	Paola	Guzmán	Activo	2025-03-07	98
77	Ana	Rojas	Activo	2024-09-08	351
78	Fernando	Ibarra	Activo	2024-03-23	356
79	Carmen	Flores	Activo	2025-08-06	85
80	Rosa	Sánchez	Activo	2024-04-17	414
81	Fernanda	Salazar	Activo	2025-01-25	2
82	Carlos	Ramos	Activo	2025-02-25	147
83	Roberto	Flores	Activo	2024-07-10	48
84	Pablo	Reyes	Activo	2025-03-21	201
85	Daniela	Castro	Activo	2025-02-06	425
86	Raúl	Hernández	Activo	2024-04-24	240
87	Raúl	Martínez	Activo	2025-02-05	143
88	Paola	Luna	Activo	2024-09-02	362
90	Julia	Ramos	Activo	2024-08-16	190
91	Óscar	Torres	Activo	2024-08-12	217
92	Diego	Aguilar	Activo	2025-06-02	24
93	Raúl	Ortiz	Activo	2025-09-26	407
94	Julia	Vega	Activo	2024-10-17	268
95	Ana	Hernández	Activo	2024-06-21	101
96	Julia	Ruiz	Activo	2025-04-02	152
97	Adriana	Campos	Activo	2024-10-23	411
98	Héctor	Díaz	Activo	2025-09-30	181
99	Ricardo	Herrera	Activo	2024-08-09	269
100	Fernando	Aguilar	Activo	2025-01-10	330
101	Daniela	Navarro	Activo	2024-04-21	324
102	Lucía	Herrera	Activo	2025-07-14	132
103	Ana	Navarro	Activo	2024-05-06	297
104	Luis	Martínez	Activo	2024-03-14	29
105	Hugo	Gómez	Activo	2025-09-11	206
106	Carlos	Domínguez	Activo	2025-06-30	458
107	Daniela	Silva	Activo	2024-03-12	100
108	Natalia	Cruz	Activo	2025-02-11	57
109	Andrés	Rojas	Activo	2025-05-05	20
110	Diego	Díaz	Activo	2025-04-24	427
112	Luis	Ortiz	Activo	2025-01-22	112
113	Pablo	Aguilar	Activo	2025-10-07	478
114	Julia	Torres	Activo	2024-07-13	299
115	Lucía	Aguilar	Activo	2024-09-30	401
117	Patricia	Ortiz	Activo	2024-09-19	273
118	Ana	Silva	Activo	2025-09-05	292
121	Jorge	Medina	Activo	2025-03-10	180
122	Daniela	Ibarra	Activo	2025-04-06	13
123	Raúl	Campos	Activo	2025-02-23	76
124	Rosa	Mora	Activo	2025-08-13	166
125	Patricia	Mora	Activo	2024-11-06	378
126	Patricia	Ibarra	Activo	2024-06-20	233
127	Elena	Flores	Activo	2024-07-01	429
128	Verónica	Mendoza	Activo	2025-10-11	372
129	Camila	Torres	Activo	2025-02-23	75
130	Tomás	Aguilar	Activo	2025-07-09	297
131	Gabriela	Campos	Activo	2025-07-20	428
132	Diego	Reyes	Activo	2024-04-07	157
133	María	Navarro	Activo	2025-08-12	65
134	Fernando	Torres	Activo	2024-06-29	456
135	Patricia	Ruiz	Activo	2024-07-12	393
136	Alejandro	Cortés	Activo	2025-04-12	424
137	Luis	Flores	Activo	2024-11-15	105
138	José	Rojas	Activo	2025-09-26	271
139	Fernanda	Gutiérrez	Activo	2025-07-06	236
140	José	Sánchez	Activo	2025-03-01	226
141	Patricia	Reyes	Activo	2025-07-14	460
142	Sergio	Soto	Activo	2024-06-22	167
143	Emilio	Flores	Activo	2024-06-19	307
144	Patricia	Torres	Activo	2024-10-17	483
146	Andrés	Vargas	Activo	2025-10-31	67
147	Sergio	Ortiz	Activo	2025-08-30	318
149	Camila	Pérez	Activo	2025-01-25	99
150	Mariana	Fuentes	Activo	2025-02-11	252
151	Diego	Pérez	Activo	2025-04-18	40
152	Diego	Fuentes	Activo	2024-09-07	27
153	Daniela	Castro	Activo	2025-10-09	11
154	Gabriela	Rojas	Activo	2025-02-01	345
155	Patricia	Fuentes	Activo	2025-05-13	468
156	Gabriela	Jiménez	Activo	2024-08-06	419
157	Emilio	Cortés	Activo	2025-01-06	295
159	Óscar	Guzmán	Activo	2024-12-25	161
160	Alejandro	Gutiérrez	Activo	2024-06-08	349
161	Pablo	Silva	Activo	2025-09-21	26
162	Roberto	Cortés	Activo	2024-10-25	11
164	Jorge	Flores	Activo	2025-06-04	189
166	Laura	Ramos	Activo	2025-09-15	473
168	Tomás	Jiménez	Activo	2024-06-15	266
169	Alejandro	Cruz	Activo	2024-12-03	398
170	Natalia	Jiménez	Activo	2025-09-27	406
171	Camila	Flores	Activo	2025-09-16	307
172	Rosa	Vega	Activo	2025-01-16	315
173	Alejandro	Campos	Activo	2024-03-18	66
174	Andrés	Ortiz	Activo	2024-03-18	255
175	Pablo	Sánchez	Activo	2025-01-06	25
176	José	Aguilar	Activo	2025-08-05	387
177	Adriana	Ortiz	Activo	2024-04-30	489
178	Julia	Reyes	Activo	2025-08-12	387
179	Julia	Cortés	Activo	2025-02-05	179
180	Roberto	Jiménez	Activo	2025-06-23	212
181	Adriana	Silva	Activo	2025-06-02	493
182	Lucía	Torres	Activo	2025-03-27	200
183	Elena	Ramírez	Activo	2025-10-01	322
184	Jorge	Reyes	Activo	2024-12-09	203
185	Natalia	Soto	Activo	2024-08-24	107
186	Verónica	Vega	Activo	2024-12-11	499
187	Natalia	Ruiz	Activo	2025-08-20	364
188	Pablo	Medina	Activo	2024-11-18	285
190	Ana	Ruiz	Activo	2024-03-16	430
191	María	Cruz	Activo	2024-03-23	232
192	Mariana	Fuentes	Activo	2025-06-22	471
193	Iván	Mora	Activo	2025-06-11	380
194	Tomás	Vega	Activo	2024-09-03	438
195	Fernando	Martínez	Activo	2024-10-20	30
196	Verónica	Cortés	Activo	2024-11-25	305
197	Tomás	Cortés	Activo	2024-03-27	286
198	Daniela	Campos	Activo	2024-10-09	411
199	Fernando	Guzmán	Activo	2025-03-30	178
201	Fernando	Ortiz	Activo	2024-05-13	202
202	Elena	Flores	Activo	2024-12-25	15
203	Fernando	Rojas	Activo	2024-06-15	102
204	Sergio	Pérez	Activo	2025-02-22	489
205	Mariana	Campos	Activo	2025-04-26	210
206	Iván	Mendoza	Activo	2025-02-06	42
207	Luis	Cruz	Activo	2025-08-31	461
209	Patricia	Guzmán	Activo	2025-05-01	181
210	Iván	González	Activo	2025-02-12	353
211	Valeria	Cortés	Activo	2024-09-27	281
212	Hugo	Vega	Activo	2025-04-05	481
213	Paola	Jiménez	Activo	2024-04-22	184
214	Fernanda	Salazar	Activo	2025-06-29	150
215	Tomás	Cortés	Activo	2025-11-01	53
216	Pablo	Herrera	Activo	2025-09-02	313
217	Elena	Navarro	Activo	2024-04-23	322
219	Diego	Vega	Activo	2025-07-02	152
221	María	Hernández	Activo	2024-09-06	151
222	Gabriela	Guzmán	Activo	2025-08-06	187
223	Emilio	Soto	Activo	2025-06-25	374
224	Elena	Ibarra	Activo	2024-11-27	134
225	Elena	Cruz	Activo	2025-08-31	494
227	Sofía	López	Activo	2025-05-02	397
228	Adriana	Campos	Activo	2024-11-28	113
231	Laura	Mendoza	Activo	2025-07-11	410
232	Julia	Salazar	Activo	2025-08-12	101
233	Luis	Aguilar	Activo	2024-08-16	442
234	Hugo	Sánchez	Activo	2025-03-19	391
235	Fernanda	Pérez	Activo	2024-11-27	31
236	Jorge	Salazar	Activo	2025-03-24	354
237	Valeria	Herrera	Activo	2025-08-18	256
238	Sofía	Ramírez	Activo	2025-04-12	75
241	Valeria	Luna	Activo	2024-11-27	167
242	Ricardo	Díaz	Activo	2024-08-15	469
244	Carlos	Ruiz	Activo	2024-10-01	329
245	Valeria	Gómez	Activo	2024-07-10	299
246	Rosa	Reyes	Activo	2024-10-11	473
247	José	Herrera	Activo	2024-10-17	303
248	Sofía	Campos	Activo	2024-05-16	499
250	Andrés	Guzmán	Activo	2025-01-01	170
251	Carmen	Medina	Activo	2024-12-27	489
253	Elena	Domínguez	Activo	2025-05-07	366
254	Adriana	Ruiz	Activo	2024-09-10	248
256	Carmen	Domínguez	Activo	2025-09-17	393
257	Sofía	Gómez	Activo	2024-07-26	11
258	Andrés	Mendoza	Activo	2024-07-14	225
259	Andrés	Mendoza	Activo	2024-07-11	306
261	Verónica	Ibarra	Activo	2025-07-24	104
262	Verónica	Navarro	Activo	2025-02-14	90
263	Héctor	Medina	Activo	2024-06-12	199
264	Tomás	Silva	Activo	2024-11-15	190
265	Diego	Ibarra	Activo	2025-09-07	413
268	Carmen	Domínguez	Activo	2025-09-30	425
269	Roberto	Luna	Activo	2025-06-26	268
270	Pablo	Torres	Activo	2025-01-11	310
272	Raúl	Fuentes	Activo	2025-01-03	87
273	Sofía	Castro	Activo	2025-07-03	409
274	Héctor	Campos	Activo	2024-03-15	155
276	Ana	Pérez	Activo	2024-03-21	50
279	Miguel	Martínez	Activo	2025-03-20	112
280	Raúl	Flores	Activo	2025-08-01	62
281	Carmen	Castro	Activo	2024-03-18	235
282	Carlos	Campos	Activo	2025-09-21	375
283	Natalia	Morales	Activo	2025-08-02	166
284	Carlos	Ruiz	Activo	2024-08-15	217
286	Mariana	Vega	Activo	2024-10-28	28
287	Sergio	Hernández	Activo	2025-04-08	105
288	Fernando	Mora	Activo	2024-09-27	77
289	Roberto	Salazar	Activo	2025-02-01	127
290	Alejandro	Cortés	Activo	2024-10-22	473
291	Luis	Ramírez	Activo	2025-09-09	217
292	Sergio	Ortiz	Activo	2024-07-31	262
293	Ana	Sánchez	Activo	2025-05-03	320
294	Camila	Silva	Activo	2024-07-14	423
295	José	Flores	Activo	2025-07-29	155
296	Gabriela	Silva	Activo	2024-10-03	344
297	Mariana	Morales	Activo	2025-02-04	424
298	Gabriela	Morales	Activo	2024-05-26	170
299	Fernanda	Mendoza	Activo	2025-05-24	376
300	Camila	Cruz	Activo	2024-08-22	171
301	Laura	Rojas	Activo	2025-04-18	427
302	Tomás	González	Activo	2024-07-13	232
303	Verónica	Navarro	Activo	2024-05-02	58
304	Lucía	Hernández	Activo	2024-07-14	35
305	María	Mora	Activo	2025-09-03	232
307	Camila	Vega	Activo	2024-12-12	147
308	Héctor	Medina	Activo	2025-05-24	384
310	Jorge	Mendoza	Activo	2025-02-11	41
312	Ricardo	Cruz	Activo	2024-08-19	411
313	Patricia	Cruz	Activo	2024-11-12	203
314	Emilio	Aguilar	Activo	2024-10-17	140
315	Roberto	Castro	Activo	2025-01-02	340
316	Daniela	Reyes	Activo	2025-10-03	83
317	Pablo	Reyes	Activo	2024-06-04	219
318	Óscar	Ibarra	Activo	2024-06-27	241
319	José	Vargas	Activo	2024-11-24	129
321	Elena	Campos	Activo	2024-10-17	265
322	Daniela	Pérez	Activo	2024-12-07	501
323	Sergio	Fuentes	Activo	2024-09-26	423
325	Paola	Castro	Activo	2024-10-18	299
326	Raúl	Hernández	Activo	2025-02-06	427
327	Fernando	Guzmán	Activo	2024-10-11	36
328	Laura	Luna	Activo	2024-12-16	502
329	María	Gómez	Activo	2024-11-14	85
330	Roberto	Torres	Activo	2025-02-08	82
331	Elena	Aguilar	Activo	2025-01-13	63
332	Óscar	Gómez	Activo	2025-10-15	172
334	Fernando	Vega	Activo	2024-09-28	19
336	Óscar	Navarro	Activo	2025-01-17	345
337	Alejandro	Luna	Activo	2025-07-15	446
338	María	Herrera	Activo	2024-05-23	320
339	Fernanda	Fuentes	Activo	2024-07-09	482
340	Héctor	Morales	Activo	2024-08-06	245
341	Lucía	Ibarra	Activo	2024-04-19	8
342	Ana	Jiménez	Activo	2024-06-28	407
343	Andrés	Aguilar	Activo	2025-06-17	45
344	Andrés	Gutiérrez	Activo	2024-07-09	202
345	Alejandro	Reyes	Activo	2024-06-14	79
346	Natalia	Ortiz	Activo	2024-06-20	71
347	Paola	Medina	Activo	2024-09-19	218
348	María	Jiménez	Activo	2025-08-11	7
349	Andrés	González	Activo	2025-07-13	39
350	Paola	Salazar	Activo	2025-05-29	462
351	Fernanda	Pérez	Activo	2024-09-10	261
353	Sergio	Gutiérrez	Activo	2025-09-06	367
354	Diego	Reyes	Activo	2025-04-20	238
355	Roberto	González	Activo	2025-01-08	360
356	Natalia	Morales	Activo	2024-09-12	51
357	Elena	Ortiz	Activo	2024-11-22	287
358	Elena	Campos	Activo	2025-10-13	406
359	Julia	Ramírez	Activo	2024-08-16	353
361	Rosa	Gómez	Activo	2024-04-08	446
362	Hugo	Sánchez	Activo	2025-06-15	376
363	Elena	Ramírez	Activo	2024-05-04	417
364	Jorge	Castro	Activo	2024-06-28	481
365	Rosa	Medina	Activo	2025-10-06	217
366	Rosa	Ramírez	Activo	2025-03-11	216
367	Carlos	Rojas	Activo	2024-03-27	306
368	Fernanda	Navarro	Activo	2024-05-09	127
369	Carlos	Salazar	Activo	2024-10-12	432
370	Luis	Guzmán	Activo	2024-06-04	202
372	María	Mora	Activo	2025-06-12	409
373	Sofía	Morales	Activo	2024-12-31	493
374	Sergio	Ramírez	Activo	2024-08-25	89
375	Lucía	González	Activo	2025-04-09	490
376	Carmen	Fuentes	Activo	2024-11-14	457
377	Adriana	Díaz	Activo	2025-05-22	472
378	Ana	Hernández	Activo	2024-09-13	341
380	Paola	Reyes	Activo	2024-04-05	288
381	Héctor	Medina	Activo	2025-10-11	169
382	Diego	Soto	Activo	2024-07-27	445
383	Paola	Martínez	Activo	2024-09-10	310
384	Adriana	Luna	Activo	2024-09-10	235
385	Julia	Gómez	Activo	2025-07-31	488
386	Camila	Rojas	Activo	2024-10-16	307
387	Luis	Cruz	Activo	2025-04-11	414
388	Óscar	Flores	Activo	2025-03-10	137
389	Verónica	Mendoza	Activo	2025-08-25	148
390	Gabriela	Vega	Activo	2024-12-17	42
391	Paola	Hernández	Activo	2025-05-29	447
392	Patricia	Cortés	Activo	2025-01-05	502
393	Valeria	González	Activo	2024-05-20	447
394	Patricia	Luna	Activo	2025-09-04	472
395	Alejandro	Domínguez	Activo	2025-06-28	62
396	Fernanda	Flores	Activo	2025-10-31	319
397	Natalia	Hernández	Activo	2025-05-29	423
398	Camila	Medina	Activo	2024-06-24	280
399	Iván	Ramos	Activo	2025-06-03	247
400	Elena	González	Activo	2024-11-16	175
401	Iván	Silva	Activo	2024-11-03	411
403	Ricardo	Ramírez	Activo	2024-07-25	457
404	Lucía	Sánchez	Activo	2024-05-03	27
405	Jorge	Reyes	Activo	2024-09-06	428
406	Andrés	Flores	Activo	2025-07-02	295
407	Miguel	Fuentes	Activo	2024-07-29	491
409	José	Jiménez	Activo	2024-03-16	178
411	Valeria	Flores	Activo	2025-05-19	80
413	Rosa	Pérez	Activo	2025-07-15	19
414	Patricia	Pérez	Activo	2024-06-10	351
415	Sergio	Torres	Activo	2024-10-23	287
416	Alejandro	Ibarra	Activo	2025-03-09	435
417	Elena	Domínguez	Activo	2024-05-10	337
418	Daniela	Gómez	Activo	2024-04-24	139
419	Carlos	Vega	Activo	2024-10-11	434
420	Sofía	Sánchez	Activo	2025-07-18	238
421	Iván	Navarro	Activo	2025-04-01	76
423	Sofía	Martínez	Activo	2024-11-29	106
424	Verónica	Luna	Activo	2025-10-20	364
425	Emilio	Gutiérrez	Activo	2024-03-25	489
426	Héctor	Guzmán	Activo	2025-02-21	191
427	Ana	Mendoza	Activo	2024-08-20	366
428	Mariana	Reyes	Activo	2025-04-20	121
429	Mariana	Ramos	Activo	2024-07-27	400
430	Mariana	Gutiérrez	Activo	2024-03-23	275
431	Hugo	Gómez	Activo	2024-07-18	98
432	Luis	Herrera	Activo	2025-07-29	342
433	Fernando	Castro	Activo	2025-09-25	449
434	Diego	Aguilar	Activo	2025-07-15	17
435	Sergio	Luna	Activo	2025-05-21	344
436	Jorge	Torres	Activo	2024-09-06	440
437	Sofía	Sánchez	Activo	2025-02-11	401
438	María	Rojas	Activo	2024-05-04	246
439	Gabriela	Ramos	Activo	2025-01-20	52
440	Elena	Aguilar	Activo	2024-11-23	191
441	Mariana	Gutiérrez	Activo	2024-09-03	494
442	Raúl	Torres	Activo	2024-05-31	330
443	Emilio	Vega	Activo	2025-07-02	456
444	Natalia	Rojas	Activo	2024-03-13	80
445	Tomás	Pérez	Activo	2024-12-11	59
446	Laura	Aguilar	Activo	2024-10-05	68
447	Sergio	Sánchez	Activo	2025-04-12	485
448	Emilio	López	Activo	2025-05-12	333
449	Emilio	Gutiérrez	Activo	2024-09-08	127
451	Julia	Morales	Activo	2024-11-16	346
452	José	Domínguez	Activo	2024-12-18	179
454	Gabriela	Mora	Activo	2024-09-06	489
455	Iván	Cortés	Activo	2024-10-13	99
457	Luis	Castro	Activo	2025-08-28	393
458	Roberto	Cortés	Activo	2024-09-10	216
459	Emilio	Díaz	Activo	2024-07-26	288
460	Julia	Hernández	Activo	2024-03-21	298
461	Elena	Martínez	Activo	2024-04-09	487
462	Iván	Pérez	Activo	2025-09-20	28
464	Sofía	López	Activo	2025-02-20	225
465	Iván	Gutiérrez	Activo	2025-05-23	20
466	Roberto	Ramos	Activo	2024-09-29	364
467	Patricia	Soto	Activo	2024-08-05	249
468	Elena	Castro	Activo	2024-07-30	145
469	Natalia	Pérez	Activo	2025-05-09	486
470	Gabriela	Navarro	Activo	2024-06-23	166
471	Andrés	Martínez	Activo	2025-06-16	336
472	José	Fuentes	Activo	2024-09-21	420
473	Diego	Gómez	Activo	2025-03-09	186
474	Carmen	López	Activo	2025-10-29	221
475	Alejandro	Castro	Activo	2024-08-14	438
476	Óscar	Pérez	Activo	2024-10-25	115
477	Miguel	Rojas	Activo	2024-08-19	152
478	Andrés	Reyes	Activo	2024-06-06	20
479	Camila	Mora	Activo	2024-03-29	61
480	Julia	González	Activo	2024-10-07	494
481	Jorge	Navarro	Activo	2024-09-30	74
482	María	Ortiz	Activo	2025-02-20	40
484	Camila	Herrera	Activo	2024-04-12	166
485	Jorge	Ruiz	Activo	2025-09-26	334
486	Sergio	López	Activo	2024-09-17	338
487	Hugo	Soto	Activo	2024-08-19	43
489	Miguel	Castro	Activo	2025-02-11	349
491	Raúl	Ruiz	Activo	2024-05-25	53
492	Fernando	Cruz	Activo	2024-07-18	25
493	Mariana	Morales	Activo	2025-07-04	288
494	Ricardo	Vargas	Activo	2024-04-13	279
495	Elena	Hernández	Activo	2025-08-15	239
496	Raúl	Campos	Activo	2025-01-19	282
497	Andrés	Flores	Activo	2025-07-23	394
498	Elena	Guzmán	Activo	2024-04-23	110
499	Carlos	Domínguez	Activo	2025-10-11	258
500	Paola	Morales	Activo	2024-03-23	444
501	Fernanda	Soto	Activo	2024-11-22	372
502	José	Jiménez	Activo	2024-04-02	440
503	Camila	Gómez	Activo	2025-08-15	91
505	Laura	Hernández	Activo	2025-09-15	181
506	Miguel	Silva	Activo	2024-12-30	483
507	Rosa	Salazar	Activo	2024-08-13	150
508	Miguel	Fuentes	Activo	2024-09-27	277
116	Pablo	Vargas	Suspendido	2025-07-06	216
267	Valeria	Mendoza	Suspendido	2024-04-27	499
229	Adriana	Ibarra	Suspendido	2024-04-18	337
67	Carlos	Torres	Suspendido	2024-07-14	215
333	Jorge	Fuentes	Suspendido	2024-03-31	187
402	Tomás	Sánchez	Suspendido	2025-04-15	73
483	Andrés	Ríos	Suspendido	2025-08-10	348
278	Carlos	Rojas	Suspendido	2024-03-16	82
450	María	Guzmán	Suspendido	2025-10-01	245
220	Camila	Morales	Suspendido	2025-07-04	326
39	Fernanda	Torres	Suspendido	2025-01-06	205
163	Mariana	Mora	Suspendido	2025-02-13	387
309	Verónica	Ortiz	Suspendido	2025-04-13	210
89	Valeria	Castro	Suspendido	2025-08-26	297
352	Daniela	Castro	Suspendido	2024-10-13	382
252	Julia	Mendoza	Suspendido	2024-12-02	234
31	Carlos	Vega	Suspendido	2025-05-01	478
285	Andrés	Ruiz	Suspendido	2024-10-04	382
379	Natalia	González	Suspendido	2025-10-27	136
320	José	Castro	Suspendido	2025-09-26	141
504	Laura	Reyes	Suspendido	2024-07-29	479
14	Fernanda	Domínguez	Suspendido	2025-01-11	15
167	Julia	Domínguez	Suspendido	2024-09-12	245
271	Emilio	Morales	Suspendido	2024-10-09	339
158	Óscar	Sánchez	Suspendido	2024-06-23	375
277	Pablo	Campos	Suspendido	2025-01-12	300
408	Laura	Soto	Suspendido	2025-05-13	455
59	Daniela	Mendoza	Suspendido	2024-03-16	71
13	Natalia	Fuentes	Suspendido	2025-01-23	434
111	Luis	Ramos	Suspendido	2024-10-30	122
488	Camila	Luna	Suspendido	2025-09-25	48
243	Fernando	Salazar	Suspendido	2024-11-25	340
311	Natalia	Domínguez	Suspendido	2025-03-11	322
200	Adriana	Martínez	Suspendido	2025-04-29	277
360	Daniela	Reyes	Suspendido	2024-07-15	320
463	Diego	Ortiz	Suspendido	2024-07-03	322
371	Valeria	Guzmán	Suspendido	2025-01-11	149
189	Fernanda	Herrera	Suspendido	2025-05-18	56
490	Carmen	Herrera	Suspendido	2025-02-26	139
239	Sergio	González	Suspendido	2025-05-17	23
335	Adriana	Hernández	Suspendido	2025-06-13	305
410	Héctor	Ibarra	Suspendido	2024-04-04	34
41	Fernanda	Soto	Suspendido	2024-08-29	49
119	Héctor	Mendoza	Suspendido	2024-06-21	269
306	Diego	Cortés	Suspendido	2025-05-01	193
240	Roberto	Ortiz	Suspendido	2024-06-05	102
43	Patricia	Guzmán	Suspendido	2025-03-20	315
32	Diego	Mora	Suspendido	2024-10-02	241
230	Paola	Martínez	Suspendido	2025-09-25	439
275	Luis	Mendoza	Suspendido	2024-08-24	293
260	José	López	Suspendido	2024-08-19	233
120	Rosa	Ortiz	Suspendido	2024-03-25	254
412	Gabriela	Mora	Suspendido	2024-06-26	406
226	Emilio	Ramírez	Suspendido	2024-03-29	482
208	Natalia	Navarro	Suspendido	2024-08-24	52
453	Carlos	Aguilar	Suspendido	2025-03-18	445
218	Andrés	Castro	Suspendido	2025-02-03	217
30	Carlos	Luna	Suspendido	2025-09-03	326
324	Paola	Ortiz	Suspendido	2024-03-25	392
37	Adriana	Martínez	Suspendido	2024-07-25	284
33	Iván	Sánchez	Suspendido	2025-02-20	209
422	Carmen	Castro	Suspendido	2025-11-01	287
266	Tomás	Cruz	Suspendido	2025-09-22	83
249	Elena	Ríos	Suspendido	2025-02-09	309
456	Hugo	Rojas	Suspendido	2024-04-15	40
255	Paola	Díaz	Suspendido	2024-10-24	327
145	Alejandro	Sánchez	Suspendido	2025-04-30	32
148	Camila	Díaz	Suspendido	2025-02-01	318
165	Verónica	Medina	Suspendido	2024-08-25	378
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
12	9	160	2026-04-13	2026-05-11
13	9	11	2026-04-13	\N
14	10	96	2026-04-29	2026-05-24
15	10	376	2026-04-29	2026-05-20
16	11	459	2026-07-29	2026-09-06
17	11	120	2026-07-29	2026-08-21
18	12	387	2026-02-15	2026-03-14
19	12	256	2026-02-15	2026-02-20
20	13	503	2026-09-30	2026-10-25
21	13	440	2026-09-30	\N
22	14	313	2026-02-07	2026-02-25
23	14	496	2026-02-07	\N
24	15	303	2026-09-07	2026-09-29
25	15	89	2026-09-07	2026-09-14
26	16	237	2026-05-12	2026-06-14
27	16	39	2026-05-12	2026-05-22
28	17	103	2026-03-14	2026-04-20
29	17	459	2026-03-14	2026-03-16
30	18	120	2026-06-09	2026-07-21
31	18	503	2026-06-09	\N
32	19	499	2026-03-29	2026-04-10
33	19	54	2026-03-29	\N
34	20	451	2025-12-20	2026-01-31
35	20	510	2025-12-20	2025-12-23
36	21	360	2026-07-24	2026-08-22
37	21	471	2026-07-24	2026-07-28
38	22	372	2025-12-29	2026-02-14
39	22	168	2025-12-29	2026-01-14
40	23	119	2026-10-02	2026-11-05
41	23	418	2026-10-02	\N
42	24	326	2026-03-09	2026-03-23
43	24	138	2026-03-09	\N
44	25	164	2026-09-08	2026-10-16
45	25	40	2026-09-08	2026-09-17
46	26	296	2026-03-25	2026-04-22
47	26	461	2026-03-25	2026-03-28
48	27	383	2026-05-19	2026-06-14
49	27	151	2026-05-19	2026-06-06
50	28	257	2026-06-30	2026-08-04
51	28	262	2026-06-30	\N
52	29	496	2026-09-27	2026-11-03
53	29	153	2026-09-27	\N
54	30	451	2026-05-07	2026-06-21
55	30	439	2026-05-07	2026-05-28
56	31	202	2026-08-29	2026-09-29
57	31	319	2026-08-29	2026-09-09
58	32	273	2026-02-16	2026-03-30
59	32	154	2026-02-16	2026-03-11
60	33	204	2025-12-17	2026-01-11
61	33	187	2025-12-17	\N
62	34	106	2026-03-23	2026-05-03
63	34	404	2026-03-23	\N
64	35	397	2026-07-17	2026-08-21
65	35	201	2026-07-17	2026-07-29
66	36	282	2026-04-08	2026-05-05
67	36	145	2026-04-08	2026-04-13
68	37	67	2026-02-15	2026-02-28
69	37	224	2026-02-15	2026-02-25
70	38	164	2026-02-28	2026-03-18
71	38	314	2026-02-28	\N
72	39	145	2026-01-04	2026-01-21
73	39	311	2026-01-04	\N
74	40	15	2026-06-01	2026-07-11
75	40	360	2026-06-01	2026-06-15
76	41	61	2026-01-23	2026-02-28
77	41	235	2026-01-23	2026-01-30
78	42	342	2026-07-26	2026-08-24
79	42	502	2026-07-26	2026-07-27
80	43	432	2026-04-24	2026-05-19
81	43	124	2026-04-24	\N
82	44	446	2026-09-14	2026-10-18
83	44	99	2026-09-14	\N
84	45	461	2026-05-07	2026-06-13
85	45	79	2026-05-07	2026-05-28
86	46	193	2026-06-23	2026-07-18
87	46	62	2026-06-23	2026-07-07
88	47	476	2025-12-13	2026-01-11
89	47	423	2025-12-13	2025-12-25
90	48	378	2026-04-22	2026-05-13
91	48	32	2026-04-22	\N
92	49	252	2026-01-14	2026-01-28
93	49	206	2026-01-14	\N
94	50	200	2026-08-12	2026-09-17
95	50	321	2026-08-12	2026-08-26
96	51	466	2026-07-27	2026-09-05
97	51	367	2026-07-27	2026-08-10
98	52	425	2026-04-10	2026-05-07
99	52	46	2026-04-10	2026-04-22
100	53	457	2026-04-17	2026-05-23
101	53	34	2026-04-17	\N
102	54	384	2026-09-02	2026-10-12
103	54	33	2026-09-02	\N
104	55	52	2026-10-03	2026-11-07
105	55	42	2026-10-03	2026-10-16
106	56	98	2026-09-17	2026-10-11
107	56	276	2026-09-17	2026-10-01
108	57	123	2025-12-29	2026-01-25
109	57	486	2025-12-29	2026-01-10
110	58	128	2026-07-27	2026-08-27
111	58	415	2026-07-27	\N
112	59	251	2026-02-14	2026-04-04
113	59	415	2026-02-14	\N
114	60	59	2026-06-04	2026-06-30
115	60	508	2026-06-04	2026-06-11
116	61	38	2026-09-10	2026-10-14
117	61	142	2026-09-10	2026-09-23
118	62	239	2026-01-03	2026-02-06
119	62	333	2026-01-03	2026-01-08
120	63	111	2026-07-26	2026-08-25
121	63	141	2026-07-26	\N
122	64	49	2026-09-02	2026-09-22
123	64	486	2026-09-02	\N
124	65	204	2026-07-03	2026-07-22
125	65	377	2026-07-03	2026-07-16
126	66	323	2026-02-25	2026-04-11
127	66	123	2026-02-25	2026-03-13
128	67	266	2026-02-01	2026-02-26
129	67	214	2026-02-01	2026-02-05
130	68	245	2026-02-03	2026-02-22
131	68	297	2026-02-03	\N
132	69	182	2026-06-22	2026-07-14
133	69	400	2026-06-22	\N
134	70	445	2026-03-14	2026-04-17
135	70	499	2026-03-14	2026-03-18
136	71	278	2026-04-17	2026-05-18
137	71	253	2026-04-17	2026-05-04
138	72	52	2025-12-27	2026-02-07
139	72	439	2025-12-27	2026-01-22
140	73	447	2026-02-12	2026-03-13
141	73	250	2026-02-12	\N
142	74	189	2026-05-10	2026-06-03
143	74	16	2026-05-10	\N
144	75	382	2026-03-04	2026-03-30
145	75	202	2026-03-04	2026-03-11
146	76	358	2026-04-19	2026-05-25
147	76	72	2026-04-19	2026-04-25
148	77	199	2026-06-26	2026-07-26
149	77	318	2026-06-26	2026-07-09
150	78	350	2026-07-19	2026-08-23
151	78	318	2026-07-19	\N
152	79	145	2026-04-13	2026-04-27
153	79	218	2026-04-13	\N
154	80	65	2025-12-21	2026-01-12
155	80	369	2025-12-21	2025-12-23
156	81	97	2026-01-14	2026-02-26
157	81	402	2026-01-14	2026-01-21
158	82	141	2026-06-08	2026-06-17
159	82	113	2026-06-08	2026-06-11
160	83	495	2026-08-05	2026-09-11
161	83	117	2026-08-05	\N
162	84	491	2026-06-23	2026-08-06
163	84	284	2026-06-23	\N
164	85	285	2026-06-08	2026-07-02
165	85	58	2026-06-08	2026-06-10
166	86	332	2025-12-31	2026-02-12
167	86	287	2025-12-31	2026-01-08
168	87	15	2026-05-26	2026-06-24
169	87	19	2026-05-26	2026-05-29
170	88	123	2026-03-12	2026-04-02
171	88	330	2026-03-12	\N
172	89	348	2026-06-04	2026-07-04
173	89	185	2026-06-04	\N
174	90	298	2026-02-02	2026-03-05
175	90	110	2026-02-02	2026-02-16
176	91	286	2025-12-26	2026-01-21
177	91	397	2025-12-26	2026-01-02
178	92	156	2026-03-27	2026-04-12
179	92	83	2026-03-27	2026-04-04
180	93	302	2026-05-06	2026-05-26
181	93	320	2026-05-06	\N
182	94	25	2026-07-15	2026-08-07
183	94	353	2026-07-15	\N
184	95	143	2026-10-07	2026-11-09
185	95	239	2026-10-07	2026-10-19
186	96	369	2026-01-09	2026-02-21
187	96	453	2026-01-09	2026-01-31
188	97	400	2026-03-26	2026-04-17
189	97	180	2026-03-26	2026-04-03
190	98	294	2026-04-02	2026-04-19
191	98	286	2026-04-02	\N
192	99	106	2026-05-10	2026-06-15
193	99	179	2026-05-10	\N
194	100	383	2026-04-20	2026-05-08
195	100	108	2026-04-20	2026-05-02
196	101	242	2026-05-10	2026-06-04
197	101	214	2026-05-10	2026-05-21
198	102	506	2026-01-29	2026-02-20
199	102	47	2026-01-29	2026-02-02
200	103	268	2026-09-03	2026-10-01
201	103	61	2026-09-03	\N
202	104	97	2026-04-03	2026-04-27
203	104	90	2026-04-03	\N
204	105	31	2026-06-24	2026-07-22
205	105	186	2026-06-24	2026-06-29
206	106	97	2026-04-07	2026-05-08
207	106	45	2026-04-07	2026-04-15
208	107	494	2026-02-08	2026-03-13
209	107	41	2026-02-08	2026-03-07
210	108	468	2026-05-05	2026-06-07
211	108	370	2026-05-05	\N
212	109	295	2026-02-05	2026-03-14
213	109	23	2026-02-05	\N
214	110	50	2026-01-18	2026-02-26
215	110	431	2026-01-18	2026-02-11
216	111	118	2026-05-17	2026-06-03
217	111	404	2026-05-17	2026-05-18
218	112	337	2026-02-14	2026-03-18
219	112	79	2026-02-14	2026-03-14
220	113	304	2025-12-27	2026-01-26
221	113	147	2025-12-27	\N
222	114	149	2026-08-13	2026-09-21
223	114	273	2026-08-13	\N
224	115	60	2026-04-26	2026-05-23
225	115	115	2026-04-26	2026-05-03
226	116	289	2026-08-02	2026-09-02
227	116	363	2026-08-02	2026-08-13
228	117	235	2026-07-02	2026-08-11
229	117	189	2026-07-02	2026-07-31
230	118	486	2026-03-25	2026-04-30
231	118	243	2026-03-25	\N
232	119	150	2026-09-28	2026-11-03
233	119	427	2026-09-28	\N
234	120	309	2026-02-10	2026-03-14
235	120	284	2026-02-10	2026-03-09
236	121	271	2026-06-13	2026-07-18
237	121	214	2026-06-13	2026-06-24
238	122	328	2026-03-15	2026-04-10
239	122	356	2026-03-15	2026-03-23
240	123	241	2026-09-08	2026-10-12
241	123	426	2026-09-08	\N
242	124	201	2026-04-06	2026-04-16
243	124	464	2026-04-06	\N
244	125	222	2026-03-30	2026-04-13
245	125	59	2026-03-30	2026-04-03
246	126	207	2026-04-26	2026-05-14
247	126	284	2026-04-26	2026-05-05
248	127	153	2026-01-29	2026-02-28
249	127	140	2026-01-29	2026-02-04
250	128	485	2026-02-17	2026-03-24
251	128	305	2026-02-17	\N
252	129	425	2026-07-24	2026-08-13
253	129	371	2026-07-24	\N
254	130	459	2026-09-15	2026-10-23
255	130	427	2026-09-15	2026-10-06
256	131	69	2026-08-30	2026-09-29
257	131	352	2026-08-30	2026-09-12
258	132	463	2026-07-11	2026-08-19
259	132	315	2026-07-11	2026-07-16
260	133	108	2026-06-10	2026-07-10
261	133	94	2026-06-10	\N
262	134	245	2026-04-22	2026-05-23
263	134	156	2026-04-22	\N
264	135	319	2026-08-04	2026-09-06
265	135	360	2026-08-04	2026-08-16
266	136	500	2025-12-14	2026-01-18
267	136	354	2025-12-14	2025-12-27
268	137	97	2026-02-04	2026-02-27
269	137	28	2026-02-04	2026-02-07
270	138	22	2026-08-03	2026-08-30
271	138	414	2026-08-03	\N
272	139	400	2026-06-01	2026-07-03
273	139	109	2026-06-01	\N
274	140	200	2026-07-23	2026-08-21
275	140	334	2026-07-23	2026-07-29
276	141	55	2026-08-19	2026-09-09
277	141	433	2026-08-19	2026-08-26
278	142	414	2026-04-11	2026-05-18
279	142	98	2026-04-11	2026-04-21
280	143	369	2026-04-24	2026-05-27
281	143	65	2026-04-24	\N
282	144	282	2026-10-01	2026-10-24
283	144	317	2026-10-01	\N
284	145	58	2026-02-09	2026-03-04
285	145	174	2026-02-09	2026-02-13
286	146	261	2026-02-24	2026-04-04
287	146	150	2026-02-24	2026-03-15
288	147	198	2026-02-24	2026-03-27
289	147	402	2026-02-24	2026-03-05
290	148	14	2026-01-21	2026-02-13
291	148	351	2026-01-21	\N
292	149	158	2026-01-01	2026-01-15
293	149	136	2026-01-01	\N
294	150	79	2026-04-16	2026-05-22
295	150	496	2026-04-16	2026-05-01
296	151	82	2026-10-03	2026-11-08
297	151	96	2026-10-03	2026-10-20
298	152	298	2026-06-23	2026-07-29
299	152	69	2026-06-23	2026-07-03
300	153	270	2026-04-07	2026-04-28
301	153	498	2026-04-07	\N
302	154	164	2026-04-11	2026-05-05
303	154	339	2026-04-11	\N
304	155	140	2026-03-04	2026-03-17
305	155	73	2026-03-04	2026-03-10
306	156	444	2026-09-16	2026-10-21
307	156	109	2026-09-16	2026-09-18
308	157	441	2026-06-02	2026-06-23
309	157	456	2026-06-02	2026-06-11
310	158	385	2026-09-19	2026-10-11
311	158	42	2026-09-19	\N
312	159	416	2026-03-28	2026-04-08
313	159	423	2026-03-28	\N
314	160	456	2026-05-10	2026-06-26
315	160	135	2026-05-10	2026-05-23
316	161	342	2026-02-25	2026-03-05
317	161	27	2026-02-25	2026-03-01
318	162	339	2026-05-14	2026-06-07
319	162	41	2026-05-14	2026-05-28
320	163	241	2026-03-30	2026-04-30
321	163	48	2026-03-30	\N
322	164	381	2026-04-26	2026-05-10
323	164	177	2026-04-26	\N
324	165	303	2026-08-11	2026-09-12
325	165	356	2026-08-11	2026-08-20
326	166	470	2026-09-08	2026-10-07
327	166	16	2026-09-08	2026-09-22
328	167	94	2026-08-28	2026-10-03
329	167	303	2026-08-28	2026-08-29
330	168	405	2026-06-10	2026-07-10
331	168	290	2026-06-10	\N
332	169	269	2026-09-05	2026-10-06
333	169	77	2026-09-05	\N
334	170	435	2026-05-03	2026-06-10
335	170	404	2026-05-03	2026-05-11
336	171	103	2026-09-27	2026-10-31
337	171	467	2026-09-27	2026-10-08
338	172	40	2026-02-02	2026-03-01
339	172	99	2026-02-02	2026-02-10
340	173	14	2026-05-06	2026-06-09
341	173	51	2026-05-06	\N
342	174	492	2026-08-08	2026-08-27
343	174	461	2026-08-08	\N
344	175	99	2026-01-04	2026-02-07
345	175	239	2026-01-04	2026-01-16
346	176	332	2026-08-15	2026-09-27
347	176	166	2026-08-15	2026-09-01
348	177	346	2026-03-25	2026-04-12
349	177	480	2026-03-25	2026-03-30
350	178	245	2026-03-24	2026-04-24
351	178	323	2026-03-24	\N
352	179	175	2026-01-16	2026-02-01
353	179	208	2026-01-16	\N
354	180	491	2026-01-05	2026-02-04
355	180	105	2026-01-05	2026-01-19
356	181	268	2026-01-06	2026-02-07
357	181	249	2026-01-06	2026-01-19
358	182	485	2026-06-05	2026-07-17
359	182	272	2026-06-05	2026-06-18
360	183	354	2026-01-30	2026-03-09
361	183	239	2026-01-30	\N
362	184	177	2026-04-27	2026-06-13
363	184	229	2026-04-27	\N
364	185	260	2025-12-19	2026-01-08
365	185	131	2025-12-19	2025-12-27
366	186	379	2026-05-19	2026-06-14
367	186	306	2026-05-19	2026-05-24
368	187	50	2026-03-18	2026-03-28
369	187	45	2026-03-18	2026-03-21
370	188	466	2026-06-25	2026-08-04
371	188	264	2026-06-25	\N
372	189	505	2026-01-20	2026-02-10
373	189	24	2026-01-20	\N
374	190	459	2026-03-24	2026-04-20
375	190	259	2026-03-24	2026-03-27
376	191	497	2026-08-09	2026-09-25
377	191	81	2026-08-09	2026-08-14
378	192	204	2026-03-08	2026-04-07
379	192	256	2026-03-08	2026-03-28
380	193	89	2025-12-19	2026-01-06
381	193	151	2025-12-19	\N
382	194	284	2026-08-01	2026-09-07
383	194	365	2026-08-01	\N
384	195	37	2026-09-04	2026-09-28
385	195	415	2026-09-04	2026-09-19
386	196	458	2026-06-05	2026-06-21
387	196	72	2026-06-05	2026-06-10
388	197	428	2026-01-13	2026-02-25
389	197	498	2026-01-13	2026-01-14
390	198	468	2026-09-25	2026-10-23
391	198	119	2026-09-25	\N
392	199	250	2026-08-04	2026-09-17
393	199	238	2026-08-04	\N
394	200	380	2026-01-20	2026-02-21
395	200	243	2026-01-20	2026-02-14
396	201	204	2026-07-30	2026-09-05
397	201	25	2026-07-30	2026-08-04
398	202	33	2026-05-15	2026-05-29
399	202	20	2026-05-15	2026-05-18
400	203	388	2026-03-15	2026-04-14
401	203	285	2026-03-15	\N
402	204	231	2026-02-02	2026-03-15
403	204	424	2026-02-02	\N
404	205	65	2026-07-17	2026-08-22
405	205	323	2026-07-17	2026-08-04
406	206	477	2026-09-30	2026-11-16
407	206	160	2026-09-30	2026-10-16
408	207	121	2026-04-04	2026-04-12
409	207	209	2026-04-04	2026-04-11
410	208	422	2026-06-24	2026-07-12
411	208	457	2026-06-24	\N
412	209	91	2026-01-31	2026-03-09
413	209	435	2026-01-31	\N
414	210	141	2026-02-01	2026-03-16
415	210	363	2026-02-01	2026-02-17
416	211	364	2026-07-14	2026-08-27
417	211	172	2026-07-14	2026-08-02
418	212	225	2025-12-15	2026-02-03
419	212	198	2025-12-15	2026-01-09
420	213	461	2026-02-13	2026-03-04
421	213	203	2026-02-13	\N
422	214	200	2026-04-20	2026-05-20
423	214	324	2026-04-20	\N
424	215	126	2026-08-18	2026-09-11
425	215	273	2026-08-18	2026-08-22
426	216	19	2026-07-12	2026-08-11
427	216	59	2026-07-12	2026-07-19
428	217	110	2026-07-10	2026-08-08
429	217	154	2026-07-10	2026-07-18
430	218	265	2026-04-25	2026-05-29
431	218	104	2026-04-25	\N
432	219	429	2026-06-29	2026-08-05
433	219	150	2026-06-29	\N
434	220	27	2026-03-09	2026-04-04
435	220	405	2026-03-09	2026-03-19
436	221	76	2026-06-24	2026-07-20
437	221	452	2026-06-24	2026-07-02
438	222	134	2026-06-19	2026-07-06
439	222	197	2026-06-19	2026-06-27
440	223	243	2026-06-28	2026-08-01
441	223	315	2026-06-28	\N
442	224	441	2026-09-13	2026-10-15
443	224	417	2026-09-13	\N
444	225	428	2026-05-13	2026-06-05
445	225	419	2026-05-13	2026-05-19
446	226	86	2026-01-28	2026-03-02
447	226	342	2026-01-28	2026-02-24
448	227	482	2026-08-29	2026-09-30
449	227	400	2026-08-29	2026-09-03
450	228	401	2026-07-11	2026-07-23
451	228	82	2026-07-11	\N
452	229	233	2026-07-06	2026-08-13
453	229	330	2026-07-06	\N
454	230	302	2025-12-22	2026-01-30
455	230	246	2025-12-22	2025-12-29
456	231	384	2025-12-22	2026-01-17
457	231	100	2025-12-22	2025-12-31
458	232	288	2026-07-06	2026-08-09
459	232	367	2026-07-06	2026-07-27
460	233	136	2026-04-17	2026-05-02
461	233	410	2026-04-17	\N
462	234	110	2026-08-26	2026-09-09
463	234	21	2026-08-26	\N
464	235	114	2026-08-10	2026-09-15
465	235	62	2026-08-10	2026-08-11
466	236	357	2026-02-10	2026-03-05
467	236	454	2026-02-10	2026-02-16
468	237	151	2026-09-03	2026-10-05
469	237	375	2026-09-03	2026-09-25
470	238	463	2026-08-28	2026-09-16
471	238	473	2026-08-28	\N
472	239	108	2026-08-22	2026-10-08
473	239	272	2026-08-22	\N
474	240	475	2026-05-05	2026-06-10
475	240	27	2026-05-05	2026-05-16
476	241	163	2026-04-25	2026-05-16
477	241	89	2026-04-25	2026-04-29
478	242	321	2026-07-30	2026-08-18
479	242	166	2026-07-30	2026-08-05
480	243	377	2026-07-14	2026-08-07
481	243	34	2026-07-14	\N
482	244	120	2025-12-26	2026-02-03
483	244	475	2025-12-26	\N
484	245	208	2026-02-13	2026-03-21
485	245	389	2026-02-13	2026-02-18
486	246	397	2025-12-23	2026-01-12
487	246	440	2025-12-23	2026-01-02
488	247	287	2026-06-15	2026-07-25
489	247	360	2026-06-15	2026-07-03
490	248	351	2026-01-12	2026-02-03
491	248	323	2026-01-12	\N
492	249	40	2026-08-14	2026-09-11
493	249	78	2026-08-14	\N
494	250	312	2025-12-21	2026-02-01
495	250	18	2025-12-21	2026-01-02
496	251	361	2026-06-01	2026-07-05
497	251	261	2026-06-01	2026-06-03
498	252	85	2026-01-20	2026-02-20
499	252	191	2026-01-20	2026-02-03
500	253	296	2026-04-08	2026-05-04
501	253	378	2026-04-08	\N
502	254	509	2026-09-26	2026-10-24
503	254	472	2026-09-26	\N
504	255	346	2026-05-11	2026-06-16
505	255	68	2026-05-11	2026-05-17
506	256	348	2026-03-03	2026-04-03
507	256	165	2026-03-03	2026-03-12
508	257	218	2026-05-18	2026-07-01
509	257	71	2026-05-18	2026-06-04
510	258	71	2026-01-28	2026-02-16
511	258	232	2026-01-28	\N
512	259	366	2026-01-28	2026-02-22
513	259	439	2026-01-28	\N
514	260	492	2026-01-31	2026-02-23
515	260	209	2026-01-31	2026-02-03
516	261	402	2026-07-25	2026-08-19
517	261	255	2026-07-25	2026-08-14
518	262	150	2026-02-16	2026-03-15
519	262	58	2026-02-16	2026-02-28
520	263	235	2026-07-24	2026-09-06
521	263	271	2026-07-24	\N
522	264	386	2026-06-26	2026-07-27
523	264	269	2026-06-26	\N
524	265	145	2026-06-10	2026-07-19
525	265	263	2026-06-10	2026-06-29
526	266	47	2026-08-26	2026-09-27
527	266	336	2026-08-26	2026-09-14
528	267	379	2026-03-29	2026-05-06
529	267	319	2026-03-29	2026-04-05
530	268	207	2026-09-30	2026-11-04
531	268	371	2026-09-30	\N
532	269	271	2026-05-12	2026-06-18
533	269	125	2026-05-12	\N
534	270	425	2026-03-14	2026-04-19
535	270	223	2026-03-14	2026-03-15
536	271	195	2026-02-24	2026-03-23
537	271	338	2026-02-24	2026-03-01
538	272	433	2026-02-17	2026-03-09
539	272	276	2026-02-17	2026-02-25
540	273	500	2026-09-15	2026-10-04
541	273	198	2026-09-15	\N
542	274	398	2026-07-08	2026-08-07
543	274	412	2026-07-08	\N
544	275	243	2026-07-08	2026-07-31
545	275	435	2026-07-08	2026-07-21
546	276	425	2026-08-16	2026-09-21
547	276	453	2026-08-16	2026-09-03
548	277	199	2026-04-07	2026-05-03
549	277	446	2026-04-07	2026-04-19
550	278	63	2026-01-22	2026-02-15
551	278	195	2026-01-22	\N
552	279	46	2026-07-25	2026-08-30
553	279	213	2026-07-25	\N
554	280	184	2026-09-24	2026-10-30
555	280	393	2026-09-24	2026-10-06
556	281	19	2026-08-15	2026-09-17
557	281	131	2026-08-15	2026-08-21
558	282	308	2026-07-14	2026-09-01
559	282	240	2026-07-14	2026-07-21
560	283	421	2026-03-15	2026-05-04
561	283	110	2026-03-15	\N
562	284	54	2026-03-17	2026-04-17
563	284	111	2026-03-17	\N
564	285	439	2026-04-15	2026-05-18
565	285	497	2026-04-15	2026-05-03
566	286	57	2026-07-25	2026-08-25
567	286	181	2026-07-25	2026-08-12
568	287	202	2026-07-21	2026-08-16
569	287	314	2026-07-21	2026-08-03
570	288	71	2026-08-24	2026-09-21
571	288	373	2026-08-24	\N
572	289	157	2025-12-24	2026-01-12
573	289	33	2025-12-24	\N
574	290	46	2026-05-15	2026-06-03
575	290	441	2026-05-15	2026-05-16
576	291	78	2026-06-01	2026-07-08
577	291	261	2026-06-01	2026-06-18
578	292	167	2026-08-24	2026-09-28
579	292	44	2026-08-24	2026-09-12
580	293	31	2025-12-19	2026-01-11
581	293	258	2025-12-19	\N
582	294	99	2026-09-22	2026-10-09
583	294	503	2026-09-22	\N
584	295	319	2026-09-23	2026-10-22
585	295	19	2026-09-23	2026-10-04
586	296	163	2026-01-23	2026-02-25
587	296	102	2026-01-23	2026-02-11
588	297	184	2025-12-18	2026-01-20
589	297	193	2025-12-18	2025-12-22
590	298	128	2026-09-06	2026-09-26
591	298	87	2026-09-06	\N
592	299	121	2026-03-25	2026-04-17
593	299	382	2026-03-25	\N
594	300	41	2026-03-20	2026-04-09
595	300	350	2026-03-20	2026-03-27
596	301	200	2026-01-18	2026-02-16
597	301	170	2026-01-18	2026-01-25
598	302	121	2026-07-08	2026-08-05
599	302	448	2026-07-08	2026-07-18
600	303	372	2026-05-13	2026-06-15
601	303	186	2026-05-13	\N
602	304	245	2026-10-01	2026-11-09
603	304	197	2026-10-01	\N
604	305	182	2026-03-09	2026-03-31
605	305	34	2026-03-09	2026-03-16
606	306	444	2026-07-23	2026-08-18
607	306	440	2026-07-23	2026-08-17
608	307	397	2026-08-16	2026-09-19
609	307	302	2026-08-16	2026-08-24
610	308	287	2026-07-17	2026-08-13
611	308	467	2026-07-17	\N
612	309	187	2026-06-01	2026-07-02
613	309	361	2026-06-01	\N
614	310	271	2026-02-18	2026-03-23
615	310	105	2026-02-18	2026-03-01
616	311	163	2026-08-20	2026-09-19
617	311	223	2026-08-20	2026-09-01
618	312	263	2026-08-01	2026-08-16
619	312	182	2026-08-01	2026-08-11
620	313	331	2026-02-27	2026-03-12
621	313	232	2026-02-27	\N
622	314	94	2025-12-15	2026-01-21
623	314	308	2025-12-15	\N
624	315	223	2026-09-10	2026-10-13
625	315	57	2026-09-10	2026-09-17
626	316	76	2026-05-24	2026-07-03
627	316	155	2026-05-24	2026-05-25
628	317	335	2026-08-11	2026-09-08
629	317	110	2026-08-11	2026-08-25
630	318	465	2026-09-03	2026-09-26
631	318	134	2026-09-03	\N
632	319	110	2026-06-28	2026-07-18
633	319	446	2026-06-28	\N
634	320	102	2026-04-10	2026-05-12
635	320	107	2026-04-10	2026-05-04
636	321	497	2026-06-09	2026-07-06
637	321	107	2026-06-09	2026-06-16
638	322	337	2026-03-30	2026-04-23
639	322	369	2026-03-30	2026-04-06
640	323	178	2026-02-08	2026-03-13
641	323	64	2026-02-08	\N
642	324	388	2026-03-07	2026-04-25
643	324	402	2026-03-07	\N
644	325	399	2026-03-20	2026-04-10
645	325	472	2026-03-20	2026-04-02
646	326	79	2026-09-28	2026-10-12
647	326	71	2026-09-28	2026-09-29
648	327	324	2026-06-24	2026-07-20
649	327	29	2026-06-24	2026-06-30
650	328	259	2026-09-29	2026-10-17
651	328	195	2026-09-29	\N
652	329	194	2026-04-22	2026-05-23
653	329	474	2026-04-22	\N
654	330	416	2025-12-23	2026-01-26
655	330	45	2025-12-23	2025-12-26
656	331	175	2026-02-16	2026-03-27
657	331	99	2026-02-16	2026-03-04
658	332	42	2026-05-03	2026-06-06
659	332	430	2026-05-03	2026-05-25
660	333	336	2026-03-18	2026-05-04
661	333	435	2026-03-18	\N
662	334	353	2026-07-11	2026-08-10
663	334	41	2026-07-11	\N
664	335	489	2026-09-18	2026-10-19
665	335	432	2026-09-18	2026-09-27
666	336	266	2026-04-13	2026-05-17
667	336	324	2026-04-13	2026-04-23
668	337	230	2026-06-16	2026-07-30
669	337	119	2026-06-16	2026-07-08
670	338	25	2026-06-22	2026-08-07
671	338	333	2026-06-22	\N
672	339	35	2026-04-05	2026-05-14
673	339	275	2026-04-05	\N
674	340	509	2026-03-30	2026-05-05
675	340	129	2026-03-30	2026-04-09
676	341	165	2026-01-07	2026-02-12
677	341	187	2026-01-07	2026-01-11
678	342	196	2026-01-21	2026-02-05
679	342	293	2026-01-21	2026-01-27
680	343	117	2026-02-15	2026-03-16
681	343	292	2026-02-15	\N
682	344	499	2026-09-24	2026-10-15
683	344	248	2026-09-24	\N
684	345	404	2026-03-25	2026-05-11
685	345	414	2026-03-25	2026-04-16
686	346	414	2026-02-06	2026-02-24
687	346	127	2026-02-06	2026-02-13
688	347	16	2026-03-29	2026-04-14
689	347	161	2026-03-29	2026-04-02
690	348	443	2026-03-12	2026-04-11
691	348	287	2026-03-12	\N
692	349	286	2026-01-05	2026-01-20
693	349	130	2026-01-05	\N
694	350	151	2026-05-02	2026-05-30
695	350	389	2026-05-02	2026-05-08
696	351	332	2026-06-22	2026-07-20
697	351	255	2026-06-22	2026-07-01
698	352	510	2026-02-26	2026-04-02
699	352	49	2026-02-26	2026-03-14
700	353	262	2026-03-02	2026-04-13
701	353	202	2026-03-02	\N
702	354	154	2026-05-31	2026-07-06
703	354	424	2026-05-31	\N
704	355	272	2026-08-29	2026-09-28
705	355	240	2026-08-29	2026-09-04
706	356	55	2026-04-29	2026-06-04
707	356	28	2026-04-29	2026-05-17
708	357	267	2026-07-03	2026-08-15
709	357	395	2026-07-03	2026-07-09
710	358	257	2026-09-01	2026-09-12
711	358	351	2026-09-01	\N
712	359	21	2025-12-12	2026-01-18
713	359	164	2025-12-12	\N
714	360	288	2026-03-03	2026-03-31
715	360	145	2026-03-03	2026-03-10
716	361	479	2026-01-11	2026-02-14
717	361	85	2026-01-11	2026-01-27
718	362	79	2026-09-04	2026-10-08
719	362	17	2026-09-04	2026-09-12
720	363	343	2026-03-02	2026-04-06
721	363	63	2026-03-02	\N
722	364	294	2026-09-09	2026-09-18
723	364	237	2026-09-09	\N
724	365	46	2026-03-31	2026-05-11
725	365	131	2026-03-31	2026-04-12
726	366	55	2026-05-09	2026-06-06
727	366	432	2026-05-09	2026-05-28
728	367	16	2026-03-30	2026-04-17
729	367	124	2026-03-30	2026-04-02
730	368	120	2026-08-02	2026-09-05
731	368	391	2026-08-02	\N
732	369	77	2026-04-30	2026-05-20
733	369	308	2026-04-30	\N
734	370	445	2026-04-20	2026-05-15
735	370	57	2026-04-20	2026-05-11
736	371	361	2026-04-24	2026-05-18
737	371	498	2026-04-24	2026-04-29
738	372	267	2026-03-01	2026-03-31
739	372	508	2026-03-01	2026-03-21
740	373	183	2026-05-10	2026-06-03
741	373	417	2026-05-10	\N
742	374	216	2026-06-14	2026-07-06
743	374	18	2026-06-14	\N
744	375	288	2026-05-15	2026-06-22
745	375	343	2026-05-15	2026-06-07
746	376	412	2026-05-08	2026-06-04
747	376	423	2026-05-08	2026-05-13
748	377	270	2026-01-19	2026-02-13
749	377	443	2026-01-19	2026-01-27
750	378	293	2026-08-20	2026-09-29
751	378	468	2026-08-20	\N
752	379	337	2026-07-11	2026-08-19
753	379	217	2026-07-11	\N
754	380	129	2026-06-10	2026-07-07
755	380	408	2026-06-10	2026-06-17
756	381	498	2025-12-22	2026-02-02
757	381	337	2025-12-22	2026-01-13
758	382	434	2026-05-09	2026-06-08
759	382	430	2026-05-09	2026-05-21
760	383	352	2026-04-01	2026-05-01
761	383	465	2026-04-01	\N
762	384	76	2026-06-30	2026-08-10
763	384	191	2026-06-30	\N
764	385	76	2026-05-11	2026-06-15
765	385	438	2026-05-11	2026-06-05
766	386	107	2026-09-03	2026-10-01
767	386	420	2026-09-03	2026-09-13
768	387	454	2026-10-07	2026-11-17
769	387	328	2026-10-07	2026-10-09
770	388	191	2026-01-13	2026-02-17
771	388	447	2026-01-13	\N
772	389	403	2026-05-16	2026-06-14
773	389	420	2026-05-16	\N
774	390	232	2026-07-10	2026-08-16
775	390	329	2026-07-10	2026-07-31
776	391	496	2026-01-18	2026-03-02
777	391	293	2026-01-18	2026-02-10
778	392	396	2026-07-29	2026-08-24
779	392	93	2026-07-29	2026-07-30
780	393	456	2026-06-17	2026-07-25
781	393	436	2026-06-17	\N
782	394	39	2026-01-26	2026-02-19
783	394	142	2026-01-26	\N
784	395	158	2026-01-14	2026-02-23
785	395	334	2026-01-14	2026-02-07
786	396	142	2026-02-17	2026-03-27
787	396	12	2026-02-17	2026-02-24
788	397	28	2026-04-19	2026-05-12
789	397	80	2026-04-19	2026-04-28
790	398	43	2026-02-04	2026-03-03
791	398	425	2026-02-04	\N
792	399	374	2026-06-29	2026-07-15
793	399	283	2026-06-29	\N
794	400	80	2026-03-21	2026-04-14
795	400	351	2026-03-21	2026-04-02
796	401	91	2026-03-13	2026-03-28
797	401	301	2026-03-13	2026-03-14
798	402	247	2026-07-07	2026-08-09
799	402	183	2026-07-07	2026-07-22
800	403	269	2026-01-26	2026-02-21
801	403	23	2026-01-26	\N
802	404	309	2026-04-29	2026-05-27
803	404	240	2026-04-29	\N
804	405	387	2026-09-01	2026-09-26
805	405	74	2026-09-01	2026-09-02
806	406	398	2026-05-21	2026-07-06
807	406	477	2026-05-21	2026-05-31
808	407	264	2026-02-28	2026-03-24
809	407	221	2026-02-28	2026-03-04
810	408	322	2026-02-27	2026-04-03
811	408	421	2026-02-27	\N
812	409	57	2025-12-30	2026-02-08
813	409	349	2025-12-30	\N
814	410	105	2026-01-29	2026-02-25
815	410	158	2026-01-29	2026-02-05
816	411	411	2026-01-30	2026-02-18
817	411	82	2026-01-30	2026-02-10
818	412	503	2026-02-04	2026-02-24
819	412	92	2026-02-04	2026-02-12
820	413	155	2026-01-15	2026-02-03
821	413	202	2026-01-15	\N
822	414	507	2026-04-07	2026-05-04
823	414	20	2026-04-07	\N
824	415	64	2026-09-07	2026-10-12
825	415	227	2026-09-07	2026-09-10
826	416	97	2026-06-17	2026-07-21
827	416	143	2026-06-17	2026-06-25
828	417	491	2026-07-24	2026-08-20
829	417	322	2026-07-24	2026-07-30
830	418	225	2025-12-16	2025-12-28
831	418	11	2025-12-16	\N
832	419	126	2026-09-27	2026-11-01
833	419	378	2026-09-27	\N
834	420	112	2026-09-22	2026-10-19
835	420	197	2026-09-22	2026-09-25
836	421	223	2026-01-20	2026-02-24
837	421	457	2026-01-20	2026-02-14
838	422	404	2026-03-10	2026-03-31
839	422	252	2026-03-10	2026-03-16
840	423	287	2026-06-22	2026-07-31
841	423	486	2026-06-22	\N
842	424	294	2026-08-25	2026-09-22
843	424	383	2026-08-25	\N
844	425	230	2026-04-05	2026-05-01
845	425	54	2026-04-05	2026-04-12
846	426	397	2026-02-03	2026-03-11
847	426	287	2026-02-03	2026-02-10
848	427	86	2026-10-06	2026-11-13
849	427	308	2026-10-06	2026-10-22
850	428	102	2026-02-07	2026-03-09
851	428	318	2026-02-07	\N
852	429	48	2026-07-22	2026-08-09
853	429	15	2026-07-22	\N
854	430	18	2026-06-10	2026-06-26
855	430	274	2026-06-10	2026-06-13
856	431	449	2026-09-03	2026-10-04
857	431	80	2026-09-03	2026-09-26
858	432	122	2026-07-25	2026-08-10
859	432	179	2026-07-25	2026-07-27
860	433	470	2026-01-12	2026-02-12
861	433	206	2026-01-12	\N
862	434	408	2026-08-08	2026-09-10
863	434	437	2026-08-08	\N
864	435	472	2026-03-03	2026-04-21
865	435	406	2026-03-03	2026-03-10
866	436	233	2026-03-24	2026-04-15
867	436	476	2026-03-24	2026-03-25
868	437	266	2026-05-17	2026-05-29
869	437	43	2026-05-17	2026-05-27
870	438	407	2026-02-12	2026-03-12
871	438	448	2026-02-12	\N
872	439	315	2026-09-07	2026-09-26
873	439	145	2026-09-07	\N
874	440	215	2026-04-21	2026-05-13
875	440	359	2026-04-21	2026-05-01
876	441	458	2026-03-29	2026-05-07
877	441	157	2026-03-29	2026-04-12
878	442	188	2026-04-12	2026-05-07
879	442	128	2026-04-12	2026-05-03
880	443	275	2026-05-15	2026-06-08
881	443	314	2026-05-15	\N
882	444	216	2026-06-06	2026-06-22
883	444	285	2026-06-06	\N
884	445	111	2026-01-21	2026-02-28
885	445	285	2026-01-21	2026-02-12
886	446	484	2026-05-12	2026-06-24
887	446	98	2026-05-12	2026-05-19
888	447	263	2026-02-20	2026-03-22
889	447	194	2026-02-20	2026-02-25
890	448	245	2026-07-07	2026-08-01
891	448	31	2026-07-07	\N
892	449	474	2026-03-29	2026-05-09
893	449	75	2026-03-29	\N
894	450	482	2026-08-24	2026-09-20
895	450	459	2026-08-24	2026-09-01
896	451	251	2026-02-14	2026-03-06
897	451	497	2026-02-14	2026-02-21
898	452	357	2026-08-12	2026-09-03
899	452	435	2026-08-12	2026-08-18
900	453	232	2026-10-07	2026-10-23
901	453	216	2026-10-07	\N
902	454	385	2026-06-30	2026-07-26
903	454	454	2026-06-30	\N
904	455	215	2026-05-11	2026-06-20
905	455	179	2026-05-11	2026-05-21
906	456	500	2026-08-30	2026-10-02
907	456	461	2026-08-30	2026-09-03
908	457	466	2025-12-15	2026-01-22
909	457	88	2025-12-15	2025-12-21
910	458	109	2026-05-02	2026-06-02
911	458	83	2026-05-02	\N
912	459	76	2026-07-26	2026-09-03
913	459	142	2026-07-26	\N
914	460	506	2026-08-30	2026-10-13
915	460	318	2026-08-30	2026-09-07
916	461	369	2026-03-24	2026-04-19
917	461	148	2026-03-24	2026-03-29
918	462	91	2026-08-07	2026-09-10
919	462	72	2026-08-07	2026-08-10
920	463	477	2026-04-17	2026-05-30
921	463	358	2026-04-17	\N
922	464	150	2026-04-25	2026-06-04
923	464	101	2026-04-25	\N
924	465	177	2026-05-27	2026-07-12
925	465	167	2026-05-27	2026-06-04
926	466	355	2026-01-16	2026-02-22
927	466	232	2026-01-16	2026-01-22
928	467	96	2026-08-03	2026-08-24
929	467	164	2026-08-03	2026-08-04
930	468	134	2025-12-13	2026-01-15
931	468	212	2025-12-13	\N
932	469	277	2026-09-09	2026-10-07
933	469	462	2026-09-09	\N
934	470	334	2026-07-24	2026-08-25
935	470	206	2026-07-24	2026-08-07
936	471	163	2026-01-03	2026-02-11
937	471	95	2026-01-03	2026-01-05
938	472	13	2026-08-07	2026-09-26
939	472	398	2026-08-07	2026-08-14
940	473	433	2026-06-09	2026-07-08
941	473	92	2026-06-09	\N
942	474	299	2026-01-05	2026-01-25
943	474	355	2026-01-05	\N
944	475	135	2026-05-27	2026-06-27
945	475	399	2026-05-27	2026-06-06
946	476	344	2026-02-12	2026-03-23
947	476	173	2026-02-12	2026-03-13
948	477	176	2026-03-20	2026-04-11
949	477	217	2026-03-20	2026-03-23
950	478	380	2026-03-08	2026-03-26
951	478	122	2026-03-08	\N
952	479	460	2026-04-10	2026-05-17
953	479	182	2026-04-10	\N
954	480	316	2026-07-03	2026-08-05
955	480	297	2026-07-03	2026-08-01
956	481	138	2025-12-18	2026-01-05
957	481	312	2025-12-18	2025-12-24
958	482	224	2026-05-29	2026-06-15
959	482	234	2026-05-29	2026-06-07
960	483	388	2026-03-19	2026-04-22
961	483	167	2026-03-19	\N
962	484	476	2026-03-30	2026-04-29
963	484	423	2026-03-30	\N
964	485	365	2026-05-16	2026-06-18
965	485	76	2026-05-16	2026-05-24
966	486	63	2026-03-30	2026-05-01
967	486	337	2026-03-30	2026-04-05
968	487	343	2026-08-22	2026-09-14
969	487	400	2026-08-22	2026-08-30
970	488	443	2026-05-07	2026-06-09
971	488	13	2026-05-07	\N
972	489	22	2026-04-04	2026-05-11
973	489	87	2026-04-04	\N
974	490	440	2026-03-06	2026-04-21
975	490	489	2026-03-06	2026-03-23
976	491	433	2026-06-08	2026-07-18
977	491	369	2026-06-08	2026-06-09
978	492	311	2026-05-22	2026-06-23
979	492	156	2026-05-22	2026-06-08
980	493	89	2026-03-23	2026-04-23
981	493	432	2026-03-23	\N
982	494	439	2026-08-03	2026-09-02
983	494	242	2026-08-03	\N
984	495	41	2025-12-20	2026-01-25
985	495	424	2025-12-20	2025-12-27
986	496	399	2026-04-02	2026-05-05
987	496	487	2026-04-02	2026-04-11
988	497	352	2026-03-04	2026-04-22
989	497	110	2026-03-04	2026-03-25
990	498	110	2026-01-31	2026-03-03
991	498	430	2026-01-31	\N
992	499	447	2026-01-01	2026-01-28
993	499	399	2026-01-01	\N
994	500	333	2026-04-09	2026-05-08
995	500	111	2026-04-09	2026-04-17
996	501	453	2026-09-09	2026-10-26
997	501	381	2026-09-09	2026-10-09
998	502	252	2026-09-30	2026-10-18
999	502	24	2026-09-30	2026-10-05
1000	503	410	2026-02-04	2026-03-09
1001	503	201	2026-02-04	\N
1002	504	243	2026-04-08	2026-05-17
1003	504	303	2026-04-08	\N
1004	505	170	2025-12-29	2026-02-10
1005	505	472	2025-12-29	2026-01-11
1006	506	155	2026-04-23	2026-05-24
1007	506	100	2026-04-23	2026-04-24
1008	507	181	2026-04-03	2026-05-19
1009	507	308	2026-04-03	2026-04-14
1010	508	200	2026-05-26	2026-06-21
1011	508	13	2026-05-26	\N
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
7	Ediciones Horizonte
8	Editorial Horizonte
9	Grupo Editorial Horizonte
10	Casa Editora Horizonte
11	Publicaciones Horizonte
12	Ediciones Aurora
13	Editorial Aurora
14	Grupo Editorial Aurora
15	Casa Editora Aurora
16	Publicaciones Aurora
17	Ediciones Meridiano
18	Editorial Meridiano
19	Grupo Editorial Meridiano
20	Casa Editora Meridiano
21	Publicaciones Meridiano
22	Ediciones Cumbre
23	Editorial Cumbre
24	Grupo Editorial Cumbre
25	Casa Editora Cumbre
26	Publicaciones Cumbre
27	Ediciones Albatros
28	Editorial Albatros
29	Grupo Editorial Albatros
30	Casa Editora Albatros
31	Publicaciones Albatros
32	Ediciones Faro
33	Editorial Faro
34	Grupo Editorial Faro
35	Casa Editora Faro
36	Publicaciones Faro
37	Ediciones Mixteca
38	Editorial Mixteca
39	Grupo Editorial Mixteca
40	Casa Editora Mixteca
41	Publicaciones Mixteca
42	Ediciones Zapoteca
43	Editorial Zapoteca
44	Grupo Editorial Zapoteca
45	Casa Editora Zapoteca
46	Publicaciones Zapoteca
47	Ediciones Monte Albán
48	Editorial Monte Albán
49	Grupo Editorial Monte Albán
50	Casa Editora Monte Albán
51	Publicaciones Monte Albán
52	Ediciones Jacaranda
53	Editorial Jacaranda
54	Grupo Editorial Jacaranda
55	Casa Editora Jacaranda
56	Publicaciones Jacaranda
57	Ediciones Tehuana
58	Editorial Tehuana
59	Grupo Editorial Tehuana
60	Casa Editora Tehuana
61	Publicaciones Tehuana
62	Ediciones Cantera
63	Editorial Cantera
64	Grupo Editorial Cantera
65	Casa Editora Cantera
66	Publicaciones Cantera
67	Ediciones Guelaguetza
68	Editorial Guelaguetza
69	Grupo Editorial Guelaguetza
70	Casa Editora Guelaguetza
71	Publicaciones Guelaguetza
72	Ediciones Papalote
73	Editorial Papalote
74	Grupo Editorial Papalote
75	Casa Editora Papalote
76	Publicaciones Papalote
77	Ediciones Colibrí
78	Editorial Colibrí
79	Grupo Editorial Colibrí
80	Casa Editora Colibrí
81	Publicaciones Colibrí
82	Ediciones Quetzal
83	Editorial Quetzal
84	Grupo Editorial Quetzal
85	Casa Editora Quetzal
86	Publicaciones Quetzal
87	Ediciones Ocelote
88	Editorial Ocelote
89	Grupo Editorial Ocelote
90	Casa Editora Ocelote
91	Publicaciones Ocelote
92	Ediciones Nopal
93	Editorial Nopal
94	Grupo Editorial Nopal
95	Casa Editora Nopal
96	Publicaciones Nopal
97	Ediciones Maguey
98	Editorial Maguey
99	Grupo Editorial Maguey
100	Casa Editora Maguey
101	Publicaciones Maguey
102	Ediciones Agave
103	Editorial Agave
104	Grupo Editorial Agave
105	Casa Editora Agave
106	Publicaciones Agave
107	Ediciones Tlayuda
108	Editorial Tlayuda
109	Grupo Editorial Tlayuda
110	Casa Editora Tlayuda
111	Publicaciones Tlayuda
112	Ediciones Rebozo
113	Editorial Rebozo
114	Grupo Editorial Rebozo
115	Casa Editora Rebozo
116	Publicaciones Rebozo
117	Ediciones Alebrije
118	Editorial Alebrije
119	Grupo Editorial Alebrije
120	Casa Editora Alebrije
121	Publicaciones Alebrije
122	Ediciones Barro
123	Editorial Barro
124	Grupo Editorial Barro
125	Casa Editora Barro
126	Publicaciones Barro
127	Ediciones Cobalto
128	Editorial Cobalto
129	Grupo Editorial Cobalto
130	Casa Editora Cobalto
131	Publicaciones Cobalto
132	Ediciones Esmeralda
133	Editorial Esmeralda
134	Grupo Editorial Esmeralda
135	Casa Editora Esmeralda
136	Publicaciones Esmeralda
137	Ediciones Ámbar
138	Editorial Ámbar
139	Grupo Editorial Ámbar
140	Casa Editora Ámbar
141	Publicaciones Ámbar
142	Ediciones Turquesa
143	Editorial Turquesa
144	Grupo Editorial Turquesa
145	Casa Editora Turquesa
146	Publicaciones Turquesa
147	Ediciones Granate
148	Editorial Granate
149	Grupo Editorial Granate
150	Casa Editora Granate
151	Publicaciones Granate
152	Ediciones Marfil
153	Editorial Marfil
154	Grupo Editorial Marfil
155	Casa Editora Marfil
156	Publicaciones Marfil
157	Ediciones Caoba
158	Editorial Caoba
159	Grupo Editorial Caoba
160	Casa Editora Caoba
161	Publicaciones Caoba
162	Ediciones Cedro
163	Editorial Cedro
164	Grupo Editorial Cedro
165	Casa Editora Cedro
166	Publicaciones Cedro
167	Ediciones Ceiba
168	Editorial Ceiba
169	Grupo Editorial Ceiba
170	Casa Editora Ceiba
171	Publicaciones Ceiba
172	Ediciones Encino
173	Editorial Encino
174	Grupo Editorial Encino
175	Casa Editora Encino
176	Publicaciones Encino
177	Ediciones Fresno
178	Editorial Fresno
179	Grupo Editorial Fresno
180	Casa Editora Fresno
181	Publicaciones Fresno
182	Ediciones Olmo
183	Editorial Olmo
184	Grupo Editorial Olmo
185	Casa Editora Olmo
186	Publicaciones Olmo
187	Ediciones Roble
188	Editorial Roble
189	Grupo Editorial Roble
190	Casa Editora Roble
191	Publicaciones Roble
192	Ediciones Sauce
193	Editorial Sauce
194	Grupo Editorial Sauce
195	Casa Editora Sauce
196	Publicaciones Sauce
197	Ediciones Pino
198	Editorial Pino
199	Grupo Editorial Pino
200	Casa Editora Pino
201	Publicaciones Pino
202	Ediciones Laurel
203	Editorial Laurel
204	Grupo Editorial Laurel
205	Casa Editora Laurel
206	Publicaciones Laurel
207	Ediciones Estrella
208	Editorial Estrella
209	Grupo Editorial Estrella
210	Casa Editora Estrella
211	Publicaciones Estrella
212	Ediciones Luna
213	Editorial Luna
214	Grupo Editorial Luna
215	Casa Editora Luna
216	Publicaciones Luna
217	Ediciones Sol
218	Editorial Sol
219	Grupo Editorial Sol
220	Casa Editora Sol
221	Publicaciones Sol
222	Ediciones Nube
223	Editorial Nube
224	Grupo Editorial Nube
225	Casa Editora Nube
226	Publicaciones Nube
227	Ediciones Río
228	Editorial Río
229	Grupo Editorial Río
230	Casa Editora Río
231	Publicaciones Río
232	Ediciones Valle
233	Editorial Valle
234	Grupo Editorial Valle
235	Casa Editora Valle
236	Publicaciones Valle
237	Ediciones Sierra
238	Editorial Sierra
239	Grupo Editorial Sierra
240	Casa Editora Sierra
241	Publicaciones Sierra
242	Ediciones Costa
243	Editorial Costa
244	Grupo Editorial Costa
245	Casa Editora Costa
246	Publicaciones Costa
247	Ediciones Isla
248	Editorial Isla
249	Grupo Editorial Isla
250	Casa Editora Isla
251	Publicaciones Isla
252	Ediciones Desierto
253	Editorial Desierto
254	Grupo Editorial Desierto
255	Casa Editora Desierto
256	Publicaciones Desierto
257	Ediciones Horizonte del Sur
258	Editorial Horizonte del Sur
259	Grupo Editorial Horizonte del Sur
260	Casa Editora Horizonte del Sur
261	Publicaciones Horizonte del Sur
262	Ediciones Aurora del Sur
263	Editorial Aurora del Sur
264	Grupo Editorial Aurora del Sur
265	Casa Editora Aurora del Sur
266	Publicaciones Aurora del Sur
267	Ediciones Meridiano del Sur
268	Editorial Meridiano del Sur
269	Grupo Editorial Meridiano del Sur
270	Casa Editora Meridiano del Sur
271	Publicaciones Meridiano del Sur
272	Ediciones Cumbre del Sur
273	Editorial Cumbre del Sur
274	Grupo Editorial Cumbre del Sur
275	Casa Editora Cumbre del Sur
276	Publicaciones Cumbre del Sur
277	Ediciones Albatros del Sur
278	Editorial Albatros del Sur
279	Grupo Editorial Albatros del Sur
280	Casa Editora Albatros del Sur
281	Publicaciones Albatros del Sur
282	Ediciones Faro del Sur
283	Editorial Faro del Sur
284	Grupo Editorial Faro del Sur
285	Casa Editora Faro del Sur
286	Publicaciones Faro del Sur
287	Ediciones Mixteca del Sur
288	Editorial Mixteca del Sur
289	Grupo Editorial Mixteca del Sur
290	Casa Editora Mixteca del Sur
291	Publicaciones Mixteca del Sur
292	Ediciones Zapoteca del Sur
293	Editorial Zapoteca del Sur
294	Grupo Editorial Zapoteca del Sur
295	Casa Editora Zapoteca del Sur
296	Publicaciones Zapoteca del Sur
297	Ediciones Monte Albán del Sur
298	Editorial Monte Albán del Sur
299	Grupo Editorial Monte Albán del Sur
300	Casa Editora Monte Albán del Sur
301	Publicaciones Monte Albán del Sur
302	Ediciones Jacaranda del Sur
303	Editorial Jacaranda del Sur
304	Grupo Editorial Jacaranda del Sur
305	Casa Editora Jacaranda del Sur
306	Publicaciones Jacaranda del Sur
307	Ediciones Tehuana del Sur
308	Editorial Tehuana del Sur
309	Grupo Editorial Tehuana del Sur
310	Casa Editora Tehuana del Sur
311	Publicaciones Tehuana del Sur
312	Ediciones Cantera del Sur
313	Editorial Cantera del Sur
314	Grupo Editorial Cantera del Sur
315	Casa Editora Cantera del Sur
316	Publicaciones Cantera del Sur
317	Ediciones Guelaguetza del Sur
318	Editorial Guelaguetza del Sur
319	Grupo Editorial Guelaguetza del Sur
320	Casa Editora Guelaguetza del Sur
321	Publicaciones Guelaguetza del Sur
322	Ediciones Papalote del Sur
323	Editorial Papalote del Sur
324	Grupo Editorial Papalote del Sur
325	Casa Editora Papalote del Sur
326	Publicaciones Papalote del Sur
327	Ediciones Colibrí del Sur
328	Editorial Colibrí del Sur
329	Grupo Editorial Colibrí del Sur
330	Casa Editora Colibrí del Sur
331	Publicaciones Colibrí del Sur
332	Ediciones Quetzal del Sur
333	Editorial Quetzal del Sur
334	Grupo Editorial Quetzal del Sur
335	Casa Editora Quetzal del Sur
336	Publicaciones Quetzal del Sur
337	Ediciones Ocelote del Sur
338	Editorial Ocelote del Sur
339	Grupo Editorial Ocelote del Sur
340	Casa Editora Ocelote del Sur
341	Publicaciones Ocelote del Sur
342	Ediciones Nopal del Sur
343	Editorial Nopal del Sur
344	Grupo Editorial Nopal del Sur
345	Casa Editora Nopal del Sur
346	Publicaciones Nopal del Sur
347	Ediciones Maguey del Sur
348	Editorial Maguey del Sur
349	Grupo Editorial Maguey del Sur
350	Casa Editora Maguey del Sur
351	Publicaciones Maguey del Sur
352	Ediciones Agave del Sur
353	Editorial Agave del Sur
354	Grupo Editorial Agave del Sur
355	Casa Editora Agave del Sur
356	Publicaciones Agave del Sur
357	Ediciones Tlayuda del Sur
358	Editorial Tlayuda del Sur
359	Grupo Editorial Tlayuda del Sur
360	Casa Editora Tlayuda del Sur
361	Publicaciones Tlayuda del Sur
362	Ediciones Rebozo del Sur
363	Editorial Rebozo del Sur
364	Grupo Editorial Rebozo del Sur
365	Casa Editora Rebozo del Sur
366	Publicaciones Rebozo del Sur
367	Ediciones Alebrije del Sur
368	Editorial Alebrije del Sur
369	Grupo Editorial Alebrije del Sur
370	Casa Editora Alebrije del Sur
371	Publicaciones Alebrije del Sur
372	Ediciones Barro del Sur
373	Editorial Barro del Sur
374	Grupo Editorial Barro del Sur
375	Casa Editora Barro del Sur
376	Publicaciones Barro del Sur
377	Ediciones Cobalto del Sur
378	Editorial Cobalto del Sur
379	Grupo Editorial Cobalto del Sur
380	Casa Editora Cobalto del Sur
381	Publicaciones Cobalto del Sur
382	Ediciones Esmeralda del Sur
383	Editorial Esmeralda del Sur
384	Grupo Editorial Esmeralda del Sur
385	Casa Editora Esmeralda del Sur
386	Publicaciones Esmeralda del Sur
387	Ediciones Ámbar del Sur
388	Editorial Ámbar del Sur
389	Grupo Editorial Ámbar del Sur
390	Casa Editora Ámbar del Sur
391	Publicaciones Ámbar del Sur
392	Ediciones Turquesa del Sur
393	Editorial Turquesa del Sur
394	Grupo Editorial Turquesa del Sur
395	Casa Editora Turquesa del Sur
396	Publicaciones Turquesa del Sur
397	Ediciones Granate del Sur
398	Editorial Granate del Sur
399	Grupo Editorial Granate del Sur
400	Casa Editora Granate del Sur
401	Publicaciones Granate del Sur
402	Ediciones Marfil del Sur
403	Editorial Marfil del Sur
404	Grupo Editorial Marfil del Sur
405	Casa Editora Marfil del Sur
406	Publicaciones Marfil del Sur
407	Ediciones Caoba del Sur
408	Editorial Caoba del Sur
409	Grupo Editorial Caoba del Sur
410	Casa Editora Caoba del Sur
411	Publicaciones Caoba del Sur
412	Ediciones Cedro del Sur
413	Editorial Cedro del Sur
414	Grupo Editorial Cedro del Sur
415	Casa Editora Cedro del Sur
416	Publicaciones Cedro del Sur
417	Ediciones Ceiba del Sur
418	Editorial Ceiba del Sur
419	Grupo Editorial Ceiba del Sur
420	Casa Editora Ceiba del Sur
421	Publicaciones Ceiba del Sur
422	Ediciones Encino del Sur
423	Editorial Encino del Sur
424	Grupo Editorial Encino del Sur
425	Casa Editora Encino del Sur
426	Publicaciones Encino del Sur
427	Ediciones Fresno del Sur
428	Editorial Fresno del Sur
429	Grupo Editorial Fresno del Sur
430	Casa Editora Fresno del Sur
431	Publicaciones Fresno del Sur
432	Ediciones Olmo del Sur
433	Editorial Olmo del Sur
434	Grupo Editorial Olmo del Sur
435	Casa Editora Olmo del Sur
436	Publicaciones Olmo del Sur
437	Ediciones Roble del Sur
438	Editorial Roble del Sur
439	Grupo Editorial Roble del Sur
440	Casa Editora Roble del Sur
441	Publicaciones Roble del Sur
442	Ediciones Sauce del Sur
443	Editorial Sauce del Sur
444	Grupo Editorial Sauce del Sur
445	Casa Editora Sauce del Sur
446	Publicaciones Sauce del Sur
447	Ediciones Pino del Sur
448	Editorial Pino del Sur
449	Grupo Editorial Pino del Sur
450	Casa Editora Pino del Sur
451	Publicaciones Pino del Sur
452	Ediciones Laurel del Sur
453	Editorial Laurel del Sur
454	Grupo Editorial Laurel del Sur
455	Casa Editora Laurel del Sur
456	Publicaciones Laurel del Sur
457	Ediciones Estrella del Sur
458	Editorial Estrella del Sur
459	Grupo Editorial Estrella del Sur
460	Casa Editora Estrella del Sur
461	Publicaciones Estrella del Sur
462	Ediciones Luna del Sur
463	Editorial Luna del Sur
464	Grupo Editorial Luna del Sur
465	Casa Editora Luna del Sur
466	Publicaciones Luna del Sur
467	Ediciones Sol del Sur
468	Editorial Sol del Sur
469	Grupo Editorial Sol del Sur
470	Casa Editora Sol del Sur
471	Publicaciones Sol del Sur
472	Ediciones Nube del Sur
473	Editorial Nube del Sur
474	Grupo Editorial Nube del Sur
475	Casa Editora Nube del Sur
476	Publicaciones Nube del Sur
477	Ediciones Río del Sur
478	Editorial Río del Sur
479	Grupo Editorial Río del Sur
480	Casa Editora Río del Sur
481	Publicaciones Río del Sur
482	Ediciones Valle del Sur
483	Editorial Valle del Sur
484	Grupo Editorial Valle del Sur
485	Casa Editora Valle del Sur
486	Publicaciones Valle del Sur
487	Ediciones Sierra del Sur
488	Editorial Sierra del Sur
489	Grupo Editorial Sierra del Sur
490	Casa Editora Sierra del Sur
491	Publicaciones Sierra del Sur
492	Ediciones Costa del Sur
493	Editorial Costa del Sur
494	Grupo Editorial Costa del Sur
495	Casa Editora Costa del Sur
496	Publicaciones Costa del Sur
497	Ediciones Isla del Sur
498	Editorial Isla del Sur
499	Grupo Editorial Isla del Sur
500	Casa Editora Isla del Sur
501	Publicaciones Isla del Sur
502	Ediciones Desierto del Sur
503	Editorial Desierto del Sur
504	Grupo Editorial Desierto del Sur
505	Casa Editora Desierto del Sur
506	Publicaciones Desierto del Sur
\.


--
-- Data for Name: empleado; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.empleado (id_empleado, nombre_empleado, primer_apellido, cargo, id_sucursal) FROM stdin;
1	Laura	Mendoza	Bibliotecaria Principal	1
2	Roberto	Gómez	Auxiliar de Préstamos	1
3	Sofía	Ramírez	Encargada de Sucursal	2
4	Diego	Hernández	Auxiliar de Préstamos	3
5	Sofía	González	Catalogador	202
6	Ana	Domínguez	Auxiliar de Préstamos	242
7	María	Salazar	Auxiliar de Préstamos	484
8	Laura	Castro	Archivista	406
9	Gabriela	Morales	Auxiliar de Sala	80
10	Patricia	Luna	Recepcionista	190
11	Daniela	Vargas	Bibliotecario	103
12	Alejandro	Aguilar	Coordinador de Acervo	161
13	Emilio	Vega	Encargado de Sucursal	462
14	Elena	Flores	Catalogador	73
15	Mariana	Ríos	Encargado de Sucursal	287
16	Rosa	Ríos	Recepcionista	389
17	Mariana	Campos	Archivista	498
18	Óscar	Ortiz	Auxiliar de Préstamos	161
19	Pablo	Ruiz	Recepcionista	293
20	Mariana	Morales	Encargado de Sucursal	301
21	Laura	Domínguez	Bibliotecario	304
22	Laura	Vega	Catalogador	203
23	Ana	Castro	Archivista	376
24	Raúl	Gutiérrez	Encargado de Sucursal	161
25	Fernanda	Gutiérrez	Catalogador	20
26	Miguel	Cruz	Bibliotecario	366
27	Valeria	Gutiérrez	Encargado de Sucursal	195
28	Héctor	Luna	Auxiliar de Sala	401
29	José	Pérez	Encargado de Sucursal	172
30	Natalia	Medina	Encargado de Sucursal	280
31	Pablo	Medina	Coordinador de Acervo	309
32	Héctor	Guzmán	Archivista	447
33	Sergio	Domínguez	Encargado de Sucursal	285
34	Luis	González	Archivista	265
35	Laura	Navarro	Recepcionista	73
36	Ricardo	Ortiz	Archivista	116
37	Ana	Guzmán	Auxiliar de Préstamos	149
38	Natalia	Silva	Auxiliar de Sala	53
39	Roberto	Castro	Catalogador	373
40	Elena	Ruiz	Bibliotecario	287
41	Verónica	Luna	Auxiliar de Préstamos	102
42	Mariana	Navarro	Encargado de Sucursal	214
43	María	Morales	Coordinador de Acervo	191
44	Adriana	Navarro	Archivista	68
45	María	Campos	Bibliotecario	327
46	Elena	Aguilar	Auxiliar de Sala	14
47	Natalia	Martínez	Recepcionista	210
48	Fernanda	Medina	Auxiliar de Préstamos	86
49	María	González	Catalogador	393
50	Iván	Ibarra	Auxiliar de Sala	190
51	Miguel	Rojas	Archivista	127
52	Natalia	Ramos	Auxiliar de Sala	480
53	Gabriela	Guzmán	Archivista	205
54	Diego	Ramírez	Auxiliar de Sala	423
55	Emilio	López	Catalogador	401
56	Carlos	Silva	Auxiliar de Préstamos	232
57	Miguel	Luna	Coordinador de Acervo	236
58	Elena	Hernández	Auxiliar de Préstamos	394
59	Sergio	Campos	Archivista	67
60	Emilio	Martínez	Encargado de Sucursal	58
61	Camila	Salazar	Encargado de Sucursal	406
62	José	López	Recepcionista	474
63	Héctor	Aguilar	Encargado de Sucursal	462
64	Roberto	Castro	Catalogador	239
65	Adriana	Cortés	Auxiliar de Sala	232
66	Fernando	Pérez	Encargado de Sucursal	419
67	Miguel	Ibarra	Coordinador de Acervo	395
68	Laura	Navarro	Auxiliar de Préstamos	133
69	Camila	Silva	Encargado de Sucursal	111
70	Alejandro	Navarro	Auxiliar de Préstamos	416
71	Ricardo	Morales	Coordinador de Acervo	4
72	María	Sánchez	Recepcionista	46
73	Valeria	González	Coordinador de Acervo	230
74	Laura	Cruz	Coordinador de Acervo	172
75	Ricardo	Gutiérrez	Bibliotecario	138
76	Roberto	Castro	Bibliotecario	41
77	Mariana	Rojas	Recepcionista	287
78	Andrés	Gómez	Auxiliar de Préstamos	482
79	Emilio	Flores	Encargado de Sucursal	387
80	Jorge	Aguilar	Auxiliar de Sala	196
81	Héctor	Cortés	Recepcionista	321
82	Jorge	Morales	Auxiliar de Sala	173
83	Jorge	Aguilar	Archivista	305
84	Ricardo	Vargas	Archivista	387
85	Lucía	Mendoza	Auxiliar de Préstamos	168
86	Alejandro	Sánchez	Coordinador de Acervo	112
87	María	Cortés	Auxiliar de Sala	417
88	Andrés	Gómez	Auxiliar de Sala	146
89	Paola	Herrera	Auxiliar de Préstamos	111
90	Sergio	Cruz	Auxiliar de Sala	445
91	Gabriela	Cruz	Catalogador	69
92	Raúl	Domínguez	Archivista	497
93	Adriana	Ríos	Coordinador de Acervo	342
94	Paola	Torres	Auxiliar de Préstamos	190
95	Fernando	Fuentes	Auxiliar de Sala	109
96	Raúl	Gómez	Auxiliar de Sala	132
97	Patricia	Mendoza	Auxiliar de Préstamos	238
98	Héctor	Vargas	Archivista	434
99	Ricardo	Cruz	Coordinador de Acervo	237
100	Julia	Ramírez	Recepcionista	452
101	Adriana	Mora	Auxiliar de Sala	149
102	Andrés	Sánchez	Catalogador	347
103	Luis	Flores	Coordinador de Acervo	223
104	Óscar	Torres	Archivista	255
105	Alejandro	Guzmán	Encargado de Sucursal	218
106	Hugo	Hernández	Bibliotecario	346
107	Fernanda	Sánchez	Auxiliar de Préstamos	203
108	Sofía	Soto	Catalogador	222
109	Sofía	Soto	Archivista	361
110	Natalia	López	Coordinador de Acervo	303
111	Rosa	Ríos	Auxiliar de Sala	177
112	Miguel	Mendoza	Encargado de Sucursal	165
113	Lucía	Fuentes	Catalogador	468
114	Julia	Mendoza	Catalogador	176
115	Verónica	Mora	Recepcionista	481
116	Fernando	Sánchez	Auxiliar de Préstamos	189
117	Lucía	López	Archivista	426
118	Ana	Luna	Auxiliar de Préstamos	104
119	Adriana	Cruz	Coordinador de Acervo	211
120	Carmen	Navarro	Bibliotecario	97
121	Paola	Herrera	Coordinador de Acervo	215
122	Diego	Silva	Recepcionista	398
123	Mariana	González	Archivista	115
124	Mariana	Domínguez	Bibliotecario	473
125	Sergio	Gutiérrez	Archivista	159
126	Sergio	Gómez	Coordinador de Acervo	320
127	Lucía	Ramírez	Auxiliar de Préstamos	373
128	Lucía	Vargas	Archivista	76
129	Elena	López	Bibliotecario	155
130	Ricardo	Navarro	Auxiliar de Préstamos	431
131	Carmen	Ruiz	Catalogador	118
132	Ana	Sánchez	Catalogador	250
133	Roberto	Herrera	Coordinador de Acervo	373
134	Jorge	Cortés	Encargado de Sucursal	44
135	Mariana	Pérez	Encargado de Sucursal	89
136	Fernando	Fuentes	Auxiliar de Sala	63
137	Fernando	Morales	Catalogador	267
138	Verónica	Gómez	Archivista	255
139	Hugo	Rojas	Auxiliar de Sala	89
140	Fernanda	Fuentes	Auxiliar de Préstamos	97
141	Luis	Vargas	Auxiliar de Sala	464
142	Andrés	Vargas	Catalogador	208
143	Carmen	Vargas	Catalogador	39
144	Óscar	Pérez	Encargado de Sucursal	11
145	Fernanda	Vega	Auxiliar de Sala	26
146	Valeria	Pérez	Catalogador	170
147	Tomás	Ramos	Auxiliar de Sala	91
148	Óscar	Luna	Catalogador	98
149	Tomás	Sánchez	Encargado de Sucursal	244
150	Daniela	Flores	Bibliotecario	300
151	Héctor	Domínguez	Catalogador	119
152	Camila	Silva	Catalogador	421
153	Carlos	Salazar	Encargado de Sucursal	91
154	Emilio	Ramírez	Encargado de Sucursal	147
155	Rosa	Vega	Auxiliar de Préstamos	184
156	Gabriela	Mendoza	Coordinador de Acervo	253
157	Sofía	Medina	Encargado de Sucursal	366
158	Adriana	Morales	Coordinador de Acervo	101
159	Sergio	Campos	Bibliotecario	117
160	Camila	Salazar	Auxiliar de Sala	122
161	Fernanda	González	Bibliotecario	364
162	Ricardo	Díaz	Catalogador	439
163	Sergio	Castro	Recepcionista	126
164	Elena	Gutiérrez	Encargado de Sucursal	51
165	Raúl	Campos	Auxiliar de Préstamos	21
166	Sergio	Mora	Recepcionista	442
167	Verónica	Ramírez	Catalogador	69
168	Carlos	Herrera	Auxiliar de Préstamos	111
169	Lucía	López	Auxiliar de Préstamos	301
170	Verónica	Cruz	Coordinador de Acervo	379
171	Jorge	Luna	Bibliotecario	420
172	Fernando	Luna	Recepcionista	364
173	José	Domínguez	Bibliotecario	245
174	Luis	López	Coordinador de Acervo	241
175	Fernando	Domínguez	Archivista	154
176	Emilio	Flores	Auxiliar de Préstamos	57
177	Lucía	Medina	Coordinador de Acervo	100
178	Sofía	Campos	Auxiliar de Sala	16
179	Tomás	Silva	Auxiliar de Préstamos	54
180	Pablo	Cortés	Bibliotecario	209
181	Valeria	Gutiérrez	Catalogador	238
182	José	Guzmán	Catalogador	355
183	Laura	Campos	Coordinador de Acervo	155
184	Iván	Hernández	Coordinador de Acervo	334
185	Mariana	Ramírez	Catalogador	85
186	Mariana	Castro	Catalogador	161
187	Ana	Reyes	Coordinador de Acervo	449
188	Rosa	Castro	Auxiliar de Préstamos	295
189	Elena	Ramos	Bibliotecario	499
190	Natalia	Ruiz	Auxiliar de Préstamos	309
191	Jorge	Cortés	Coordinador de Acervo	345
192	Fernanda	Vega	Recepcionista	48
193	Diego	Reyes	Bibliotecario	274
194	Pablo	Díaz	Bibliotecario	392
195	Patricia	Sánchez	Catalogador	499
196	Tomás	Vargas	Recepcionista	167
197	Diego	Ortiz	Recepcionista	14
198	Tomás	Castro	Archivista	373
199	Miguel	Díaz	Archivista	388
200	Carlos	Mora	Encargado de Sucursal	179
201	Jorge	Castro	Bibliotecario	481
202	Julia	Domínguez	Recepcionista	193
203	Patricia	Morales	Archivista	170
204	Verónica	Cortés	Bibliotecario	477
205	Ricardo	Mendoza	Recepcionista	45
206	Patricia	Aguilar	Auxiliar de Sala	219
207	Adriana	Ruiz	Auxiliar de Préstamos	21
208	Carlos	Guzmán	Auxiliar de Préstamos	20
209	Héctor	Campos	Catalogador	194
210	Daniela	Martínez	Coordinador de Acervo	411
211	Gabriela	Cortés	Encargado de Sucursal	381
212	Camila	Gómez	Catalogador	245
213	Luis	Ríos	Encargado de Sucursal	407
214	Sergio	Mora	Bibliotecario	80
215	Sergio	Cruz	Auxiliar de Sala	492
216	María	Luna	Coordinador de Acervo	215
217	Daniela	Vargas	Auxiliar de Préstamos	386
218	Roberto	Gutiérrez	Recepcionista	453
219	Héctor	Torres	Bibliotecario	264
220	Lucía	Vargas	Encargado de Sucursal	167
221	Miguel	Vargas	Catalogador	469
222	Lucía	Reyes	Archivista	151
223	Sofía	González	Auxiliar de Préstamos	427
224	Emilio	Cruz	Recepcionista	28
225	Ricardo	Aguilar	Archivista	385
226	Roberto	Sánchez	Coordinador de Acervo	154
227	Fernando	Ruiz	Archivista	317
228	Luis	Rojas	Auxiliar de Sala	203
229	Daniela	Aguilar	Encargado de Sucursal	345
230	Laura	Soto	Encargado de Sucursal	2
231	Pablo	Mora	Archivista	77
232	Mariana	Flores	Bibliotecario	375
233	Fernanda	Medina	Auxiliar de Préstamos	346
234	Verónica	Guzmán	Auxiliar de Préstamos	233
235	Iván	Navarro	Archivista	52
236	Adriana	Medina	Auxiliar de Sala	207
237	Jorge	Aguilar	Auxiliar de Préstamos	439
238	Fernando	Luna	Archivista	123
239	Fernanda	Cruz	Archivista	293
240	Sofía	Luna	Archivista	14
241	Diego	Luna	Auxiliar de Sala	359
242	Carmen	Ruiz	Archivista	255
243	Gabriela	Sánchez	Coordinador de Acervo	293
244	Pablo	Mendoza	Auxiliar de Sala	106
245	Lucía	Soto	Coordinador de Acervo	250
246	Jorge	López	Encargado de Sucursal	434
247	Andrés	Fuentes	Auxiliar de Préstamos	262
248	Daniela	Morales	Catalogador	9
249	Gabriela	Castro	Catalogador	301
250	Tomás	Cruz	Recepcionista	86
251	Carmen	Martínez	Bibliotecario	481
252	Óscar	Salazar	Auxiliar de Sala	176
253	Patricia	Vega	Auxiliar de Sala	294
254	Laura	Reyes	Encargado de Sucursal	32
255	Daniela	Campos	Coordinador de Acervo	10
256	Elena	Flores	Catalogador	80
257	Paola	Flores	Coordinador de Acervo	315
258	Óscar	Reyes	Coordinador de Acervo	288
259	Fernando	Fuentes	Encargado de Sucursal	193
260	Carmen	Reyes	Bibliotecario	179
261	Raúl	Morales	Auxiliar de Sala	478
262	Adriana	Rojas	Coordinador de Acervo	273
263	Emilio	Guzmán	Archivista	148
264	Ana	Ortiz	Auxiliar de Préstamos	249
265	Tomás	Gómez	Bibliotecario	99
266	Lucía	Rojas	Bibliotecario	176
267	Valeria	López	Bibliotecario	384
268	Mariana	Ruiz	Auxiliar de Sala	150
269	Fernando	Vega	Auxiliar de Sala	303
270	José	Vega	Coordinador de Acervo	496
271	Pablo	Morales	Coordinador de Acervo	221
272	Sergio	Cortés	Archivista	436
273	Sofía	Ortiz	Encargado de Sucursal	345
274	José	Gutiérrez	Encargado de Sucursal	499
275	Miguel	Martínez	Archivista	372
276	Gabriela	Reyes	Encargado de Sucursal	166
277	Elena	Torres	Encargado de Sucursal	324
278	Ana	Rojas	Archivista	144
279	Sofía	Ibarra	Auxiliar de Sala	29
280	Carmen	Jiménez	Bibliotecario	54
281	Fernanda	Reyes	Catalogador	465
282	Sofía	Gómez	Auxiliar de Sala	465
283	Carlos	Campos	Encargado de Sucursal	349
284	Fernando	Ríos	Bibliotecario	312
285	Natalia	Gutiérrez	Auxiliar de Préstamos	358
286	Carlos	Aguilar	Bibliotecario	306
287	Carlos	Soto	Coordinador de Acervo	113
288	Patricia	Vargas	Auxiliar de Préstamos	141
289	Camila	Silva	Bibliotecario	196
290	Andrés	Silva	Recepcionista	339
291	Gabriela	Gómez	Bibliotecario	349
292	María	Guzmán	Recepcionista	16
293	Tomás	Salazar	Bibliotecario	421
294	Gabriela	Jiménez	Encargado de Sucursal	126
295	Miguel	Flores	Auxiliar de Préstamos	86
296	Gabriela	Herrera	Catalogador	378
297	Óscar	Castro	Encargado de Sucursal	279
298	Fernando	Morales	Coordinador de Acervo	203
299	Verónica	Torres	Encargado de Sucursal	238
300	Diego	Ramírez	Catalogador	18
301	Alejandro	Domínguez	Recepcionista	403
302	Alejandro	López	Auxiliar de Préstamos	153
303	Elena	Gutiérrez	Recepcionista	397
304	Miguel	Mora	Bibliotecario	375
305	Sofía	Ruiz	Auxiliar de Sala	22
306	Raúl	Mendoza	Auxiliar de Sala	166
307	Daniela	Cortés	Catalogador	436
308	Mariana	Gutiérrez	Recepcionista	1
309	Ricardo	Navarro	Encargado de Sucursal	30
310	Camila	Medina	Auxiliar de Sala	332
311	Ricardo	Fuentes	Archivista	341
312	José	Luna	Bibliotecario	325
313	Sofía	Ríos	Archivista	102
314	Daniela	López	Bibliotecario	317
315	Carmen	Gómez	Auxiliar de Préstamos	263
316	Fernando	Torres	Auxiliar de Préstamos	249
317	Laura	Martínez	Recepcionista	420
318	José	Torres	Coordinador de Acervo	29
319	Rosa	Navarro	Bibliotecario	303
320	Raúl	Castro	Archivista	40
321	Lucía	Díaz	Encargado de Sucursal	3
322	Andrés	Ramírez	Archivista	384
323	Fernanda	Gómez	Coordinador de Acervo	239
324	Natalia	Silva	Archivista	65
325	Laura	Vega	Catalogador	353
326	Rosa	Vargas	Encargado de Sucursal	213
327	Raúl	Medina	Auxiliar de Préstamos	239
328	Miguel	Vega	Catalogador	27
329	Tomás	Torres	Bibliotecario	439
330	Gabriela	Díaz	Bibliotecario	123
331	Fernando	Vega	Auxiliar de Préstamos	358
332	Sofía	Díaz	Recepcionista	205
333	Miguel	Cruz	Archivista	250
334	Verónica	Ortiz	Auxiliar de Préstamos	395
335	Sergio	Morales	Coordinador de Acervo	168
336	Óscar	Flores	Recepcionista	327
337	Lucía	López	Archivista	450
338	Emilio	Sánchez	Bibliotecario	146
339	Raúl	Cortés	Archivista	231
340	Roberto	Luna	Auxiliar de Préstamos	210
341	Valeria	Luna	Bibliotecario	110
342	Roberto	Cortés	Recepcionista	292
343	Paola	Gómez	Encargado de Sucursal	221
344	Elena	Morales	Archivista	24
345	Natalia	Navarro	Archivista	261
346	Alejandro	Vargas	Archivista	235
347	Rosa	Ramos	Coordinador de Acervo	296
348	Laura	Luna	Auxiliar de Sala	321
349	Jorge	Soto	Archivista	293
350	Julia	Rojas	Coordinador de Acervo	385
351	Adriana	Herrera	Bibliotecario	211
352	Camila	Cruz	Recepcionista	430
353	Laura	Campos	Archivista	17
354	Roberto	Morales	Auxiliar de Préstamos	43
355	José	Cruz	Archivista	63
356	Patricia	Fuentes	Auxiliar de Sala	440
357	Natalia	Flores	Bibliotecario	221
358	Ricardo	Vega	Coordinador de Acervo	65
359	Rosa	Soto	Auxiliar de Sala	71
360	Rosa	Torres	Auxiliar de Sala	412
361	Jorge	Silva	Encargado de Sucursal	113
362	Daniela	Ramírez	Archivista	246
363	Carmen	Rojas	Auxiliar de Sala	138
364	Héctor	Ramos	Encargado de Sucursal	365
365	Sergio	Silva	Bibliotecario	64
366	Rosa	Mendoza	Auxiliar de Préstamos	325
367	María	Rojas	Auxiliar de Préstamos	325
368	Diego	Medina	Bibliotecario	275
369	Óscar	Salazar	Recepcionista	167
370	Emilio	Domínguez	Archivista	76
371	Daniela	Fuentes	Recepcionista	422
372	Ana	Silva	Bibliotecario	194
373	Fernanda	Pérez	Bibliotecario	194
374	Ana	Ramírez	Recepcionista	420
375	Sofía	Jiménez	Encargado de Sucursal	18
376	Iván	Jiménez	Auxiliar de Préstamos	112
377	Sofía	Castro	Bibliotecario	409
378	Diego	Guzmán	Encargado de Sucursal	391
379	Emilio	Ramírez	Coordinador de Acervo	191
380	Emilio	Aguilar	Encargado de Sucursal	439
381	Luis	Sánchez	Archivista	169
382	Raúl	González	Recepcionista	459
383	Ana	Reyes	Auxiliar de Sala	23
384	Fernando	Ramos	Archivista	169
385	Fernando	Torres	Recepcionista	343
386	Elena	Guzmán	Encargado de Sucursal	84
387	Jorge	Luna	Encargado de Sucursal	322
388	Carlos	Gómez	Auxiliar de Sala	253
389	Sergio	Jiménez	Auxiliar de Sala	448
390	Mariana	Ortiz	Archivista	247
391	Mariana	Salazar	Recepcionista	429
392	Raúl	Vargas	Auxiliar de Sala	416
393	Natalia	Martínez	Encargado de Sucursal	427
394	Verónica	Sánchez	Archivista	217
395	Alejandro	Herrera	Archivista	47
396	Mariana	Sánchez	Encargado de Sucursal	183
397	Natalia	Guzmán	Auxiliar de Préstamos	205
398	Lucía	Morales	Coordinador de Acervo	474
399	Valeria	Pérez	Encargado de Sucursal	371
400	Paola	González	Recepcionista	138
401	Gabriela	Pérez	Auxiliar de Préstamos	48
402	Andrés	Ramírez	Encargado de Sucursal	429
403	Luis	Castro	Auxiliar de Sala	1
404	Ricardo	Gutiérrez	Auxiliar de Sala	352
405	Julia	Torres	Catalogador	305
406	Ana	Vargas	Encargado de Sucursal	178
407	Diego	Flores	Bibliotecario	407
408	Roberto	Vargas	Recepcionista	409
409	Sofía	Ríos	Encargado de Sucursal	234
410	Laura	Reyes	Encargado de Sucursal	141
411	Camila	Flores	Coordinador de Acervo	228
412	Paola	Aguilar	Archivista	289
413	Luis	Herrera	Archivista	389
414	Gabriela	Cruz	Auxiliar de Sala	308
415	Raúl	Morales	Archivista	243
416	Daniela	Cruz	Coordinador de Acervo	498
417	Iván	Soto	Coordinador de Acervo	72
418	Diego	Cruz	Encargado de Sucursal	462
419	Héctor	Gutiérrez	Auxiliar de Préstamos	488
420	Roberto	Pérez	Coordinador de Acervo	246
421	Daniela	Luna	Auxiliar de Sala	314
422	Andrés	Castro	Recepcionista	67
423	Diego	Gómez	Encargado de Sucursal	28
424	Carmen	Ibarra	Auxiliar de Sala	195
425	Héctor	Hernández	Bibliotecario	116
426	Carmen	Díaz	Encargado de Sucursal	184
427	Adriana	Flores	Encargado de Sucursal	403
428	Carmen	Flores	Auxiliar de Préstamos	415
429	Óscar	Torres	Catalogador	183
430	Luis	Sánchez	Bibliotecario	200
431	Raúl	Mora	Catalogador	261
432	Fernando	Mora	Bibliotecario	429
433	Sofía	Ortiz	Auxiliar de Préstamos	307
434	Verónica	Rojas	Auxiliar de Préstamos	164
435	Carlos	Rojas	Encargado de Sucursal	133
436	Ana	Ramos	Bibliotecario	430
437	Luis	Rojas	Archivista	452
438	Diego	Díaz	Auxiliar de Préstamos	79
439	Natalia	Ortiz	Archivista	26
440	Fernanda	Jiménez	Auxiliar de Sala	455
441	José	Pérez	Recepcionista	96
442	Camila	Luna	Encargado de Sucursal	374
443	Fernando	Domínguez	Auxiliar de Sala	53
444	Héctor	Mora	Auxiliar de Préstamos	492
445	Julia	Sánchez	Auxiliar de Sala	14
446	Roberto	Gómez	Encargado de Sucursal	343
447	Carlos	Navarro	Coordinador de Acervo	149
448	Pablo	Ramírez	Recepcionista	385
449	Verónica	Mora	Encargado de Sucursal	123
450	María	Díaz	Bibliotecario	451
451	Ana	Hernández	Encargado de Sucursal	146
452	Gabriela	Vega	Recepcionista	181
453	Jorge	Domínguez	Auxiliar de Préstamos	243
454	Sergio	Gómez	Auxiliar de Sala	143
455	Fernanda	Campos	Recepcionista	192
456	Miguel	Cruz	Bibliotecario	139
457	Laura	Cortés	Catalogador	1
458	Sergio	Ibarra	Catalogador	469
459	Tomás	Vega	Catalogador	167
460	Mariana	Campos	Bibliotecario	362
461	Gabriela	Díaz	Encargado de Sucursal	35
462	Carmen	Silva	Auxiliar de Sala	496
463	Lucía	Ríos	Recepcionista	220
464	Ana	Díaz	Archivista	399
465	Pablo	Cruz	Auxiliar de Sala	3
466	Natalia	Pérez	Auxiliar de Préstamos	120
467	Iván	Cortés	Auxiliar de Préstamos	185
468	Tomás	Sánchez	Archivista	219
469	Adriana	Torres	Coordinador de Acervo	17
470	Daniela	Pérez	Coordinador de Acervo	172
471	Adriana	Silva	Recepcionista	32
472	María	Mora	Bibliotecario	152
473	Emilio	Fuentes	Auxiliar de Préstamos	428
474	Rosa	Herrera	Coordinador de Acervo	362
475	Andrés	Vargas	Recepcionista	236
476	Natalia	Torres	Catalogador	133
477	Miguel	Soto	Catalogador	275
478	Laura	Castro	Catalogador	211
479	Camila	Ortiz	Auxiliar de Préstamos	79
480	Julia	Campos	Coordinador de Acervo	26
481	Emilio	Luna	Bibliotecario	21
482	Roberto	Fuentes	Encargado de Sucursal	200
483	Camila	Ramírez	Auxiliar de Préstamos	285
484	Sofía	Herrera	Coordinador de Acervo	50
485	Andrés	Cortés	Archivista	495
486	Patricia	Herrera	Coordinador de Acervo	36
487	José	Reyes	Recepcionista	131
488	Verónica	Díaz	Coordinador de Acervo	206
489	Julia	Ibarra	Catalogador	25
490	Tomás	Ortiz	Bibliotecario	357
491	Óscar	Pérez	Auxiliar de Sala	142
492	Patricia	Cruz	Auxiliar de Préstamos	28
493	Mariana	Jiménez	Auxiliar de Préstamos	332
494	Sofía	Martínez	Bibliotecario	408
495	Rosa	Domínguez	Coordinador de Acervo	204
496	Adriana	González	Encargado de Sucursal	272
497	Hugo	Campos	Encargado de Sucursal	451
498	Iván	Silva	Encargado de Sucursal	318
499	Jorge	Martínez	Recepcionista	215
500	Valeria	Soto	Recepcionista	357
501	Ricardo	González	Archivista	435
502	José	Mendoza	Auxiliar de Préstamos	145
503	Héctor	Gómez	Catalogador	248
504	Sergio	Navarro	Bibliotecario	326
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
12	Historia de la Astronomía	1999	978-5000015838	12	172	147	389
14	Fundamentos de la Astronomía	1980	978-5000031676	5	416	166	104
17	Guía práctica de la Astronomía	1918	978-5000055433	7	112	249	137
19	Ensayos sobre la Astronomía	1940	978-5000071271	9	207	180	301
22	Historia de el Álgebra	1975	978-5000095028	8	72	329	157
25	Los secretos de el Álgebra	1912	978-5000118785	8	115	371	379
26	Crónicas de el Álgebra	1951	978-5000126704	12	297	38	477
27	Guía práctica de el Álgebra	1975	978-5000134623	8	142	100	23
28	Principios de el Álgebra	2011	978-5000142542	7	493	266	15
29	Ensayos sobre el Álgebra	1918	978-5000150461	5	358	102	69
30	Atlas de el Álgebra	1929	978-5000158380	7	267	62	432
35	Los secretos de la Geometría	1935	978-5000197975	10	444	204	175
36	Crónicas de la Geometría	1996	978-5000205894	11	352	73	130
37	Guía práctica de la Geometría	1903	978-5000213813	11	498	172	437
38	Principios de la Geometría	1959	978-5000221732	8	289	274	33
39	Ensayos sobre la Geometría	1988	978-5000229651	9	199	119	149
40	Atlas de la Geometría	2005	978-5000237570	11	300	403	495
43	Manual de la Química Orgánica	1969	978-5000261327	11	228	344	12
44	Fundamentos de la Química Orgánica	2020	978-5000269246	5	73	311	465
45	Los secretos de la Química Orgánica	1987	978-5000277165	9	431	29	202
46	Crónicas de la Química Orgánica	2019	978-5000285084	7	112	72	304
47	Guía práctica de la Química Orgánica	2018	978-5000293003	9	506	43	489
49	Ensayos sobre la Química Orgánica	1995	978-5000308841	12	208	77	135
50	Atlas de la Química Orgánica	1916	978-5000316760	8	67	428	17
52	Historia de la Genética	1970	978-5000332598	8	131	464	68
53	Manual de la Genética	1916	978-5000340517	12	299	246	499
55	Los secretos de la Genética	2012	978-5000356355	8	404	104	316
56	Crónicas de la Genética	2006	978-5000364274	5	143	368	465
57	Guía práctica de la Genética	1922	978-5000372193	8	304	38	461
58	Principios de la Genética	1939	978-5000380112	11	59	426	334
59	Ensayos sobre la Genética	1941	978-5000388031	7	478	427	247
60	Atlas de la Genética	1949	978-5000395950	8	415	388	448
62	Historia de la Ecología	2009	978-5000411788	11	469	151	384
66	Crónicas de la Ecología	1923	978-5000443464	5	374	293	138
67	Guía práctica de la Ecología	1907	978-5000451383	6	240	432	489
68	Principios de la Ecología	2015	978-5000459302	10	279	109	396
69	Ensayos sobre la Ecología	1916	978-5000467221	5	316	279	260
70	Atlas de la Ecología	1973	978-5000475140	5	477	399	129
71	Introducción a la Psicología Social	1959	978-5000483059	5	480	62	466
72	Historia de la Psicología Social	2003	978-5000490978	8	21	86	88
73	Manual de la Psicología Social	1997	978-5000498897	10	37	263	250
74	Fundamentos de la Psicología Social	2014	978-5000506816	9	276	421	20
76	Crónicas de la Psicología Social	2003	978-5000522654	6	373	465	383
79	Ensayos sobre la Psicología Social	1928	978-5000546411	6	460	91	37
80	Atlas de la Psicología Social	1985	978-5000554330	9	340	194	377
81	Introducción a la Filosofía Antigua	1915	978-5000562249	6	156	336	271
84	Fundamentos de la Filosofía Antigua	2004	978-5000586006	8	85	137	251
85	Los secretos de la Filosofía Antigua	1952	978-5000593925	8	62	138	367
86	Crónicas de la Filosofía Antigua	1972	978-5000601844	5	152	315	212
88	Principios de la Filosofía Antigua	1942	978-5000617682	10	85	38	32
89	Ensayos sobre la Filosofía Antigua	2000	978-5000625601	11	388	79	462
91	Introducción a la Economía Moderna	1908	978-5000641439	8	176	28	51
93	Manual de la Economía Moderna	1950	978-5000657277	12	389	106	175
95	Los secretos de la Economía Moderna	2018	978-5000673115	9	139	124	244
96	Crónicas de la Economía Moderna	2019	978-5000681034	7	131	144	334
97	Guía práctica de la Economía Moderna	1990	978-5000688953	6	371	467	322
98	Principios de la Economía Moderna	1945	978-5000696872	7	441	497	474
100	Atlas de la Economía Moderna	2009	978-5000712710	6	425	125	24
102	Historia de el Derecho Civil	2006	978-5000728548	5	164	283	135
103	Manual de el Derecho Civil	1996	978-5000736467	8	273	386	248
105	Los secretos de el Derecho Civil	1913	978-5000752305	6	139	93	71
106	Crónicas de el Derecho Civil	1970	978-5000760224	7	444	245	137
107	Guía práctica de el Derecho Civil	1986	978-5000768143	6	219	191	116
108	Principios de el Derecho Civil	1913	978-5000776062	6	325	46	373
112	Historia de la Pintura	1943	978-5000807738	5	255	281	402
113	Manual de la Pintura	1968	978-5000815657	10	70	410	358
114	Fundamentos de la Pintura	2010	978-5000823576	12	408	114	239
115	Los secretos de la Pintura	1914	978-5000831495	8	309	204	424
116	Crónicas de la Pintura	1949	978-5000839414	11	233	14	115
118	Principios de la Pintura	1907	978-5000855252	5	119	173	172
120	Atlas de la Pintura	1938	978-5000871090	12	50	454	443
121	Introducción a la Música Barroca	2003	978-5000879009	6	227	261	356
123	Manual de la Música Barroca	1971	978-5000894847	12	439	414	121
126	Crónicas de la Música Barroca	1900	978-5000918604	9	163	6	335
127	Guía práctica de la Música Barroca	1965	978-5000926523	6	351	100	137
128	Principios de la Música Barroca	1900	978-5000934442	11	400	354	43
129	Ensayos sobre la Música Barroca	1980	978-5000942361	7	112	69	265
131	Introducción a la Cocina Oaxaqueña	1917	978-5000958199	8	317	366	301
132	Historia de la Cocina Oaxaqueña	2004	978-5000966118	12	99	490	14
133	Manual de la Cocina Oaxaqueña	1985	978-5000974037	8	469	469	141
135	Los secretos de la Cocina Oaxaqueña	1966	978-5000989875	11	339	210	138
137	Guía práctica de la Cocina Oaxaqueña	1906	978-5001005713	6	412	245	459
139	Ensayos sobre la Cocina Oaxaqueña	2009	978-5001021551	5	455	292	126
140	Atlas de la Cocina Oaxaqueña	1901	978-5001029470	6	163	160	174
143	Manual de los Viajes en Tren	1932	978-5001053227	12	134	201	329
144	Fundamentos de los Viajes en Tren	1927	978-5001061146	5	412	182	137
146	Crónicas de los Viajes en Tren	1961	978-5001076984	9	412	314	273
148	Principios de los Viajes en Tren	1953	978-5001092822	5	124	473	495
149	Ensayos sobre los Viajes en Tren	1917	978-5001100741	12	318	133	410
152	Historia de la Poesía Mexicana	2001	978-5001124498	12	160	146	151
154	Fundamentos de la Poesía Mexicana	2010	978-5001140336	7	89	499	241
155	Los secretos de la Poesía Mexicana	1915	978-5001148255	8	212	237	338
157	Guía práctica de la Poesía Mexicana	1922	978-5001164093	10	226	5	385
158	Principios de la Poesía Mexicana	1977	978-5001172012	10	376	24	161
159	Ensayos sobre la Poesía Mexicana	1928	978-5001179931	5	80	65	448
160	Atlas de la Poesía Mexicana	1970	978-5001187850	6	287	157	499
161	Introducción a el Teatro Clásico	2009	978-5001195769	10	412	182	363
162	Historia de el Teatro Clásico	1954	978-5001203688	7	101	466	375
163	Manual de el Teatro Clásico	1976	978-5001211607	8	288	286	265
165	Los secretos de el Teatro Clásico	1928	978-5001227445	7	116	146	458
166	Crónicas de el Teatro Clásico	1918	978-5001235364	7	259	342	364
168	Principios de el Teatro Clásico	1981	978-5001251202	6	398	404	323
169	Ensayos sobre el Teatro Clásico	1943	978-5001259121	8	214	391	361
170	Atlas de el Teatro Clásico	2002	978-5001267040	9	114	186	195
171	Introducción a la Medicina Preventiva	1944	978-5001274959	7	372	447	366
172	Historia de la Medicina Preventiva	1909	978-5001282878	12	436	470	456
173	Manual de la Medicina Preventiva	1994	978-5001290797	5	283	136	466
174	Fundamentos de la Medicina Preventiva	1920	978-5001298716	11	452	328	206
175	Los secretos de la Medicina Preventiva	1983	978-5001306635	5	414	234	206
176	Crónicas de la Medicina Preventiva	1980	978-5001314554	8	387	77	133
178	Principios de la Medicina Preventiva	1950	978-5001330392	12	375	310	342
180	Atlas de la Medicina Preventiva	2003	978-5001346230	11	465	482	336
181	Introducción a la Ingeniería Civil	1950	978-5001354149	7	25	445	328
183	Manual de la Ingeniería Civil	2025	978-5001369987	5	330	201	479
184	Fundamentos de la Ingeniería Civil	1910	978-5001377906	9	290	180	20
188	Principios de la Ingeniería Civil	2022	978-5001409582	5	111	318	335
189	Ensayos sobre la Ingeniería Civil	2013	978-5001417501	6	278	461	404
190	Atlas de la Ingeniería Civil	1934	978-5001425420	9	407	178	421
192	Historia de la Pedagogía	1953	978-5001441258	12	388	357	259
193	Manual de la Pedagogía	2005	978-5001449177	12	205	422	111
194	Fundamentos de la Pedagogía	2012	978-5001457096	10	351	382	247
196	Crónicas de la Pedagogía	1945	978-5001472934	8	461	210	341
199	Ensayos sobre la Pedagogía	2020	978-5001496691	6	31	419	109
200	Atlas de la Pedagogía	1925	978-5001504610	7	293	217	187
204	Fundamentos de el Cuento Latinoamericano	1958	978-5001536286	6	357	177	443
205	Los secretos de el Cuento Latinoamericano	1981	978-5001544205	7	256	219	131
207	Guía práctica de el Cuento Latinoamericano	1962	978-5001560043	8	84	381	383
209	Ensayos sobre el Cuento Latinoamericano	1999	978-5001575881	7	478	83	20
210	Atlas de el Cuento Latinoamericano	2009	978-5001583800	12	331	114	113
211	Introducción a la Programación	1952	978-5001591719	9	245	139	265
214	Fundamentos de la Programación	1913	978-5001615476	6	394	368	216
215	Los secretos de la Programación	2021	978-5001623395	10	484	469	287
219	Ensayos sobre la Programación	1945	978-5001655071	5	203	14	303
220	Atlas de la Programación	1906	978-5001662990	11	407	467	167
221	Introducción a las Bases de Datos	1992	978-5001670909	10	213	150	226
222	Historia de las Bases de Datos	1963	978-5001678828	12	298	242	194
223	Manual de las Bases de Datos	2023	978-5001686747	11	420	290	288
224	Fundamentos de las Bases de Datos	2003	978-5001694666	8	201	428	62
225	Los secretos de las Bases de Datos	1930	978-5001702585	9	196	293	246
226	Crónicas de las Bases de Datos	1922	978-5001710504	7	348	200	421
227	Guía práctica de las Bases de Datos	1934	978-5001718423	10	262	440	242
228	Principios de las Bases de Datos	2007	978-5001726342	7	326	266	466
230	Atlas de las Bases de Datos	2009	978-5001742180	11	73	167	140
231	Introducción a las Redes de Computadoras	2010	978-5001750099	11	45	144	191
233	Manual de las Redes de Computadoras	1957	978-5001765937	5	407	282	465
234	Fundamentos de las Redes de Computadoras	1965	978-5001773856	8	49	490	477
235	Los secretos de las Redes de Computadoras	1921	978-5001781775	5	497	244	448
236	Crónicas de las Redes de Computadoras	1985	978-5001789694	5	236	146	152
241	Introducción a la Inteligencia Artificial	2002	978-5001829289	7	21	155	119
244	Fundamentos de la Inteligencia Artificial	1960	978-5001853046	11	259	394	140
245	Los secretos de la Inteligencia Artificial	1929	978-5001860965	8	16	177	193
246	Crónicas de la Inteligencia Artificial	2025	978-5001868884	5	331	463	50
247	Guía práctica de la Inteligencia Artificial	1913	978-5001876803	8	6	60	499
249	Ensayos sobre la Inteligencia Artificial	1932	978-5001892641	12	271	424	257
251	Introducción a la Ciberseguridad	1901	978-5001908479	9	188	29	188
252	Historia de la Ciberseguridad	1976	978-5001916398	5	448	365	92
253	Manual de la Ciberseguridad	1998	978-5001924317	8	23	191	300
254	Fundamentos de la Ciberseguridad	1977	978-5001932236	5	306	402	259
255	Los secretos de la Ciberseguridad	1988	978-5001940155	8	317	184	476
256	Crónicas de la Ciberseguridad	1977	978-5001948074	9	28	306	465
257	Guía práctica de la Ciberseguridad	1977	978-5001955993	5	337	124	291
259	Ensayos sobre la Ciberseguridad	1946	978-5001971831	5	92	18	18
260	Atlas de la Ciberseguridad	1922	978-5001979750	11	401	161	280
261	Introducción a la Revolución Mexicana	1969	978-5001987669	8	61	441	424
263	Manual de la Revolución Mexicana	2010	978-5002003507	7	483	456	280
265	Los secretos de la Revolución Mexicana	2000	978-5002019345	12	199	340	20
266	Crónicas de la Revolución Mexicana	1995	978-5002027264	12	489	254	194
267	Guía práctica de la Revolución Mexicana	1990	978-5002035183	6	123	479	405
268	Principios de la Revolución Mexicana	1967	978-5002043102	6	119	362	88
270	Atlas de la Revolución Mexicana	1900	978-5002058940	10	439	498	220
274	Fundamentos de el Imperio Romano	1903	978-5002090616	11	4	150	458
276	Crónicas de el Imperio Romano	1912	978-5002106454	6	316	332	375
277	Guía práctica de el Imperio Romano	1958	978-5002114373	7	490	247	398
278	Principios de el Imperio Romano	1971	978-5002122292	8	225	480	369
279	Ensayos sobre el Imperio Romano	2018	978-5002130211	10	244	219	180
280	Atlas de el Imperio Romano	1980	978-5002138130	8	370	97	370
281	Introducción a la Edad Media	1960	978-5002146049	8	478	156	411
282	Historia de la Edad Media	1928	978-5002153968	11	209	250	489
288	Principios de la Edad Media	1936	978-5002201482	5	171	432	357
289	Ensayos sobre la Edad Media	1919	978-5002209401	8	487	173	402
291	Introducción a la Segunda Guerra Mundial	1932	978-5002225239	10	88	247	242
293	Manual de la Segunda Guerra Mundial	2018	978-5002241077	10	285	123	449
294	Fundamentos de la Segunda Guerra Mundial	1915	978-5002248996	10	388	499	299
295	Los secretos de la Segunda Guerra Mundial	2001	978-5002256915	6	318	448	371
296	Crónicas de la Segunda Guerra Mundial	1913	978-5002264834	10	318	323	164
298	Principios de la Segunda Guerra Mundial	1958	978-5002280672	8	82	24	299
299	Ensayos sobre la Segunda Guerra Mundial	1950	978-5002288591	5	210	267	28
300	Atlas de la Segunda Guerra Mundial	2011	978-5002296510	12	267	22	394
301	Introducción a las Civilizaciones Antiguas	2003	978-5002304429	8	392	305	342
302	Historia de las Civilizaciones Antiguas	1908	978-5002312348	5	195	111	4
304	Fundamentos de las Civilizaciones Antiguas	1936	978-5002328186	10	56	268	499
306	Crónicas de las Civilizaciones Antiguas	2008	978-5002344024	6	430	54	207
307	Guía práctica de las Civilizaciones Antiguas	1979	978-5002351943	5	397	467	456
309	Ensayos sobre las Civilizaciones Antiguas	1975	978-5002367781	8	65	11	111
310	Atlas de las Civilizaciones Antiguas	1914	978-5002375700	9	422	395	240
393	Manual de la Danza	2021	978-5003032977	7	6	63	169
312	Historia de la Física Cuántica	1999	978-5002391538	11	41	86	397
313	Manual de la Física Cuántica	1983	978-5002399457	11	9	465	473
316	Crónicas de la Física Cuántica	2013	978-5002423214	6	333	255	7
319	Ensayos sobre la Física Cuántica	1939	978-5002446971	10	373	34	312
321	Introducción a la Termodinámica	1905	978-5002462809	6	313	403	188
322	Historia de la Termodinámica	1964	978-5002470728	12	9	38	72
325	Los secretos de la Termodinámica	1946	978-5002494485	8	61	462	84
326	Crónicas de la Termodinámica	2009	978-5002502404	5	232	312	401
327	Guía práctica de la Termodinámica	1985	978-5002510323	8	387	310	49
328	Principios de la Termodinámica	1969	978-5002518242	9	393	466	384
329	Ensayos sobre la Termodinámica	1909	978-5002526161	9	107	234	36
331	Introducción a la Oceanografía	1912	978-5002541999	9	47	15	57
332	Historia de la Oceanografía	1971	978-5002549918	6	148	465	285
334	Fundamentos de la Oceanografía	1958	978-5002565756	5	181	479	21
335	Los secretos de la Oceanografía	1936	978-5002573675	8	72	428	348
336	Crónicas de la Oceanografía	1921	978-5002581594	8	442	230	362
337	Guía práctica de la Oceanografía	1936	978-5002589513	5	401	232	203
338	Principios de la Oceanografía	2010	978-5002597432	10	76	339	324
340	Atlas de la Oceanografía	2004	978-5002613270	6	242	183	296
341	Introducción a la Geología	1960	978-5002621189	12	149	296	203
342	Historia de la Geología	2023	978-5002629108	12	337	361	149
343	Manual de la Geología	1957	978-5002637027	8	153	255	23
344	Fundamentos de la Geología	2012	978-5002644946	8	470	67	15
345	Los secretos de la Geología	1908	978-5002652865	11	319	110	347
346	Crónicas de la Geología	1928	978-5002660784	5	483	372	278
347	Guía práctica de la Geología	1937	978-5002668703	5	433	194	483
348	Principios de la Geología	1975	978-5002676622	11	49	57	325
350	Atlas de la Geología	2006	978-5002692460	5	235	8	61
352	Historia de la Meteorología	1962	978-5002708298	6	188	160	402
354	Fundamentos de la Meteorología	1969	978-5002724136	9	469	30	15
356	Crónicas de la Meteorología	1994	978-5002739974	11	142	404	189
357	Guía práctica de la Meteorología	2023	978-5002747893	12	153	370	398
359	Ensayos sobre la Meteorología	1929	978-5002763731	6	488	329	368
360	Atlas de la Meteorología	1926	978-5002771650	8	94	217	336
362	Historia de la Arquitectura	1903	978-5002787488	9	181	215	17
363	Manual de la Arquitectura	1966	978-5002795407	6	107	12	175
364	Fundamentos de la Arquitectura	2018	978-5002803326	7	373	468	432
366	Crónicas de la Arquitectura	1999	978-5002819164	7	123	105	99
367	Guía práctica de la Arquitectura	1975	978-5002827083	5	348	403	384
368	Principios de la Arquitectura	1947	978-5002835002	9	355	207	365
369	Ensayos sobre la Arquitectura	2016	978-5002842921	9	305	148	157
372	Historia de la Fotografía	1993	978-5002866678	6	218	23	171
374	Fundamentos de la Fotografía	2017	978-5002882516	7	417	347	183
375	Los secretos de la Fotografía	1992	978-5002890435	12	379	151	33
376	Crónicas de la Fotografía	1995	978-5002898354	7	399	463	8
377	Guía práctica de la Fotografía	2024	978-5002906273	8	321	195	321
379	Ensayos sobre la Fotografía	1908	978-5002922111	6	461	148	347
380	Atlas de la Fotografía	2008	978-5002930030	8	47	257	57
381	Introducción a el Cine	2006	978-5002937949	7	343	370	123
384	Fundamentos de el Cine	2000	978-5002961706	7	190	84	204
385	Los secretos de el Cine	1976	978-5002969625	6	214	160	301
386	Crónicas de el Cine	1988	978-5002977544	11	381	404	198
387	Guía práctica de el Cine	1925	978-5002985463	11	61	427	489
388	Principios de el Cine	1937	978-5002993382	8	104	156	306
389	Ensayos sobre el Cine	1939	978-5003001301	10	179	273	473
390	Atlas de el Cine	1912	978-5003009220	7	58	186	221
392	Historia de la Danza	2005	978-5003025058	5	73	56	207
394	Fundamentos de la Danza	1917	978-5003040896	6	243	136	186
395	Los secretos de la Danza	2003	978-5003048815	9	335	21	219
396	Crónicas de la Danza	1953	978-5003056734	11	381	361	293
397	Guía práctica de la Danza	2015	978-5003064653	5	67	273	314
398	Principios de la Danza	1909	978-5003072572	9	369	300	86
401	Introducción a la Escultura	1953	978-5003096329	12	295	201	273
403	Manual de la Escultura	1945	978-5003112167	10	47	367	310
405	Los secretos de la Escultura	1934	978-5003128005	12	256	234	170
406	Crónicas de la Escultura	1985	978-5003135924	11	387	374	319
407	Guía práctica de la Escultura	1988	978-5003143843	9	496	18	157
408	Principios de la Escultura	1915	978-5003151762	10	186	465	426
409	Ensayos sobre la Escultura	1924	978-5003159681	5	339	485	22
411	Introducción a la Mitología	1968	978-5003175519	11	293	426	351
413	Manual de la Mitología	1925	978-5003191357	6	3	417	339
416	Crónicas de la Mitología	1919	978-5003215114	10	399	313	295
419	Ensayos sobre la Mitología	2009	978-5003238871	10	429	370	425
422	Historia de la Lingüística	1987	978-5003262628	6	425	446	310
428	Principios de la Lingüística	1904	978-5003310142	6	34	341	98
429	Ensayos sobre la Lingüística	1940	978-5003318061	6	270	158	352
431	Introducción a la Sociología	1958	978-5003333899	7	435	35	113
433	Manual de la Sociología	1912	978-5003349737	5	99	180	339
434	Fundamentos de la Sociología	1921	978-5003357656	8	329	151	381
438	Principios de la Sociología	2012	978-5003389332	12	235	126	42
441	Introducción a la Antropología	1997	978-5003413089	11	124	247	374
442	Historia de la Antropología	1989	978-5003421008	9	213	345	352
443	Manual de la Antropología	1910	978-5003428927	12	489	487	366
444	Fundamentos de la Antropología	1964	978-5003436846	12	142	233	181
445	Los secretos de la Antropología	1946	978-5003444765	6	209	190	345
449	Ensayos sobre la Antropología	2001	978-5003476441	10	175	96	166
450	Atlas de la Antropología	1942	978-5003484360	6	89	385	352
451	Introducción a la Arqueología	1934	978-5003492279	5	318	279	101
452	Historia de la Arqueología	1985	978-5003500198	9	105	172	465
453	Manual de la Arqueología	1921	978-5003508117	7	221	329	64
455	Los secretos de la Arqueología	1950	978-5003523955	8	117	135	48
456	Crónicas de la Arqueología	1993	978-5003531874	7	32	71	155
458	Principios de la Arqueología	1929	978-5003547712	8	392	475	289
459	Ensayos sobre la Arqueología	1911	978-5003555631	7	184	29	163
460	Atlas de la Arqueología	1963	978-5003563550	8	230	287	401
463	Manual de la Nutrición	1943	978-5003587307	11	165	253	176
466	Crónicas de la Nutrición	1998	978-5003611064	5	222	383	205
469	Ensayos sobre la Nutrición	2015	978-5003634821	12	210	192	293
470	Atlas de la Nutrición	1922	978-5003642740	7	276	119	486
471	Introducción a el Deporte	1945	978-5003650659	7	227	402	312
476	Crónicas de el Deporte	2000	978-5003690254	5	370	412	74
477	Guía práctica de el Deporte	2021	978-5003698173	6	133	91	175
478	Principios de el Deporte	1906	978-5003706092	10	109	110	402
479	Ensayos sobre el Deporte	1936	978-5003714011	12	86	19	15
480	Atlas de el Deporte	2006	978-5003721930	6	369	332	305
481	Introducción a la Botánica	1975	978-5003729849	10	294	221	363
482	Historia de la Botánica	1978	978-5003737768	12	218	335	253
483	Manual de la Botánica	1985	978-5003745687	12	281	421	258
484	Fundamentos de la Botánica	1964	978-5003753606	8	305	327	237
485	Los secretos de la Botánica	1998	978-5003761525	12	106	51	282
487	Guía práctica de la Botánica	1928	978-5003777363	8	352	34	21
488	Principios de la Botánica	1937	978-5003785282	6	136	504	17
489	Ensayos sobre la Botánica	1980	978-5003793201	8	222	189	106
490	Atlas de la Botánica	2013	978-5003801120	10	155	421	430
491	Introducción a la Zoología	1905	978-5003809039	7	158	198	81
492	Historia de la Zoología	1952	978-5003816958	8	443	252	367
493	Manual de la Zoología	1987	978-5003824877	8	194	459	492
494	Fundamentos de la Zoología	1955	978-5003832796	10	267	463	170
495	Los secretos de la Zoología	2018	978-5003840715	12	331	451	245
497	Guía práctica de la Zoología	1996	978-5003856553	9	186	222	398
499	Ensayos sobre la Zoología	1986	978-5003872391	12	233	147	30
500	Atlas de la Zoología	2021	978-5003880310	12	441	42	301
501	Introducción a las Matemáticas Discretas	1917	978-5003888229	8	210	326	26
502	Historia de las Matemáticas Discretas	1928	978-5003896148	10	22	141	147
504	Fundamentos de las Matemáticas Discretas	1977	978-5003911986	9	173	276	381
505	Los secretos de las Matemáticas Discretas	1965	978-5003919905	11	180	349	181
506	Crónicas de las Matemáticas Discretas	1983	978-5003927824	12	233	376	212
507	Guía práctica de las Matemáticas Discretas	1972	978-5003935743	6	127	447	181
508	Principios de las Matemáticas Discretas	1942	978-5003943662	12	215	406	96
509	Ensayos sobre las Matemáticas Discretas	1948	978-5003951581	7	356	12	309
510	Atlas de las Matemáticas Discretas	1940	978-5003959500	6	185	115	97
11	Introducción a la Astronomía	2017	978-5000007919	4	224	38	423
13	Manual de la Astronomía	2007	978-5000023757	6	339	454	351
15	Los secretos de la Astronomía	1935	978-5000039595	7	202	426	296
16	Crónicas de la Astronomía	1955	978-5000047514	7	218	491	503
18	Principios de la Astronomía	1927	978-5000063352	8	400	66	70
20	Atlas de la Astronomía	1932	978-5000079190	4	321	369	326
21	Introducción a el Álgebra	2024	978-5000087109	7	24	67	67
23	Manual de el Álgebra	1946	978-5000102947	5	196	99	346
24	Fundamentos de el Álgebra	1976	978-5000110866	9	342	446	291
31	Introducción a la Geometría	2015	978-5000166299	8	453	427	288
32	Historia de la Geometría	1983	978-5000174218	6	54	483	423
33	Manual de la Geometría	1928	978-5000182137	9	459	251	145
34	Fundamentos de la Geometría	1909	978-5000190056	7	505	127	39
41	Introducción a la Química Orgánica	1965	978-5000245489	10	239	91	225
42	Historia de la Química Orgánica	1999	978-5000253408	8	139	65	452
48	Principios de la Química Orgánica	1996	978-5000300922	4	332	377	446
51	Introducción a la Genética	2024	978-5000324679	4	193	122	445
54	Fundamentos de la Genética	1944	978-5000348436	8	117	172	185
61	Introducción a la Ecología	1963	978-5000403869	10	344	369	162
63	Manual de la Ecología	1997	978-5000419707	10	339	230	448
64	Fundamentos de la Ecología	1949	978-5000427626	9	171	402	197
65	Los secretos de la Ecología	1925	978-5000435545	8	30	55	275
75	Los secretos de la Psicología Social	2020	978-5000514735	10	277	396	35
77	Guía práctica de la Psicología Social	1967	978-5000530573	9	307	470	372
78	Principios de la Psicología Social	1911	978-5000538492	11	437	174	61
82	Historia de la Filosofía Antigua	2007	978-5000570168	4	172	297	132
83	Manual de la Filosofía Antigua	2005	978-5000578087	7	17	416	150
87	Guía práctica de la Filosofía Antigua	1917	978-5000609763	10	280	227	221
90	Atlas de la Filosofía Antigua	1980	978-5000633520	8	391	474	447
92	Historia de la Economía Moderna	1951	978-5000649358	11	225	62	79
94	Fundamentos de la Economía Moderna	2009	978-5000665196	5	505	75	80
99	Ensayos sobre la Economía Moderna	1941	978-5000704791	6	436	470	358
101	Introducción a el Derecho Civil	2013	978-5000720629	8	117	450	136
104	Fundamentos de el Derecho Civil	1918	978-5000744386	8	198	226	421
109	Ensayos sobre el Derecho Civil	1960	978-5000783981	8	246	424	94
110	Atlas de el Derecho Civil	2000	978-5000791900	7	298	261	55
111	Introducción a la Pintura	2001	978-5000799819	9	201	19	434
117	Guía práctica de la Pintura	1979	978-5000847333	10	107	465	216
119	Ensayos sobre la Pintura	1952	978-5000863171	7	433	469	62
122	Historia de la Música Barroca	1992	978-5000886928	6	127	228	153
124	Fundamentos de la Música Barroca	1956	978-5000902766	8	172	490	116
125	Los secretos de la Música Barroca	1997	978-5000910685	11	120	454	280
130	Atlas de la Música Barroca	1954	978-5000950280	4	351	176	381
134	Fundamentos de la Cocina Oaxaqueña	1927	978-5000981956	11	329	82	134
136	Crónicas de la Cocina Oaxaqueña	1928	978-5000997794	5	264	483	207
138	Principios de la Cocina Oaxaqueña	1940	978-5001013632	10	276	479	236
141	Introducción a los Viajes en Tren	2003	978-5001037389	6	288	18	77
142	Historia de los Viajes en Tren	1962	978-5001045308	4	141	250	434
145	Los secretos de los Viajes en Tren	1986	978-5001069065	8	256	322	57
147	Guía práctica de los Viajes en Tren	1962	978-5001084903	4	328	473	377
150	Atlas de los Viajes en Tren	2000	978-5001108660	10	254	280	84
151	Introducción a la Poesía Mexicana	1974	978-5001116579	7	126	384	342
153	Manual de la Poesía Mexicana	2002	978-5001132417	6	420	62	239
156	Crónicas de la Poesía Mexicana	2010	978-5001156174	7	357	384	129
164	Fundamentos de el Teatro Clásico	2005	978-5001219526	9	301	165	40
167	Guía práctica de el Teatro Clásico	1967	978-5001243283	7	393	225	432
177	Guía práctica de la Medicina Preventiva	2010	978-5001322473	5	296	1	43
179	Ensayos sobre la Medicina Preventiva	2014	978-5001338311	10	411	191	376
182	Historia de la Ingeniería Civil	1965	978-5001362068	9	199	490	190
185	Los secretos de la Ingeniería Civil	2014	978-5001385825	6	121	150	206
186	Crónicas de la Ingeniería Civil	1994	978-5001393744	6	309	249	148
187	Guía práctica de la Ingeniería Civil	2000	978-5001401663	8	190	84	121
191	Introducción a la Pedagogía	1989	978-5001433339	4	397	357	233
195	Los secretos de la Pedagogía	1919	978-5001465015	5	87	420	288
197	Guía práctica de la Pedagogía	2014	978-5001480853	8	190	503	248
198	Principios de la Pedagogía	1949	978-5001488772	6	57	407	111
201	Introducción a el Cuento Latinoamericano	1997	978-5001512529	9	244	392	340
202	Historia de el Cuento Latinoamericano	1930	978-5001520448	7	385	504	339
203	Manual de el Cuento Latinoamericano	1926	978-5001528367	8	303	377	133
206	Crónicas de el Cuento Latinoamericano	1985	978-5001552124	5	77	191	153
208	Principios de el Cuento Latinoamericano	2003	978-5001567962	4	293	296	103
212	Historia de la Programación	2007	978-5001599638	6	269	468	169
213	Manual de la Programación	1913	978-5001607557	7	209	80	353
216	Crónicas de la Programación	1944	978-5001631314	11	230	359	242
217	Guía práctica de la Programación	1967	978-5001639233	6	223	453	16
218	Principios de la Programación	1970	978-5001647152	6	214	443	12
229	Ensayos sobre las Bases de Datos	2018	978-5001734261	6	321	136	466
232	Historia de las Redes de Computadoras	2020	978-5001758018	7	373	192	112
237	Guía práctica de las Redes de Computadoras	1931	978-5001797613	7	157	141	90
238	Principios de las Redes de Computadoras	1965	978-5001805532	5	322	24	236
239	Ensayos sobre las Redes de Computadoras	1953	978-5001813451	9	328	178	316
240	Atlas de las Redes de Computadoras	1951	978-5001821370	7	402	33	346
242	Historia de la Inteligencia Artificial	1941	978-5001837208	9	253	319	211
243	Manual de la Inteligencia Artificial	1948	978-5001845127	8	475	186	398
248	Principios de la Inteligencia Artificial	1914	978-5001884722	9	461	390	473
250	Atlas de la Inteligencia Artificial	1906	978-5001900560	9	153	404	328
258	Principios de la Ciberseguridad	1982	978-5001963912	11	279	233	154
262	Historia de la Revolución Mexicana	1997	978-5001995588	4	417	261	469
264	Fundamentos de la Revolución Mexicana	1931	978-5002011426	9	321	312	239
269	Ensayos sobre la Revolución Mexicana	1929	978-5002051021	10	85	316	431
271	Introducción a el Imperio Romano	1989	978-5002066859	7	348	481	450
272	Historia de el Imperio Romano	1925	978-5002074778	9	20	310	32
273	Manual de el Imperio Romano	1924	978-5002082697	10	188	114	473
275	Los secretos de el Imperio Romano	1984	978-5002098535	6	162	237	162
283	Manual de la Edad Media	1969	978-5002161887	7	213	9	317
284	Fundamentos de la Edad Media	1979	978-5002169806	9	173	16	93
285	Los secretos de la Edad Media	1993	978-5002177725	7	243	227	427
286	Crónicas de la Edad Media	1936	978-5002185644	6	433	482	445
287	Guía práctica de la Edad Media	1913	978-5002193563	4	62	359	346
290	Atlas de la Edad Media	2014	978-5002217320	5	424	415	416
292	Historia de la Segunda Guerra Mundial	1954	978-5002233158	7	237	202	402
297	Guía práctica de la Segunda Guerra Mundial	1951	978-5002272753	4	158	255	427
303	Manual de las Civilizaciones Antiguas	1954	978-5002320267	5	166	98	474
305	Los secretos de las Civilizaciones Antiguas	1956	978-5002336105	4	126	276	122
308	Principios de las Civilizaciones Antiguas	1990	978-5002359862	8	120	194	103
311	Introducción a la Física Cuántica	1923	978-5002383619	9	148	287	139
314	Fundamentos de la Física Cuántica	1912	978-5002407376	3	237	113	336
315	Los secretos de la Física Cuántica	1978	978-5002415295	11	163	423	338
317	Guía práctica de la Física Cuántica	1932	978-5002431133	4	49	489	118
318	Principios de la Física Cuántica	1950	978-5002439052	5	331	179	92
320	Atlas de la Física Cuántica	1950	978-5002454890	6	275	356	135
323	Manual de la Termodinámica	1947	978-5002478647	6	317	206	400
324	Fundamentos de la Termodinámica	1967	978-5002486566	5	196	42	242
330	Atlas de la Termodinámica	1927	978-5002534080	4	492	218	491
333	Manual de la Oceanografía	1966	978-5002557837	7	408	392	27
339	Ensayos sobre la Oceanografía	1916	978-5002605351	6	167	471	104
349	Ensayos sobre la Geología	1992	978-5002684541	6	64	401	149
351	Introducción a la Meteorología	1908	978-5002700379	8	106	272	148
353	Manual de la Meteorología	1927	978-5002716217	6	269	367	410
355	Los secretos de la Meteorología	2008	978-5002732055	6	275	303	307
358	Principios de la Meteorología	1973	978-5002755812	5	487	375	131
361	Introducción a la Arquitectura	2025	978-5002779569	4	177	350	328
365	Los secretos de la Arquitectura	1946	978-5002811245	10	280	197	190
370	Atlas de la Arquitectura	1952	978-5002850840	6	226	410	386
371	Introducción a la Fotografía	1919	978-5002858759	10	328	272	117
373	Manual de la Fotografía	2005	978-5002874597	4	317	1	393
378	Principios de la Fotografía	1906	978-5002914192	4	68	299	184
382	Historia de el Cine	1915	978-5002945868	8	376	492	387
383	Manual de el Cine	1933	978-5002953787	7	18	63	266
391	Introducción a la Danza	1948	978-5003017139	7	126	109	211
399	Ensayos sobre la Danza	1972	978-5003080491	5	57	72	94
400	Atlas de la Danza	2004	978-5003088410	6	275	75	429
402	Historia de la Escultura	1925	978-5003104248	7	124	420	419
404	Fundamentos de la Escultura	1918	978-5003120086	4	494	202	380
410	Atlas de la Escultura	2016	978-5003167600	9	151	199	163
412	Historia de la Mitología	1924	978-5003183438	5	192	66	154
414	Fundamentos de la Mitología	1957	978-5003199276	6	281	166	3
415	Los secretos de la Mitología	1966	978-5003207195	10	441	357	310
417	Guía práctica de la Mitología	1934	978-5003223033	6	323	246	202
418	Principios de la Mitología	1949	978-5003230952	11	230	376	318
420	Atlas de la Mitología	1912	978-5003246790	10	472	413	144
421	Introducción a la Lingüística	2024	978-5003254709	7	410	333	437
423	Manual de la Lingüística	1958	978-5003270547	5	163	157	220
424	Fundamentos de la Lingüística	2009	978-5003278466	3	135	421	26
425	Los secretos de la Lingüística	1977	978-5003286385	7	383	67	478
426	Crónicas de la Lingüística	1951	978-5003294304	9	309	174	343
427	Guía práctica de la Lingüística	1930	978-5003302223	11	17	95	5
430	Atlas de la Lingüística	2007	978-5003325980	9	178	6	463
432	Historia de la Sociología	1973	978-5003341818	10	483	67	370
435	Los secretos de la Sociología	2017	978-5003365575	6	362	50	74
436	Crónicas de la Sociología	2007	978-5003373494	11	182	308	297
437	Guía práctica de la Sociología	1914	978-5003381413	9	172	463	397
439	Ensayos sobre la Sociología	1957	978-5003397251	11	384	58	369
440	Atlas de la Sociología	1994	978-5003405170	7	458	454	334
446	Crónicas de la Antropología	1992	978-5003452684	6	136	324	94
447	Guía práctica de la Antropología	1918	978-5003460603	8	79	269	21
448	Principios de la Antropología	1972	978-5003468522	6	173	415	376
454	Fundamentos de la Arqueología	2018	978-5003516036	8	231	13	359
457	Guía práctica de la Arqueología	1907	978-5003539793	6	315	306	207
461	Introducción a la Nutrición	1974	978-5003571469	11	311	243	484
462	Historia de la Nutrición	1940	978-5003579388	9	347	88	266
464	Fundamentos de la Nutrición	1901	978-5003595226	11	249	408	414
465	Los secretos de la Nutrición	1975	978-5003603145	4	418	347	439
467	Guía práctica de la Nutrición	1980	978-5003618983	8	243	239	221
468	Principios de la Nutrición	1965	978-5003626902	10	63	72	131
472	Historia de el Deporte	1974	978-5003658578	9	225	47	485
473	Manual de el Deporte	2002	978-5003666497	8	502	191	282
474	Fundamentos de el Deporte	1932	978-5003674416	6	402	30	499
475	Los secretos de el Deporte	1935	978-5003682335	4	22	458	328
486	Crónicas de la Botánica	1967	978-5003769444	5	349	341	102
496	Crónicas de la Zoología	1939	978-5003848634	8	339	333	228
498	Principios de la Zoología	1914	978-5003864472	4	152	377	459
503	Manual de las Matemáticas Discretas	1969	978-5003904067	3	409	19	304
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
11	365
12	309
13	290
14	315
15	479
16	312
17	415
18	419
19	92
20	68
21	174
22	488
23	53
24	476
25	166
26	95
27	317
28	176
29	200
30	101
31	389
32	10
33	292
34	208
35	43
36	506
37	425
38	391
39	337
40	364
41	186
42	231
43	57
44	328
45	476
46	345
47	467
48	200
49	120
50	290
51	492
52	448
53	121
54	461
55	364
56	208
57	377
58	233
59	459
60	203
61	417
62	141
63	349
64	436
65	261
66	333
67	311
68	489
69	394
70	443
71	365
72	162
73	428
74	16
75	36
76	391
77	7
78	168
79	45
80	351
81	192
82	78
83	420
84	23
85	441
86	232
87	64
88	196
89	241
90	450
91	238
92	321
93	63
94	124
95	465
96	12
97	104
98	469
99	432
100	16
101	434
102	432
103	186
104	275
105	136
106	236
107	262
108	249
109	369
110	309
111	276
112	378
113	146
114	234
115	161
116	440
117	14
118	62
119	205
120	470
121	345
122	91
123	262
124	45
125	376
126	101
127	181
128	277
129	134
130	387
131	88
132	274
133	191
134	385
135	115
136	453
137	98
138	386
139	30
140	204
141	441
142	314
143	454
144	237
145	397
146	337
147	106
148	83
149	154
150	163
151	486
152	189
153	61
154	432
155	33
156	329
157	314
158	184
159	494
160	467
161	257
162	146
163	119
164	227
165	6
166	77
167	34
168	317
169	5
170	247
171	447
172	265
173	144
174	259
175	350
176	63
177	456
178	369
179	9
180	315
181	491
182	343
183	296
184	240
185	86
186	327
187	327
188	377
189	234
190	472
191	10
192	313
193	441
194	493
195	352
196	177
197	118
198	170
199	267
200	446
201	374
202	274
203	118
204	421
205	294
206	469
207	233
208	79
209	179
210	46
211	460
212	246
213	497
214	354
215	479
216	424
217	355
218	357
219	381
220	375
221	508
222	508
223	385
224	109
225	40
226	397
227	479
228	75
229	98
230	106
231	156
232	459
233	114
234	78
235	495
236	384
237	428
238	123
239	142
240	148
241	117
242	423
243	191
244	404
245	237
246	333
247	390
248	456
249	293
250	70
251	37
252	288
253	347
254	52
255	139
256	291
257	258
258	185
259	52
260	194
261	361
262	102
263	356
264	337
265	408
266	88
267	37
268	354
269	73
270	100
271	431
272	435
273	22
274	51
275	415
276	186
277	177
278	466
279	131
280	297
281	234
282	457
283	374
284	460
285	114
286	154
287	356
288	88
289	326
290	159
291	204
292	299
293	274
294	396
295	70
296	42
297	28
298	46
299	125
300	136
301	279
302	436
303	171
304	175
305	444
306	366
307	12
308	398
309	267
310	23
311	42
393	384
312	172
313	508
314	97
315	361
316	224
317	83
318	145
319	447
320	407
321	160
322	131
323	322
324	351
325	465
326	16
327	284
328	31
329	458
330	94
331	106
332	53
333	159
334	129
335	500
336	193
337	267
338	338
339	297
340	91
341	232
342	356
343	280
344	189
345	226
346	439
347	230
348	265
349	84
350	337
351	505
352	310
353	181
354	152
355	445
356	14
357	224
358	60
359	89
360	505
361	369
362	503
363	164
364	492
365	436
366	255
367	346
368	90
369	54
370	222
371	507
372	298
373	421
374	50
375	227
376	153
377	330
378	121
379	488
380	205
381	468
382	485
383	125
384	239
385	6
386	373
387	467
388	124
389	249
390	452
391	359
392	142
394	265
395	16
396	299
397	185
398	309
399	341
400	377
401	243
402	412
403	263
404	273
405	15
406	486
407	257
408	140
409	210
410	374
411	329
412	433
413	322
414	286
415	110
416	105
417	313
418	273
419	114
420	119
421	420
422	244
423	254
424	4
425	466
426	451
427	479
428	85
429	383
430	300
431	207
432	94
433	396
434	80
435	319
436	115
437	446
438	392
439	42
440	64
441	237
442	83
443	318
444	406
445	503
446	1
447	27
448	52
449	495
450	329
451	275
452	169
453	135
454	495
455	366
456	61
457	384
458	201
459	190
460	434
461	330
462	238
463	478
464	79
465	367
466	328
467	194
468	384
469	209
470	275
471	411
472	318
473	323
474	256
475	377
476	220
477	80
478	268
479	243
480	500
481	239
482	380
483	299
484	4
485	491
486	139
487	264
488	138
489	108
490	403
491	483
492	400
493	102
494	123
495	87
496	321
497	369
498	116
499	428
500	13
501	235
502	24
503	65
504	497
505	348
506	263
507	37
508	323
509	475
510	88
12	189
14	144
16	241
18	403
20	213
22	266
24	60
26	469
28	452
30	188
32	380
34	467
36	321
38	246
40	284
42	507
44	315
46	45
48	277
50	136
52	288
54	180
56	124
58	319
60	8
62	163
64	315
66	344
68	425
70	36
72	316
74	459
76	124
78	55
80	177
82	316
84	269
86	23
88	19
90	407
92	132
94	233
96	451
98	216
100	50
102	140
104	262
106	417
108	493
110	208
112	406
114	162
116	360
118	494
120	62
122	28
124	422
126	115
128	115
130	298
132	506
134	45
136	361
138	488
140	469
142	468
144	199
146	168
148	245
150	239
152	192
154	161
156	489
158	277
160	9
162	215
164	183
166	358
168	424
170	301
172	184
174	467
176	496
178	129
180	331
182	118
184	260
186	318
188	168
190	425
192	113
194	148
196	18
198	501
200	394
202	498
204	501
206	291
208	86
210	131
212	406
214	139
216	461
218	68
220	401
222	427
224	357
226	32
228	149
230	163
232	277
234	66
236	336
238	226
240	322
242	73
244	225
246	238
248	373
250	476
252	145
254	190
256	162
258	396
260	481
262	95
264	288
266	277
268	228
270	276
272	106
274	99
276	401
278	179
280	344
282	69
284	475
286	366
288	426
290	361
292	126
294	182
296	103
298	480
300	254
302	97
304	444
306	120
308	101
310	398
393	478
313	400
315	169
317	113
319	273
321	371
323	147
325	387
327	275
329	308
331	497
333	383
335	233
337	144
339	103
341	131
343	154
345	285
347	30
349	226
351	402
353	448
355	343
357	487
359	299
361	425
363	228
365	221
367	502
369	488
371	150
373	257
375	386
377	357
379	313
381	61
383	291
385	207
389	239
391	399
394	25
396	182
398	381
400	171
402	11
404	410
406	116
408	139
410	272
412	121
414	298
416	157
418	421
420	64
422	343
424	336
426	13
428	282
430	289
432	219
434	212
436	168
438	61
440	360
442	257
444	130
446	41
448	175
450	132
452	430
456	467
458	303
460	100
462	290
464	349
466	65
468	147
470	358
472	488
474	75
476	22
478	11
480	289
482	212
484	468
486	391
488	367
490	298
492	472
494	412
496	405
498	222
500	77
502	174
504	171
506	246
508	257
510	245
\.


--
-- Data for Name: multa; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.multa (id_multa, id_detalle, monto, motivo, fecha_generacion, estado_pago) FROM stdin;
2	6	45.00	Retraso de 3 día(s) en la devolución	2026-11-16	Pagada
1	5	40.00	Retraso de 4 día(s) en la devolución	2026-12-01	Pagada
3	12	299.52	Retraso de 18 día(s) en la devolución	2026-05-11	Pendiente
4	14	38.88	Retraso de 2 día(s) en la devolución	2026-05-24	Pendiente
5	16	389.60	Retraso de 16 día(s) en la devolución	2026-09-06	Pagada
6	18	274.60	Retraso de 20 día(s) en la devolución	2026-03-14	Pagada
7	20	206.50	Retraso de 10 día(s) en la devolución	2026-10-25	Condonada
8	22	51.03	Retraso de 7 día(s) en la devolución	2026-02-25	Pagada
9	24	25.61	Retraso de 1 día(s) en la devolución	2026-09-29	Pagada
10	26	362.70	Retraso de 15 día(s) en la devolución	2026-06-14	Pagada
11	28	228.00	Retraso de 12 día(s) en la devolución	2026-04-20	Pagada
12	30	362.55	Retraso de 15 día(s) en la devolución	2026-07-21	Pagada
13	32	26.32	Retraso de 2 día(s) en la devolución	2026-04-10	Pagada
14	34	354.20	Retraso de 20 día(s) en la devolución	2026-01-31	Pendiente
15	36	250.04	Retraso de 19 día(s) en la devolución	2026-08-22	Pagada
16	38	417.01	Retraso de 17 día(s) en la devolución	2026-02-14	Pagada
17	40	382.20	Retraso de 14 día(s) en la devolución	2026-11-05	Pagada
18	42	11.82	Retraso de 1 día(s) en la devolución	2026-03-23	Pendiente
19	44	116.24	Retraso de 8 día(s) en la devolución	2026-10-16	Condonada
20	46	46.23	Retraso de 3 día(s) en la devolución	2026-04-22	Pagada
21	48	14.83	Retraso de 1 día(s) en la devolución	2026-06-14	Pagada
22	50	90.70	Retraso de 10 día(s) en la devolución	2026-08-04	Pendiente
23	52	453.73	Retraso de 17 día(s) en la devolución	2026-11-03	Pagada
24	54	178.35	Retraso de 15 día(s) en la devolución	2026-06-21	Pagada
25	56	107.00	Retraso de 4 día(s) en la devolución	2026-09-29	Pagada
26	58	289.34	Retraso de 17 día(s) en la devolución	2026-03-30	Pagada
27	60	146.03	Retraso de 17 día(s) en la devolución	2026-01-11	Pendiente
28	62	212.16	Retraso de 16 día(s) en la devolución	2026-05-03	Pagada
29	64	72.65	Retraso de 5 día(s) en la devolución	2026-08-21	Pagada
30	66	291.36	Retraso de 12 día(s) en la devolución	2026-05-05	Pagada
31	68	40.98	Retraso de 3 día(s) en la devolución	2026-02-28	Pagada
32	70	237.49	Retraso de 11 día(s) en la devolución	2026-03-18	Condonada
33	72	71.19	Retraso de 9 día(s) en la devolución	2026-01-21	Condonada
34	74	300.60	Retraso de 18 día(s) en la devolución	2026-07-11	Pagada
35	76	150.48	Retraso de 9 día(s) en la devolución	2026-02-28	Pendiente
36	78	18.90	Retraso de 1 día(s) en la devolución	2026-08-24	Pagada
37	80	350.52	Retraso de 12 día(s) en la devolución	2026-05-19	Pagada
38	82	98.12	Retraso de 4 día(s) en la devolución	2026-10-18	Condonada
39	84	234.08	Retraso de 14 día(s) en la devolución	2026-06-13	Condonada
40	86	260.20	Retraso de 10 día(s) en la devolución	2026-07-18	Pagada
41	88	272.58	Retraso de 11 día(s) en la devolución	2026-01-11	Pagada
42	90	192.22	Retraso de 14 día(s) en la devolución	2026-05-13	Pagada
43	92	191.31	Retraso de 7 día(s) en la devolución	2026-01-28	Pagada
44	94	70.00	Retraso de 8 día(s) en la devolución	2026-09-17	Pagada
45	96	279.89	Retraso de 13 día(s) en la devolución	2026-09-05	Pagada
46	98	18.14	Retraso de 2 día(s) en la devolución	2026-05-07	Pendiente
47	100	508.40	Retraso de 20 día(s) en la devolución	2026-05-23	Pagada
48	102	247.66	Retraso de 14 día(s) en la devolución	2026-10-12	Pagada
49	104	444.40	Retraso de 20 día(s) en la devolución	2026-11-07	Pagada
50	106	68.46	Retraso de 6 día(s) en la devolución	2026-10-11	Pagada
51	108	34.04	Retraso de 2 día(s) en la devolución	2026-01-25	Condonada
52	110	11.36	Retraso de 2 día(s) en la devolución	2026-08-27	Pendiente
53	112	141.36	Retraso de 19 día(s) en la devolución	2026-04-04	Condonada
54	114	406.41	Retraso de 19 día(s) en la devolución	2026-06-30	Pagada
55	116	363.75	Retraso de 15 día(s) en la devolución	2026-10-14	Pagada
56	118	73.64	Retraso de 4 día(s) en la devolución	2026-02-06	Pagada
57	120	509.40	Retraso de 18 día(s) en la devolución	2026-08-25	Pagada
58	122	155.60	Retraso de 8 día(s) en la devolución	2026-09-22	Pagada
59	124	104.08	Retraso de 4 día(s) en la devolución	2026-07-22	Pagada
60	126	207.74	Retraso de 17 día(s) en la devolución	2026-04-11	Pendiente
61	128	491.94	Retraso de 18 día(s) en la devolución	2026-02-26	Pendiente
62	130	26.66	Retraso de 2 día(s) en la devolución	2026-02-22	Pagada
63	132	168.24	Retraso de 8 día(s) en la devolución	2026-07-14	Pagada
64	134	109.56	Retraso de 11 día(s) en la devolución	2026-04-17	Pagada
65	136	73.98	Retraso de 9 día(s) en la devolución	2026-05-18	Pagada
66	138	116.28	Retraso de 12 día(s) en la devolución	2026-02-07	Pagada
67	140	126.27	Retraso de 9 día(s) en la devolución	2026-03-13	Pagada
68	142	93.31	Retraso de 7 día(s) en la devolución	2026-06-03	Pagada
69	144	20.80	Retraso de 2 día(s) en la devolución	2026-03-30	Condonada
70	146	237.20	Retraso de 8 día(s) en la devolución	2026-05-25	Pendiente
71	148	140.40	Retraso de 15 día(s) en la devolución	2026-07-26	Condonada
72	150	176.89	Retraso de 7 día(s) en la devolución	2026-08-23	Pagada
73	152	54.64	Retraso de 4 día(s) en la devolución	2026-04-27	Condonada
74	154	106.38	Retraso de 9 día(s) en la devolución	2026-01-12	Pagada
75	156	186.62	Retraso de 14 día(s) en la devolución	2026-02-26	Pagada
76	158	17.12	Retraso de 2 día(s) en la devolución	2026-06-17	Pagada
77	160	288.00	Retraso de 16 día(s) en la devolución	2026-09-11	Pagada
78	162	251.55	Retraso de 15 día(s) en la devolución	2026-08-06	Pendiente
79	164	304.47	Retraso de 17 día(s) en la devolución	2026-07-02	Pagada
80	166	306.36	Retraso de 18 día(s) en la devolución	2026-02-12	Pagada
81	168	28.32	Retraso de 2 día(s) en la devolución	2026-06-24	Condonada
82	170	56.10	Retraso de 11 día(s) en la devolución	2026-04-02	Pagada
83	172	140.40	Retraso de 15 día(s) en la devolución	2026-07-04	Pagada
84	174	374.24	Retraso de 16 día(s) en la devolución	2026-03-05	Pagada
85	176	102.90	Retraso de 10 día(s) en la devolución	2026-01-21	Pendiente
86	178	120.35	Retraso de 5 día(s) en la devolución	2026-04-12	Pagada
87	180	124.83	Retraso de 9 día(s) en la devolución	2026-05-26	Pagada
88	182	51.22	Retraso de 2 día(s) en la devolución	2026-08-07	Pagada
89	184	100.32	Retraso de 6 día(s) en la devolución	2026-11-09	Pendiente
90	186	96.72	Retraso de 13 día(s) en la devolución	2026-02-21	Condonada
91	188	199.68	Retraso de 12 día(s) en la devolución	2026-04-17	Pagada
92	190	82.68	Retraso de 4 día(s) en la devolución	2026-04-19	Pagada
93	192	412.25	Retraso de 17 día(s) en la devolución	2026-06-15	Pagada
94	194	110.16	Retraso de 4 día(s) en la devolución	2026-05-08	Condonada
95	196	137.90	Retraso de 10 día(s) en la devolución	2026-06-04	Condonada
96	198	323.85	Retraso de 15 día(s) en la devolución	2026-02-20	Pagada
97	200	91.40	Retraso de 5 día(s) en la devolución	2026-10-01	Pendiente
98	202	184.66	Retraso de 14 día(s) en la devolución	2026-04-27	Condonada
99	204	245.88	Retraso de 18 día(s) en la devolución	2026-07-22	Pagada
100	206	150.67	Retraso de 19 día(s) en la devolución	2026-05-08	Condonada
101	208	126.35	Retraso de 5 día(s) en la devolución	2026-03-13	Pagada
102	210	228.96	Retraso de 12 día(s) en la devolución	2026-06-07	Pagada
103	212	286.26	Retraso de 13 día(s) en la devolución	2026-03-14	Pagada
104	214	138.32	Retraso de 13 día(s) en la devolución	2026-02-26	Pagada
105	216	71.70	Retraso de 10 día(s) en la devolución	2026-06-03	Pagada
106	218	16.53	Retraso de 3 día(s) en la devolución	2026-03-18	Pagada
107	220	24.66	Retraso de 2 día(s) en la devolución	2026-01-26	Pagada
108	222	268.38	Retraso de 18 día(s) en la devolución	2026-09-21	Condonada
109	224	244.40	Retraso de 20 día(s) en la devolución	2026-05-23	Pagada
110	226	226.94	Retraso de 14 día(s) en la devolución	2026-09-02	Pagada
111	228	146.63	Retraso de 11 día(s) en la devolución	2026-08-11	Pagada
112	230	259.09	Retraso de 13 día(s) en la devolución	2026-04-30	Pagada
113	232	183.80	Retraso de 20 día(s) en la devolución	2026-11-03	Pagada
114	234	52.00	Retraso de 4 día(s) en la devolución	2026-03-14	Pagada
115	236	49.75	Retraso de 5 día(s) en la devolución	2026-07-18	Condonada
116	238	218.56	Retraso de 16 día(s) en la devolución	2026-04-10	Condonada
117	240	138.69	Retraso de 9 día(s) en la devolución	2026-10-12	Pagada
118	242	53.73	Retraso de 3 día(s) en la devolución	2026-04-16	Pagada
119	244	8.79	Retraso de 1 día(s) en la devolución	2026-04-13	Pendiente
120	246	97.23	Retraso de 7 día(s) en la devolución	2026-05-14	Pendiente
121	248	589.20	Retraso de 20 día(s) en la devolución	2026-02-28	Pendiente
122	250	176.89	Retraso de 7 día(s) en la devolución	2026-03-24	Pagada
123	252	63.44	Retraso de 8 día(s) en la devolución	2026-08-13	Pagada
124	254	282.94	Retraso de 14 día(s) en la devolución	2026-10-23	Pagada
125	256	71.64	Retraso de 4 día(s) en la devolución	2026-09-29	Pagada
126	258	228.36	Retraso de 12 día(s) en la devolución	2026-08-19	Pendiente
127	260	291.78	Retraso de 18 día(s) en la devolución	2026-07-10	Pagada
128	262	66.88	Retraso de 4 día(s) en la devolución	2026-05-23	Pagada
129	264	30.21	Retraso de 3 día(s) en la devolución	2026-09-06	Pagada
130	266	140.67	Retraso de 9 día(s) en la devolución	2026-01-18	Condonada
131	268	437.28	Retraso de 16 día(s) en la devolución	2026-02-27	Pagada
132	270	82.16	Retraso de 4 día(s) en la devolución	2026-08-30	Pendiente
133	272	65.04	Retraso de 4 día(s) en la devolución	2026-07-03	Condonada
134	274	364.28	Retraso de 14 día(s) en la devolución	2026-08-21	Pagada
135	276	207.70	Retraso de 10 día(s) en la devolución	2026-09-09	Pagada
136	278	275.64	Retraso de 12 día(s) en la devolución	2026-05-18	Pagada
137	280	194.81	Retraso de 11 día(s) en la devolución	2026-05-27	Pagada
138	282	29.60	Retraso de 5 día(s) en la devolución	2026-10-24	Pagada
139	284	20.07	Retraso de 3 día(s) en la devolución	2026-03-04	Pendiente
140	286	311.74	Retraso de 13 día(s) en la devolución	2026-04-04	Pendiente
141	288	120.30	Retraso de 15 día(s) en la devolución	2026-03-27	Pagada
142	290	168.60	Retraso de 15 día(s) en la devolución	2026-02-13	Pagada
143	292	15.86	Retraso de 2 día(s) en la devolución	2026-01-15	Condonada
144	294	88.97	Retraso de 7 día(s) en la devolución	2026-05-22	Pagada
145	296	412.25	Retraso de 17 día(s) en la devolución	2026-11-08	Condonada
146	298	134.88	Retraso de 16 día(s) en la devolución	2026-07-29	Pagada
147	300	35.52	Retraso de 3 día(s) en la devolución	2026-04-28	Pagada
148	302	275.91	Retraso de 17 día(s) en la devolución	2026-05-05	Pagada
149	304	28.30	Retraso de 1 día(s) en la devolución	2026-03-17	Pagada
150	306	167.18	Retraso de 13 día(s) en la devolución	2026-10-21	Condonada
151	308	14.03	Retraso de 1 día(s) en la devolución	2026-06-23	Pagada
152	310	155.16	Retraso de 12 día(s) en la devolución	2026-10-11	Pagada
153	312	48.88	Retraso de 4 día(s) en la devolución	2026-04-08	Condonada
154	314	171.19	Retraso de 17 día(s) en la devolución	2026-06-26	Pagada
155	316	27.33	Retraso de 1 día(s) en la devolución	2026-03-05	Pagada
156	318	210.51	Retraso de 9 día(s) en la devolución	2026-06-07	Pagada
157	320	115.05	Retraso de 5 día(s) en la devolución	2026-04-30	Pagada
158	322	42.76	Retraso de 2 día(s) en la devolución	2026-05-10	Condonada
159	324	62.46	Retraso de 6 día(s) en la devolución	2026-09-12	Pagada
160	326	90.18	Retraso de 6 día(s) en la devolución	2026-10-07	Pendiente
161	328	103.62	Retraso de 6 día(s) en la devolución	2026-10-03	Condonada
162	330	432.31	Retraso de 17 día(s) en la devolución	2026-07-10	Pagada
163	332	7.44	Retraso de 1 día(s) en la devolución	2026-10-06	Pendiente
164	334	253.92	Retraso de 12 día(s) en la devolución	2026-06-10	Pagada
165	336	28.40	Retraso de 5 día(s) en la devolución	2026-10-31	Pagada
166	338	66.04	Retraso de 4 día(s) en la devolución	2026-03-01	Pagada
167	340	264.69	Retraso de 9 día(s) en la devolución	2026-06-09	Pagada
168	342	327.96	Retraso de 12 día(s) en la devolución	2026-08-27	Pagada
169	344	494.38	Retraso de 19 día(s) en la devolución	2026-02-07	Pagada
170	346	265.71	Retraso de 17 día(s) en la devolución	2026-09-27	Pagada
171	348	124.25	Retraso de 5 día(s) en la devolución	2026-04-12	Condonada
172	350	73.59	Retraso de 11 día(s) en la devolución	2026-04-24	Pagada
173	352	76.29	Retraso de 3 día(s) en la devolución	2026-02-01	Condonada
174	354	333.30	Retraso de 15 día(s) en la devolución	2026-02-04	Condonada
175	356	104.04	Retraso de 18 día(s) en la devolución	2026-02-07	Pagada
176	358	189.24	Retraso de 19 día(s) en la devolución	2026-07-17	Pagada
177	360	416.25	Retraso de 15 día(s) en la devolución	2026-03-09	Pagada
178	362	595.60	Retraso de 20 día(s) en la devolución	2026-06-13	Pagada
179	364	35.88	Retraso de 6 día(s) en la devolución	2026-01-08	Pagada
180	366	275.86	Retraso de 13 día(s) en la devolución	2026-06-14	Pagada
181	368	44.02	Retraso de 2 día(s) en la devolución	2026-03-28	Pagada
182	370	380.52	Retraso de 14 día(s) en la devolución	2026-08-04	Pagada
183	372	59.40	Retraso de 4 día(s) en la devolución	2026-02-10	Condonada
184	374	504.60	Retraso de 20 día(s) en la devolución	2026-04-20	Pagada
185	376	312.97	Retraso de 17 día(s) en la devolución	2026-09-25	Pagada
186	378	80.25	Retraso de 3 día(s) en la devolución	2026-04-07	Pagada
187	380	89.50	Retraso de 5 día(s) en la devolución	2026-01-06	Pagada
188	382	188.64	Retraso de 8 día(s) en la devolución	2026-09-07	Condonada
189	384	213.57	Retraso de 9 día(s) en la devolución	2026-09-28	Pendiente
190	386	20.64	Retraso de 4 día(s) en la devolución	2026-06-21	Pagada
191	388	238.68	Retraso de 18 día(s) en la devolución	2026-02-25	Pagada
192	390	80.84	Retraso de 4 día(s) en la devolución	2026-10-23	Condonada
193	392	318.42	Retraso de 18 día(s) en la devolución	2026-09-17	Pendiente
194	394	120.85	Retraso de 5 día(s) en la devolución	2026-02-21	Condonada
195	396	106.64	Retraso de 8 día(s) en la devolución	2026-09-05	Pagada
196	398	54.64	Retraso de 4 día(s) en la devolución	2026-05-29	Pagada
197	400	29.18	Retraso de 1 día(s) en la devolución	2026-04-14	Pagada
198	402	202.51	Retraso de 11 día(s) en la devolución	2026-03-15	Pagada
199	404	300.48	Retraso de 16 día(s) en la devolución	2026-08-22	Pagada
200	406	480.13	Retraso de 19 día(s) en la devolución	2026-11-16	Condonada
201	408	21.39	Retraso de 1 día(s) en la devolución	2026-04-12	Pendiente
202	410	70.17	Retraso de 3 día(s) en la devolución	2026-07-12	Pagada
203	412	197.50	Retraso de 10 día(s) en la devolución	2026-03-09	Pagada
204	414	468.01	Retraso de 17 día(s) en la devolución	2026-03-16	Pagada
205	416	431.64	Retraso de 18 día(s) en la devolución	2026-08-27	Pendiente
206	418	201.40	Retraso de 20 día(s) en la devolución	2026-02-03	Pagada
207	420	94.49	Retraso de 11 día(s) en la devolución	2026-03-04	Pendiente
208	422	17.50	Retraso de 2 día(s) en la devolución	2026-05-20	Pagada
209	424	184.24	Retraso de 14 día(s) en la devolución	2026-09-11	Pagada
210	426	71.04	Retraso de 12 día(s) en la devolución	2026-08-11	Pagada
211	428	94.80	Retraso de 10 día(s) en la devolución	2026-08-08	Pagada
212	430	206.73	Retraso de 9 día(s) en la devolución	2026-05-29	Pagada
213	432	110.48	Retraso de 8 día(s) en la devolución	2026-08-05	Pagada
214	434	128.05	Retraso de 5 día(s) en la devolución	2026-04-04	Pagada
215	436	330.59	Retraso de 13 día(s) en la devolución	2026-07-20	Pagada
216	438	263.16	Retraso de 9 día(s) en la devolución	2026-07-06	Pendiente
217	440	262.01	Retraso de 19 día(s) en la devolución	2026-08-01	Pagada
218	442	225.36	Retraso de 12 día(s) en la devolución	2026-10-15	Condonada
219	444	29.82	Retraso de 2 día(s) en la devolución	2026-06-05	Pagada
220	446	94.32	Retraso de 4 día(s) en la devolución	2026-03-02	Condonada
221	448	250.20	Retraso de 12 día(s) en la devolución	2026-09-30	Pagada
222	450	53.88	Retraso de 4 día(s) en la devolución	2026-07-23	Pendiente
223	452	54.90	Retraso de 9 día(s) en la devolución	2026-08-13	Pagada
224	454	108.79	Retraso de 11 día(s) en la devolución	2026-01-30	Pagada
225	456	125.10	Retraso de 6 día(s) en la devolución	2026-01-17	Condonada
226	458	305.25	Retraso de 11 día(s) en la devolución	2026-08-09	Pagada
227	460	173.40	Retraso de 6 día(s) en la devolución	2026-05-02	Condonada
228	462	78.12	Retraso de 6 día(s) en la devolución	2026-09-09	Pagada
229	464	114.45	Retraso de 15 día(s) en la devolución	2026-09-15	Condonada
230	466	212.20	Retraso de 10 día(s) en la devolución	2026-03-05	Pagada
231	468	138.06	Retraso de 6 día(s) en la devolución	2026-10-05	Pagada
232	470	129.85	Retraso de 5 día(s) en la devolución	2026-09-16	Condonada
233	472	151.98	Retraso de 17 día(s) en la devolución	2026-10-08	Pagada
234	474	124.38	Retraso de 6 día(s) en la devolución	2026-06-10	Pagada
235	476	198.80	Retraso de 8 día(s) en la devolución	2026-05-16	Pagada
236	478	148.17	Retraso de 11 día(s) en la devolución	2026-08-18	Pagada
237	480	47.40	Retraso de 5 día(s) en la devolución	2026-08-07	Pendiente
238	482	138.10	Retraso de 10 día(s) en la devolución	2026-02-03	Pagada
239	484	159.20	Retraso de 16 día(s) en la devolución	2026-03-21	Pagada
240	486	176.40	Retraso de 9 día(s) en la devolución	2026-01-12	Pagada
241	488	260.28	Retraso de 12 día(s) en la devolución	2026-07-25	Pendiente
242	490	184.05	Retraso de 9 día(s) en la devolución	2026-02-03	Pagada
243	492	268.50	Retraso de 15 día(s) en la devolución	2026-09-11	Pagada
244	494	384.12	Retraso de 18 día(s) en la devolución	2026-02-01	Pagada
245	496	262.01	Retraso de 19 día(s) en la devolución	2026-07-05	Pagada
246	498	224.48	Retraso de 16 día(s) en la devolución	2026-02-20	Pagada
247	500	45.09	Retraso de 3 día(s) en la devolución	2026-05-04	Pagada
248	502	99.65	Retraso de 5 día(s) en la devolución	2026-10-24	Pagada
249	504	357.48	Retraso de 18 día(s) en la devolución	2026-06-16	Pendiente
250	506	37.35	Retraso de 3 día(s) en la devolución	2026-04-03	Pagada
251	508	195.30	Retraso de 18 día(s) en la devolución	2026-07-01	Pendiente
252	510	93.56	Retraso de 4 día(s) en la devolución	2026-02-16	Condonada
253	512	219.96	Retraso de 18 día(s) en la devolución	2026-02-22	Pagada
254	514	208.16	Retraso de 8 día(s) en la devolución	2026-02-23	Pagada
255	516	94.12	Retraso de 4 día(s) en la devolución	2026-08-19	Pagada
256	518	42.49	Retraso de 7 día(s) en la devolución	2026-03-15	Condonada
257	520	404.32	Retraso de 16 día(s) en la devolución	2026-09-06	Pagada
258	522	145.80	Retraso de 20 día(s) en la devolución	2026-07-27	Pagada
259	524	194.52	Retraso de 12 día(s) en la devolución	2026-07-19	Pagada
260	526	17.04	Retraso de 3 día(s) en la devolución	2026-09-27	Pagada
261	528	242.82	Retraso de 18 día(s) en la devolución	2026-05-06	Pagada
262	530	72.65	Retraso de 5 día(s) en la devolución	2026-11-04	Pendiente
263	532	340.90	Retraso de 14 día(s) en la devolución	2026-06-18	Pagada
264	534	115.08	Retraso de 14 día(s) en la devolución	2026-04-19	Pagada
265	536	418.19	Retraso de 19 día(s) en la devolución	2026-03-23	Pagada
266	538	147.40	Retraso de 10 día(s) en la devolución	2026-03-09	Pagada
267	540	194.76	Retraso de 12 día(s) en la devolución	2026-10-04	Pagada
268	542	128.04	Retraso de 6 día(s) en la devolución	2026-08-07	Condonada
269	544	72.00	Retraso de 10 día(s) en la devolución	2026-07-31	Pagada
270	546	213.12	Retraso de 18 día(s) en la devolución	2026-09-21	Pagada
271	548	88.97	Retraso de 7 día(s) en la devolución	2026-05-03	Pagada
272	550	113.47	Retraso de 7 día(s) en la devolución	2026-02-15	Pagada
273	552	218.40	Retraso de 13 día(s) en la devolución	2026-08-30	Pagada
274	554	515.34	Retraso de 18 día(s) en la devolución	2026-10-30	Pagada
275	556	413.40	Retraso de 20 día(s) en la devolución	2026-09-17	Pagada
276	558	349.79	Retraso de 19 día(s) en la devolución	2026-09-01	Pagada
277	560	191.80	Retraso de 20 día(s) en la devolución	2026-05-04	Pagada
278	562	9.69	Retraso de 1 día(s) en la devolución	2026-04-17	Pagada
279	564	76.30	Retraso de 10 día(s) en la devolución	2026-05-18	Pagada
280	566	291.00	Retraso de 12 día(s) en la devolución	2026-08-25	Pagada
281	568	27.15	Retraso de 1 día(s) en la devolución	2026-08-16	Pagada
282	570	22.86	Retraso de 3 día(s) en la devolución	2026-09-21	Pagada
283	572	124.02	Retraso de 6 día(s) en la devolución	2026-01-12	Condonada
284	574	122.80	Retraso de 5 día(s) en la devolución	2026-06-03	Pagada
285	576	112.05	Retraso de 9 día(s) en la devolución	2026-07-08	Pagada
286	578	106.86	Retraso de 13 día(s) en la devolución	2026-09-28	Pagada
287	580	228.15	Retraso de 15 día(s) en la devolución	2026-01-11	Pagada
288	582	167.34	Retraso de 6 día(s) en la devolución	2026-10-09	Pagada
289	584	100.32	Retraso de 6 día(s) en la devolución	2026-10-22	Condonada
290	586	244.14	Retraso de 13 día(s) en la devolución	2026-02-25	Pagada
291	588	335.07	Retraso de 17 día(s) en la devolución	2026-01-20	Pagada
292	590	170.82	Retraso de 9 día(s) en la devolución	2026-09-26	Pagada
293	592	284.06	Retraso de 14 día(s) en la devolución	2026-04-17	Condonada
294	594	30.90	Retraso de 6 día(s) en la devolución	2026-04-09	Pendiente
295	596	114.00	Retraso de 10 día(s) en la devolución	2026-02-16	Pendiente
296	598	93.28	Retraso de 16 día(s) en la devolución	2026-08-05	Pendiente
297	600	268.38	Retraso de 18 día(s) en la devolución	2026-06-15	Condonada
298	602	110.88	Retraso de 9 día(s) en la devolución	2026-11-09	Pagada
299	604	99.48	Retraso de 4 día(s) en la devolución	2026-03-31	Pagada
300	606	13.26	Retraso de 1 día(s) en la devolución	2026-08-18	Pagada
301	608	423.30	Retraso de 17 día(s) en la devolución	2026-09-19	Condonada
302	610	222.24	Retraso de 16 día(s) en la devolución	2026-08-13	Pagada
303	612	52.05	Retraso de 5 día(s) en la devolución	2026-07-02	Pagada
304	614	59.46	Retraso de 6 día(s) en la devolución	2026-03-23	Pagada
305	616	104.28	Retraso de 11 día(s) en la devolución	2026-09-19	Pagada
306	618	55.48	Retraso de 4 día(s) en la devolución	2026-08-16	Condonada
307	620	163.98	Retraso de 6 día(s) en la devolución	2026-03-12	Pendiente
308	622	319.26	Retraso de 17 día(s) en la devolución	2026-01-21	Pagada
309	624	62.19	Retraso de 3 día(s) en la devolución	2026-10-13	Pendiente
310	626	180.10	Retraso de 10 día(s) en la devolución	2026-07-03	Pagada
311	628	35.82	Retraso de 2 día(s) en la devolución	2026-09-08	Pagada
312	630	177.94	Retraso de 7 día(s) en la devolución	2026-09-26	Pagada
313	632	223.19	Retraso de 11 día(s) en la devolución	2026-07-18	Pagada
314	634	94.85	Retraso de 5 día(s) en la devolución	2026-05-12	Pagada
315	636	212.80	Retraso de 14 día(s) en la devolución	2026-07-06	Condonada
316	638	145.52	Retraso de 17 día(s) en la devolución	2026-04-23	Pagada
317	640	252.54	Retraso de 18 día(s) en la devolución	2026-03-13	Pagada
318	642	169.86	Retraso de 19 día(s) en la devolución	2026-04-25	Pagada
319	644	46.16	Retraso de 4 día(s) en la devolución	2026-04-10	Pendiente
320	646	191.31	Retraso de 7 día(s) en la devolución	2026-10-12	Pendiente
321	648	348.84	Retraso de 17 día(s) en la devolución	2026-07-20	Pagada
322	650	197.01	Retraso de 11 día(s) en la devolución	2026-10-17	Pagada
323	652	79.56	Retraso de 6 día(s) en la devolución	2026-05-23	Condonada
324	654	144.36	Retraso de 18 día(s) en la devolución	2026-01-26	Pagada
325	656	294.25	Retraso de 11 día(s) en la devolución	2026-03-27	Condonada
326	658	180.00	Retraso de 6 día(s) en la devolución	2026-06-06	Pagada
327	660	248.58	Retraso de 18 día(s) en la devolución	2026-05-04	Pagada
328	662	457.33	Retraso de 19 día(s) en la devolución	2026-08-10	Pagada
329	664	20.73	Retraso de 1 día(s) en la devolución	2026-10-19	Condonada
330	666	144.36	Retraso de 18 día(s) en la devolución	2026-05-17	Pagada
331	668	394.40	Retraso de 20 día(s) en la devolución	2026-07-30	Pagada
332	670	486.90	Retraso de 18 día(s) en la devolución	2026-08-07	Pagada
333	672	485.00	Retraso de 20 día(s) en la devolución	2026-05-14	Pendiente
334	674	134.37	Retraso de 9 día(s) en la devolución	2026-05-05	Pagada
335	676	79.12	Retraso de 8 día(s) en la devolución	2026-02-12	Pagada
336	678	58.35	Retraso de 3 día(s) en la devolución	2026-02-05	Pagada
337	680	53.04	Retraso de 4 día(s) en la devolución	2026-03-16	Pendiente
338	682	138.70	Retraso de 10 día(s) en la devolución	2026-10-15	Pagada
339	684	164.73	Retraso de 17 día(s) en la devolución	2026-05-11	Condonada
340	686	103.88	Retraso de 4 día(s) en la devolución	2026-02-24	Pendiente
341	688	176.76	Retraso de 6 día(s) en la devolución	2026-04-14	Pendiente
342	690	112.28	Retraso de 14 día(s) en la devolución	2026-04-11	Pagada
343	692	40.90	Retraso de 2 día(s) en la devolución	2026-01-20	Pagada
344	694	39.78	Retraso de 3 día(s) en la devolución	2026-05-30	Pagada
345	696	474.13	Retraso de 17 día(s) en la devolución	2026-07-20	Pagada
346	698	170.20	Retraso de 10 día(s) en la devolución	2026-04-02	Pendiente
347	700	105.95	Retraso de 13 día(s) en la devolución	2026-04-13	Pagada
348	702	195.39	Retraso de 13 día(s) en la devolución	2026-07-06	Pagada
349	704	530.48	Retraso de 19 día(s) en la devolución	2026-09-28	Pagada
350	706	352.95	Retraso de 15 día(s) en la devolución	2026-06-04	Pagada
351	708	174.80	Retraso de 20 día(s) en la devolución	2026-08-15	Pendiente
352	710	33.72	Retraso de 3 día(s) en la devolución	2026-09-12	Pagada
353	712	89.01	Retraso de 9 día(s) en la devolución	2026-01-18	Condonada
354	714	338.26	Retraso de 13 día(s) en la devolución	2026-03-31	Pagada
355	716	201.08	Retraso de 11 día(s) en la devolución	2026-02-14	Pendiente
356	718	28.40	Retraso de 5 día(s) en la devolución	2026-10-08	Pagada
357	720	193.36	Retraso de 8 día(s) en la devolución	2026-04-06	Pendiente
358	722	22.01	Retraso de 1 día(s) en la devolución	2026-09-18	Pagada
359	724	266.42	Retraso de 14 día(s) en la devolución	2026-05-11	Pagada
360	726	48.56	Retraso de 8 día(s) en la devolución	2026-06-06	Pendiente
361	728	36.00	Retraso de 5 día(s) en la devolución	2026-04-17	Pagada
362	730	169.19	Retraso de 7 día(s) en la devolución	2026-09-05	Pagada
363	732	148.54	Retraso de 7 día(s) en la devolución	2026-05-20	Pagada
364	734	72.00	Retraso de 4 día(s) en la devolución	2026-05-15	Pagada
365	736	233.42	Retraso de 11 día(s) en la devolución	2026-05-18	Pagada
366	738	84.30	Retraso de 10 día(s) en la devolución	2026-03-31	Pendiente
367	740	208.53	Retraso de 7 día(s) en la devolución	2026-06-03	Pagada
368	742	158.28	Retraso de 12 día(s) en la devolución	2026-07-06	Pendiente
369	744	221.26	Retraso de 13 día(s) en la devolución	2026-06-22	Pagada
370	746	500.82	Retraso de 17 día(s) en la devolución	2026-06-04	Pagada
371	748	129.68	Retraso de 8 día(s) en la devolución	2026-02-13	Pendiente
372	750	67.10	Retraso de 11 día(s) en la devolución	2026-09-29	Pendiente
373	752	126.83	Retraso de 11 día(s) en la devolución	2026-08-19	Pagada
374	754	162.10	Retraso de 10 día(s) en la devolución	2026-07-07	Condonada
375	756	89.28	Retraso de 12 día(s) en la devolución	2026-02-02	Pagada
376	758	373.86	Retraso de 18 día(s) en la devolución	2026-06-08	Pagada
377	760	105.21	Retraso de 7 día(s) en la devolución	2026-05-01	Pagada
378	762	165.72	Retraso de 12 día(s) en la devolución	2026-08-10	Condonada
379	764	244.62	Retraso de 9 día(s) en la devolución	2026-06-15	Pagada
380	766	414.12	Retraso de 17 día(s) en la devolución	2026-10-01	Pagada
381	768	265.58	Retraso de 14 día(s) en la devolución	2026-11-17	Pagada
382	770	239.16	Retraso de 12 día(s) en la devolución	2026-02-17	Pendiente
383	772	298.80	Retraso de 12 día(s) en la devolución	2026-06-14	Pendiente
384	774	280.39	Retraso de 11 día(s) en la devolución	2026-08-16	Condonada
385	776	304.47	Retraso de 17 día(s) en la devolución	2026-03-02	Pagada
386	778	136.23	Retraso de 19 día(s) en la devolución	2026-08-24	Pagada
387	780	354.90	Retraso de 14 día(s) en la devolución	2026-07-25	Pagada
388	782	467.84	Retraso de 16 día(s) en la devolución	2026-02-19	Pagada
389	784	195.12	Retraso de 12 día(s) en la devolución	2026-02-23	Pendiente
390	786	298.61	Retraso de 13 día(s) en la devolución	2026-03-27	Pendiente
391	788	123.90	Retraso de 5 día(s) en la devolución	2026-05-12	Pagada
392	790	147.18	Retraso de 11 día(s) en la devolución	2026-03-03	Condonada
393	792	199.43	Retraso de 7 día(s) en la devolución	2026-07-15	Pagada
394	794	148.68	Retraso de 6 día(s) en la devolución	2026-04-14	Pagada
395	796	5.15	Retraso de 1 día(s) en la devolución	2026-03-28	Pagada
396	798	126.35	Retraso de 5 día(s) en la devolución	2026-08-09	Pagada
397	800	232.70	Retraso de 13 día(s) en la devolución	2026-02-21	Pagada
398	802	111.24	Retraso de 6 día(s) en la devolución	2026-05-27	Pagada
399	804	206.50	Retraso de 10 día(s) en la devolución	2026-09-26	Condonada
400	806	481.50	Retraso de 18 día(s) en la devolución	2026-07-06	Pagada
401	808	35.42	Retraso de 2 día(s) en la devolución	2026-03-24	Pagada
402	810	106.86	Retraso de 13 día(s) en la devolución	2026-04-03	Pagada
403	812	315.54	Retraso de 18 día(s) en la devolución	2026-02-08	Pagada
404	814	186.83	Retraso de 7 día(s) en la devolución	2026-02-25	Pagada
405	816	156.80	Retraso de 8 día(s) en la devolución	2026-02-18	Pagada
406	818	223.19	Retraso de 11 día(s) en la devolución	2026-02-24	Pagada
407	820	100.80	Retraso de 9 día(s) en la devolución	2026-02-03	Pagada
408	822	286.30	Retraso de 14 día(s) en la devolución	2026-05-04	Pendiente
409	824	92.05	Retraso de 5 día(s) en la devolución	2026-10-12	Condonada
410	826	100.24	Retraso de 7 día(s) en la devolución	2026-07-21	Pendiente
411	828	152.85	Retraso de 15 día(s) en la devolución	2026-08-20	Pagada
412	830	61.10	Retraso de 5 día(s) en la devolución	2025-12-28	Pagada
413	832	182.40	Retraso de 16 día(s) en la devolución	2026-11-01	Condonada
414	834	33.60	Retraso de 2 día(s) en la devolución	2026-10-19	Pagada
415	836	187.25	Retraso de 7 día(s) en la devolución	2026-02-24	Pendiente
416	838	22.80	Retraso de 2 día(s) en la devolución	2026-03-31	Pagada
417	840	165.99	Retraso de 11 día(s) en la devolución	2026-07-31	Condonada
418	842	100.87	Retraso de 11 día(s) en la devolución	2026-09-22	Pagada
419	844	265.85	Retraso de 13 día(s) en la devolución	2026-05-01	Pagada
420	846	219.26	Retraso de 19 día(s) en la devolución	2026-03-11	Pagada
421	848	491.40	Retraso de 18 día(s) en la devolución	2026-11-13	Pagada
422	850	115.57	Retraso de 7 día(s) en la devolución	2026-03-09	Condonada
423	852	41.37	Retraso de 3 día(s) en la devolución	2026-08-09	Pagada
424	854	121.68	Retraso de 8 día(s) en la devolución	2026-06-26	Pagada
425	856	45.72	Retraso de 6 día(s) en la devolución	2026-10-04	Pagada
426	858	121.80	Retraso de 5 día(s) en la devolución	2026-08-10	Condonada
427	860	92.46	Retraso de 6 día(s) en la devolución	2026-02-12	Pagada
428	862	293.93	Retraso de 17 día(s) en la devolución	2026-09-10	Pagada
429	864	393.87	Retraso de 19 día(s) en la devolución	2026-04-21	Pagada
430	866	163.92	Retraso de 12 día(s) en la devolución	2026-04-15	Pendiente
431	868	13.13	Retraso de 1 día(s) en la devolución	2026-05-29	Pagada
432	870	22.86	Retraso de 3 día(s) en la devolución	2026-03-12	Pagada
433	872	230.76	Retraso de 12 día(s) en la devolución	2026-09-26	Condonada
434	874	38.13	Retraso de 3 día(s) en la devolución	2026-05-13	Pagada
435	876	186.50	Retraso de 10 día(s) en la devolución	2026-05-07	Condonada
436	878	28.14	Retraso de 2 día(s) en la devolución	2026-05-07	Pagada
437	880	140.10	Retraso de 15 día(s) en la devolución	2026-06-08	Pagada
438	882	77.80	Retraso de 4 día(s) en la devolución	2026-06-22	Pendiente
439	884	205.76	Retraso de 16 día(s) en la devolución	2026-02-28	Pendiente
440	886	234.13	Retraso de 13 día(s) en la devolución	2026-06-24	Pagada
441	888	259.70	Retraso de 14 día(s) en la devolución	2026-03-22	Pagada
442	890	35.32	Retraso de 4 día(s) en la devolución	2026-08-01	Pagada
443	892	333.07	Retraso de 19 día(s) en la devolución	2026-05-09	Pagada
444	894	22.30	Retraso de 2 día(s) en la devolución	2026-09-20	Pagada
445	896	78.84	Retraso de 4 día(s) en la devolución	2026-03-06	Pagada
446	898	152.57	Retraso de 11 día(s) en la devolución	2026-09-03	Pagada
447	900	69.03	Retraso de 3 día(s) en la devolución	2026-10-23	Pagada
448	902	10.46	Retraso de 1 día(s) en la devolución	2026-07-26	Pendiente
449	904	330.48	Retraso de 17 día(s) en la devolución	2026-06-20	Pendiente
450	906	413.40	Retraso de 20 día(s) en la devolución	2026-10-02	Pagada
451	908	491.40	Retraso de 18 día(s) en la devolución	2026-01-22	Pagada
452	910	457.74	Retraso de 18 día(s) en la devolución	2026-06-02	Pendiente
453	912	89.55	Retraso de 9 día(s) en la devolución	2026-09-03	Condonada
454	914	428.00	Retraso de 16 día(s) en la devolución	2026-10-13	Pagada
455	916	519.27	Retraso de 19 día(s) en la devolución	2026-04-19	Pagada
456	918	184.08	Retraso de 8 día(s) en la devolución	2026-09-10	Condonada
457	920	304.47	Retraso de 17 día(s) en la devolución	2026-05-30	Condonada
458	922	145.74	Retraso de 14 día(s) en la devolución	2026-06-04	Pendiente
459	924	533.70	Retraso de 18 día(s) en la devolución	2026-07-12	Pagada
460	926	194.59	Retraso de 11 día(s) en la devolución	2026-02-22	Pagada
461	928	146.12	Retraso de 13 día(s) en la devolución	2026-08-24	Pagada
462	930	41.61	Retraso de 3 día(s) en la devolución	2026-01-15	Pagada
463	932	82.56	Retraso de 16 día(s) en la devolución	2026-10-07	Condonada
464	934	97.13	Retraso de 11 día(s) en la devolución	2026-08-25	Condonada
465	936	165.69	Retraso de 9 día(s) en la devolución	2026-02-11	Condonada
466	938	201.40	Retraso de 20 día(s) en la devolución	2026-09-26	Condonada
467	940	90.02	Retraso de 7 día(s) en la devolución	2026-07-08	Pagada
468	942	103.08	Retraso de 12 día(s) en la devolución	2026-01-25	Pagada
469	944	525.78	Retraso de 18 día(s) en la devolución	2026-06-27	Pagada
470	946	107.01	Retraso de 9 día(s) en la devolución	2026-03-23	Pendiente
471	948	41.20	Retraso de 8 día(s) en la devolución	2026-04-11	Pendiente
472	950	44.73	Retraso de 3 día(s) en la devolución	2026-03-26	Condonada
473	952	233.44	Retraso de 8 día(s) en la devolución	2026-05-17	Pagada
474	954	50.84	Retraso de 4 día(s) en la devolución	2026-08-05	Pagada
475	956	16.04	Retraso de 2 día(s) en la devolución	2026-01-05	Pagada
476	958	48.78	Retraso de 6 día(s) en la devolución	2026-06-15	Pagada
477	960	98.12	Retraso de 4 día(s) en la devolución	2026-04-22	Pagada
478	962	297.54	Retraso de 18 día(s) en la devolución	2026-04-29	Pendiente
479	964	81.30	Retraso de 5 día(s) en la devolución	2026-06-18	Pagada
480	966	151.20	Retraso de 9 día(s) en la devolución	2026-05-01	Pendiente
481	968	195.30	Retraso de 15 día(s) en la devolución	2026-09-14	Condonada
482	970	41.61	Retraso de 3 día(s) en la devolución	2026-06-09	Pagada
483	972	235.20	Retraso de 14 día(s) en la devolución	2026-05-11	Pagada
484	974	509.80	Retraso de 20 día(s) en la devolución	2026-04-21	Pagada
485	976	260.28	Retraso de 12 día(s) en la devolución	2026-07-18	Pagada
486	978	254.70	Retraso de 9 día(s) en la devolución	2026-06-23	Pagada
487	980	33.54	Retraso de 2 día(s) en la devolución	2026-04-23	Pagada
488	982	203.50	Retraso de 11 día(s) en la devolución	2026-09-02	Pagada
489	984	236.64	Retraso de 12 día(s) en la devolución	2026-01-25	Pagada
490	986	217.20	Retraso de 8 día(s) en la devolución	2026-05-05	Pagada
491	988	189.05	Retraso de 19 día(s) en la devolución	2026-04-22	Pagada
492	990	133.76	Retraso de 8 día(s) en la devolución	2026-03-03	Condonada
493	992	60.12	Retraso de 4 día(s) en la devolución	2026-01-28	Pagada
494	994	41.76	Retraso de 8 día(s) en la devolución	2026-05-08	Pagada
495	996	487.39	Retraso de 17 día(s) en la devolución	2026-10-26	Pagada
496	998	105.52	Retraso de 8 día(s) en la devolución	2026-10-18	Pagada
497	1000	205.40	Retraso de 10 día(s) en la devolución	2026-03-09	Pagada
498	1002	343.44	Retraso de 18 día(s) en la devolución	2026-05-17	Pagada
499	1004	266.94	Retraso de 18 día(s) en la devolución	2026-02-10	Condonada
500	1006	372.06	Retraso de 18 día(s) en la devolución	2026-05-24	Pagada
501	1008	459.90	Retraso de 18 día(s) en la devolución	2026-05-19	Pagada
502	1010	160.14	Retraso de 6 día(s) en la devolución	2026-06-21	Pagada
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
9	2026-04-13	2026-04-23	Activo	145	468
10	2026-04-29	2026-05-22	Devuelto	278	135
11	2026-07-29	2026-08-21	Devuelto	279	420
12	2026-02-15	2026-02-22	Devuelto	387	209
13	2026-09-30	2026-10-15	Activo	221	499
14	2026-02-07	2026-02-18	Activo	289	76
15	2026-09-07	2026-09-28	Devuelto	424	501
16	2026-05-12	2026-05-30	Devuelto	479	4
17	2026-03-14	2026-04-08	Devuelto	375	476
18	2026-06-09	2026-07-06	Activo	339	368
19	2026-03-29	2026-04-08	Activo	105	484
20	2025-12-20	2026-01-11	Devuelto	119	55
21	2026-07-24	2026-08-03	Devuelto	105	211
22	2025-12-29	2026-01-28	Devuelto	298	123
23	2026-10-02	2026-10-22	Activo	383	471
24	2026-03-09	2026-03-22	Activo	158	375
25	2026-09-08	2026-10-08	Devuelto	14	13
26	2026-03-25	2026-04-19	Devuelto	423	141
27	2026-05-19	2026-06-13	Devuelto	435	136
28	2026-06-30	2026-07-25	Activo	371	2
29	2026-09-27	2026-10-17	Activo	146	331
30	2026-05-07	2026-06-06	Devuelto	252	98
31	2026-08-29	2026-09-25	Devuelto	403	135
32	2026-02-16	2026-03-13	Devuelto	335	333
33	2025-12-17	2025-12-25	Activo	352	349
34	2026-03-23	2026-04-17	Activo	40	103
35	2026-07-17	2026-08-16	Devuelto	14	88
36	2026-04-08	2026-04-23	Devuelto	25	313
37	2026-02-15	2026-02-25	Devuelto	456	466
38	2026-02-28	2026-03-07	Activo	188	149
39	2026-01-04	2026-01-12	Activo	42	494
40	2026-06-01	2026-06-23	Devuelto	314	88
41	2026-01-23	2026-02-19	Devuelto	220	33
42	2026-07-26	2026-08-23	Devuelto	480	16
43	2026-04-24	2026-05-07	Activo	378	361
44	2026-09-14	2026-10-14	Activo	250	423
45	2026-05-07	2026-05-30	Devuelto	247	141
46	2026-06-23	2026-07-08	Devuelto	251	277
47	2025-12-13	2025-12-31	Devuelto	77	41
48	2026-04-22	2026-04-29	Activo	387	129
49	2026-01-14	2026-01-21	Activo	450	439
50	2026-08-12	2026-09-09	Devuelto	345	214
51	2026-07-27	2026-08-23	Devuelto	393	79
52	2026-04-10	2026-05-05	Devuelto	371	258
53	2026-04-17	2026-05-03	Activo	451	475
54	2026-09-02	2026-09-28	Activo	32	271
55	2026-10-03	2026-10-18	Devuelto	259	397
56	2026-09-17	2026-10-05	Devuelto	442	175
57	2025-12-29	2026-01-23	Devuelto	335	54
58	2026-07-27	2026-08-25	Activo	148	123
59	2026-02-14	2026-03-16	Activo	172	437
60	2026-06-04	2026-06-11	Devuelto	229	314
61	2026-09-10	2026-09-29	Devuelto	365	279
62	2026-01-03	2026-02-02	Devuelto	256	500
63	2026-07-26	2026-08-07	Activo	18	192
64	2026-09-02	2026-09-14	Activo	186	489
65	2026-07-03	2026-07-18	Devuelto	251	159
66	2026-02-25	2026-03-25	Devuelto	320	182
67	2026-02-01	2026-02-08	Devuelto	167	463
68	2026-02-03	2026-02-20	Activo	71	475
69	2026-06-22	2026-07-06	Activo	254	149
70	2026-03-14	2026-04-06	Devuelto	199	84
71	2026-04-17	2026-05-09	Devuelto	48	268
72	2025-12-27	2026-01-26	Devuelto	317	240
73	2026-02-12	2026-03-04	Activo	395	121
74	2026-05-10	2026-05-27	Activo	71	15
75	2026-03-04	2026-03-28	Devuelto	499	474
76	2026-04-19	2026-05-17	Devuelto	379	454
77	2026-06-26	2026-07-11	Devuelto	195	340
78	2026-07-19	2026-08-16	Activo	131	241
79	2026-04-13	2026-04-23	Activo	151	342
80	2025-12-21	2026-01-03	Devuelto	158	373
81	2026-01-14	2026-02-12	Devuelto	489	7
82	2026-06-08	2026-06-15	Devuelto	180	485
83	2026-08-05	2026-08-26	Activo	476	85
84	2026-06-23	2026-07-22	Activo	271	432
85	2026-06-08	2026-06-15	Devuelto	343	3
86	2025-12-31	2026-01-25	Devuelto	196	255
87	2026-05-26	2026-06-22	Devuelto	118	429
88	2026-03-12	2026-03-22	Activo	433	45
89	2026-06-04	2026-06-19	Activo	195	199
90	2026-02-02	2026-02-17	Devuelto	16	249
91	2025-12-26	2026-01-11	Devuelto	408	459
92	2026-03-27	2026-04-07	Devuelto	258	504
93	2026-05-06	2026-05-17	Activo	287	391
94	2026-07-15	2026-08-05	Activo	424	463
95	2026-10-07	2026-11-03	Devuelto	30	373
96	2026-01-09	2026-02-08	Devuelto	43	414
97	2026-03-26	2026-04-05	Devuelto	145	348
98	2026-04-02	2026-04-15	Activo	459	142
99	2026-05-10	2026-05-29	Activo	291	80
100	2026-04-20	2026-05-04	Devuelto	150	201
101	2026-05-10	2026-05-25	Devuelto	477	458
102	2026-01-29	2026-02-05	Devuelto	35	226
103	2026-09-03	2026-09-26	Activo	67	381
104	2026-04-03	2026-04-13	Activo	419	421
105	2026-06-24	2026-07-04	Devuelto	151	492
106	2026-04-07	2026-04-19	Devuelto	244	244
107	2026-02-08	2026-03-08	Devuelto	131	329
108	2026-05-05	2026-05-26	Activo	110	282
109	2026-02-05	2026-03-01	Activo	505	445
110	2026-01-18	2026-02-13	Devuelto	354	143
111	2026-05-17	2026-05-24	Devuelto	76	221
112	2026-02-14	2026-03-15	Devuelto	495	430
113	2025-12-27	2026-01-24	Activo	53	23
114	2026-08-13	2026-09-03	Activo	276	402
115	2026-04-26	2026-05-03	Devuelto	496	318
116	2026-08-02	2026-08-19	Devuelto	490	443
117	2026-07-02	2026-07-31	Devuelto	160	237
118	2026-03-25	2026-04-17	Activo	243	342
119	2026-09-28	2026-10-14	Activo	58	67
120	2026-02-10	2026-03-10	Devuelto	336	393
121	2026-06-13	2026-07-13	Devuelto	310	24
122	2026-03-15	2026-03-25	Devuelto	151	469
123	2026-09-08	2026-10-03	Activo	423	397
124	2026-04-06	2026-04-13	Activo	343	306
125	2026-03-30	2026-04-12	Devuelto	504	423
126	2026-04-26	2026-05-07	Devuelto	111	346
127	2026-01-29	2026-02-08	Devuelto	463	60
128	2026-02-17	2026-03-17	Activo	405	46
129	2026-07-24	2026-08-05	Activo	244	73
130	2026-09-15	2026-10-09	Devuelto	190	130
131	2026-08-30	2026-09-25	Devuelto	313	88
132	2026-07-11	2026-08-07	Devuelto	37	479
133	2026-06-10	2026-06-22	Activo	22	448
134	2026-04-22	2026-05-19	Activo	21	233
135	2026-08-04	2026-09-03	Devuelto	295	212
136	2025-12-14	2026-01-09	Devuelto	66	9
137	2026-02-04	2026-02-11	Devuelto	340	328
138	2026-08-03	2026-08-26	Activo	31	61
139	2026-06-01	2026-06-29	Activo	170	358
140	2026-07-23	2026-08-07	Devuelto	425	418
141	2026-08-19	2026-08-30	Devuelto	374	61
142	2026-04-11	2026-05-06	Devuelto	120	179
143	2026-04-24	2026-05-16	Activo	99	149
144	2026-10-01	2026-10-19	Activo	52	382
145	2026-02-09	2026-03-01	Devuelto	249	394
146	2026-02-24	2026-03-22	Devuelto	208	496
147	2026-02-24	2026-03-12	Devuelto	45	85
148	2026-01-21	2026-01-29	Activo	162	251
149	2026-01-01	2026-01-13	Activo	244	64
150	2026-04-16	2026-05-15	Devuelto	159	500
151	2026-10-03	2026-10-22	Devuelto	284	28
152	2026-06-23	2026-07-13	Devuelto	410	55
153	2026-04-07	2026-04-25	Activo	305	368
154	2026-04-11	2026-04-18	Activo	472	398
155	2026-03-04	2026-03-16	Devuelto	18	75
156	2026-09-16	2026-10-08	Devuelto	189	328
157	2026-06-02	2026-06-22	Devuelto	395	106
158	2026-09-19	2026-09-29	Activo	185	381
159	2026-03-28	2026-04-04	Activo	47	434
160	2026-05-10	2026-06-09	Devuelto	295	279
161	2026-02-25	2026-03-04	Devuelto	340	473
162	2026-05-14	2026-05-29	Devuelto	485	167
163	2026-03-30	2026-04-25	Activo	474	391
164	2026-04-26	2026-05-08	Activo	214	245
165	2026-08-11	2026-09-06	Devuelto	333	355
166	2026-09-08	2026-10-01	Devuelto	260	183
167	2026-08-28	2026-09-27	Devuelto	385	39
168	2026-06-10	2026-06-23	Activo	116	223
169	2026-09-05	2026-10-05	Activo	43	468
170	2026-05-03	2026-05-29	Devuelto	497	425
171	2026-09-27	2026-10-26	Devuelto	147	132
172	2026-02-02	2026-02-25	Devuelto	341	311
173	2026-05-06	2026-05-31	Activo	57	56
174	2026-08-08	2026-08-15	Activo	340	422
175	2026-01-04	2026-01-19	Devuelto	177	433
176	2026-08-15	2026-09-10	Devuelto	138	51
177	2026-03-25	2026-04-07	Devuelto	344	310
178	2026-03-24	2026-04-13	Activo	249	163
179	2026-01-16	2026-01-29	Activo	366	336
180	2026-01-05	2026-01-20	Devuelto	367	76
181	2026-01-06	2026-01-20	Devuelto	173	66
182	2026-06-05	2026-06-28	Devuelto	199	415
183	2026-01-30	2026-02-22	Activo	237	118
184	2026-04-27	2026-05-24	Activo	136	22
185	2025-12-19	2026-01-02	Devuelto	347	244
186	2026-05-19	2026-06-01	Devuelto	394	219
187	2026-03-18	2026-03-26	Devuelto	73	102
188	2026-06-25	2026-07-21	Activo	487	439
189	2026-01-20	2026-02-06	Activo	86	365
190	2026-03-24	2026-03-31	Devuelto	34	413
191	2026-08-09	2026-09-08	Devuelto	23	345
192	2026-03-08	2026-04-04	Devuelto	376	447
193	2025-12-19	2026-01-01	Activo	470	114
194	2026-08-01	2026-08-30	Activo	134	204
195	2026-09-04	2026-09-19	Devuelto	275	341
196	2026-06-05	2026-06-17	Devuelto	329	358
197	2026-01-13	2026-02-07	Devuelto	176	393
198	2026-09-25	2026-10-19	Activo	74	401
199	2026-08-04	2026-08-30	Activo	32	479
200	2026-01-20	2026-02-16	Devuelto	226	58
201	2026-07-30	2026-08-28	Devuelto	160	6
202	2026-05-15	2026-05-25	Devuelto	151	57
203	2026-03-15	2026-04-13	Activo	392	357
204	2026-02-02	2026-03-04	Activo	23	112
205	2026-07-17	2026-08-06	Devuelto	85	469
206	2026-09-30	2026-10-28	Devuelto	12	406
207	2026-04-04	2026-04-11	Devuelto	229	237
208	2026-06-24	2026-07-09	Activo	16	437
209	2026-01-31	2026-02-27	Activo	445	359
210	2026-02-01	2026-02-27	Devuelto	491	370
211	2026-07-14	2026-08-09	Devuelto	208	454
212	2025-12-15	2026-01-14	Devuelto	295	408
213	2026-02-13	2026-02-21	Activo	285	205
214	2026-04-20	2026-05-18	Activo	345	151
215	2026-08-18	2026-08-28	Devuelto	105	350
216	2026-07-12	2026-07-30	Devuelto	52	132
217	2026-07-10	2026-07-29	Devuelto	56	198
218	2026-04-25	2026-05-20	Activo	120	65
219	2026-06-29	2026-07-28	Activo	334	118
220	2026-03-09	2026-03-30	Devuelto	466	395
221	2026-06-24	2026-07-07	Devuelto	116	12
222	2026-06-19	2026-06-27	Devuelto	255	160
223	2026-06-28	2026-07-13	Activo	219	390
224	2026-09-13	2026-10-03	Activo	85	479
225	2026-05-13	2026-06-03	Devuelto	276	22
226	2026-01-28	2026-02-26	Devuelto	134	151
227	2026-08-29	2026-09-18	Devuelto	95	266
228	2026-07-11	2026-07-19	Activo	33	265
229	2026-07-06	2026-08-04	Activo	422	358
230	2025-12-22	2026-01-19	Devuelto	381	139
231	2025-12-22	2026-01-11	Devuelto	232	500
232	2026-07-06	2026-07-29	Devuelto	237	18
233	2026-04-17	2026-04-26	Activo	396	243
234	2026-08-26	2026-09-03	Activo	194	224
235	2026-08-10	2026-08-31	Devuelto	506	457
236	2026-02-10	2026-02-23	Devuelto	377	354
237	2026-09-03	2026-09-29	Devuelto	474	270
238	2026-08-28	2026-09-11	Activo	103	3
239	2026-08-22	2026-09-21	Activo	193	16
240	2026-05-05	2026-06-04	Devuelto	508	358
241	2026-04-25	2026-05-08	Devuelto	201	348
242	2026-07-30	2026-08-07	Devuelto	33	220
243	2026-07-14	2026-08-02	Activo	230	356
244	2025-12-26	2026-01-24	Activo	334	327
245	2026-02-13	2026-03-05	Devuelto	246	125
246	2025-12-23	2026-01-03	Devuelto	288	4
247	2026-06-15	2026-07-13	Devuelto	453	43
248	2026-01-12	2026-01-25	Activo	205	319
249	2026-08-14	2026-08-27	Activo	484	202
250	2025-12-21	2026-01-14	Devuelto	353	446
251	2026-06-01	2026-06-16	Devuelto	96	470
252	2026-01-20	2026-02-04	Devuelto	434	161
253	2026-04-08	2026-05-01	Activo	126	241
254	2026-09-26	2026-10-19	Activo	243	404
255	2026-05-11	2026-05-29	Devuelto	240	11
256	2026-03-03	2026-03-31	Devuelto	198	267
257	2026-05-18	2026-06-13	Devuelto	483	153
258	2026-01-28	2026-02-12	Activo	485	189
259	2026-01-28	2026-02-04	Activo	47	287
260	2026-01-31	2026-02-15	Devuelto	425	72
261	2026-07-25	2026-08-15	Devuelto	448	487
262	2026-02-16	2026-03-08	Devuelto	402	194
263	2026-07-24	2026-08-21	Activo	131	383
264	2026-06-26	2026-07-07	Activo	368	208
265	2026-06-10	2026-07-07	Devuelto	168	54
266	2026-08-26	2026-09-24	Devuelto	148	115
267	2026-03-29	2026-04-18	Devuelto	460	486
268	2026-09-30	2026-10-30	Activo	14	330
269	2026-05-12	2026-06-04	Activo	279	280
270	2026-03-14	2026-04-05	Devuelto	123	134
271	2026-02-24	2026-03-04	Devuelto	73	290
272	2026-02-17	2026-02-27	Devuelto	127	427
273	2026-09-15	2026-09-22	Activo	472	73
274	2026-07-08	2026-08-01	Activo	353	445
275	2026-07-08	2026-07-21	Devuelto	281	273
276	2026-08-16	2026-09-03	Devuelto	305	82
277	2026-04-07	2026-04-26	Devuelto	128	44
278	2026-01-22	2026-02-08	Activo	418	198
279	2026-07-25	2026-08-17	Activo	36	391
280	2026-09-24	2026-10-12	Devuelto	430	57
281	2026-08-15	2026-08-28	Devuelto	459	347
282	2026-07-14	2026-08-13	Devuelto	256	158
283	2026-03-15	2026-04-14	Activo	216	20
284	2026-03-17	2026-04-16	Activo	15	26
285	2026-04-15	2026-05-08	Devuelto	444	371
286	2026-07-25	2026-08-13	Devuelto	291	503
287	2026-07-21	2026-08-15	Devuelto	223	450
288	2026-08-24	2026-09-18	Activo	492	75
289	2025-12-24	2026-01-06	Activo	380	33
290	2026-05-15	2026-05-29	Devuelto	72	331
291	2026-06-01	2026-06-29	Devuelto	312	36
292	2026-08-24	2026-09-15	Devuelto	421	4
293	2025-12-19	2025-12-27	Activo	469	53
294	2026-09-22	2026-10-03	Activo	117	302
295	2026-09-23	2026-10-16	Devuelto	247	194
296	2026-01-23	2026-02-12	Devuelto	268	375
297	2025-12-18	2026-01-03	Devuelto	54	351
298	2026-09-06	2026-09-17	Activo	273	396
299	2026-03-25	2026-04-03	Activo	9	325
300	2026-03-20	2026-04-03	Devuelto	488	46
301	2026-01-18	2026-02-06	Devuelto	165	412
302	2026-07-08	2026-07-20	Devuelto	41	35
303	2026-05-13	2026-05-28	Activo	323	122
304	2026-10-01	2026-10-31	Activo	231	156
305	2026-03-09	2026-03-27	Devuelto	363	295
306	2026-07-23	2026-08-17	Devuelto	40	274
307	2026-08-16	2026-09-02	Devuelto	39	125
308	2026-07-17	2026-07-28	Activo	111	220
309	2026-06-01	2026-06-27	Activo	333	491
310	2026-02-18	2026-03-17	Devuelto	440	143
311	2026-08-20	2026-09-08	Devuelto	56	264
312	2026-08-01	2026-08-12	Devuelto	287	112
313	2026-02-27	2026-03-06	Activo	167	131
314	2025-12-15	2026-01-04	Activo	85	261
315	2026-09-10	2026-10-10	Devuelto	200	327
316	2026-05-24	2026-06-23	Devuelto	429	149
317	2026-08-11	2026-09-06	Devuelto	184	283
318	2026-09-03	2026-09-19	Activo	451	196
319	2026-06-28	2026-07-07	Activo	9	219
320	2026-04-10	2026-05-07	Devuelto	253	163
321	2026-06-09	2026-06-22	Devuelto	356	478
322	2026-03-30	2026-04-06	Devuelto	180	414
323	2026-02-08	2026-02-23	Activo	434	216
324	2026-03-07	2026-04-06	Activo	193	77
325	2026-03-20	2026-04-06	Devuelto	59	280
326	2026-09-28	2026-10-05	Devuelto	450	87
327	2026-06-24	2026-07-03	Devuelto	101	298
328	2026-09-29	2026-10-06	Activo	343	35
329	2026-04-22	2026-05-17	Activo	178	382
330	2025-12-23	2026-01-08	Devuelto	109	381
331	2026-02-16	2026-03-16	Devuelto	360	500
332	2026-05-03	2026-05-31	Devuelto	108	212
333	2026-03-18	2026-04-16	Activo	334	381
334	2026-07-11	2026-07-22	Activo	258	504
335	2026-09-18	2026-10-18	Devuelto	508	370
336	2026-04-13	2026-04-29	Devuelto	109	459
337	2026-06-16	2026-07-10	Devuelto	404	149
338	2026-06-22	2026-07-20	Activo	355	103
339	2026-04-05	2026-04-24	Activo	218	22
340	2026-03-30	2026-04-26	Devuelto	140	11
341	2026-01-07	2026-02-04	Devuelto	381	265
342	2026-01-21	2026-02-02	Devuelto	186	268
343	2026-02-15	2026-03-12	Activo	163	224
344	2026-09-24	2026-10-05	Activo	287	47
345	2026-03-25	2026-04-24	Devuelto	317	295
346	2026-02-06	2026-02-20	Devuelto	89	460
347	2026-03-29	2026-04-08	Devuelto	311	8
348	2026-03-12	2026-03-28	Activo	45	205
349	2026-01-05	2026-01-18	Activo	309	292
350	2026-05-02	2026-05-27	Devuelto	40	189
351	2026-06-22	2026-07-03	Devuelto	117	184
352	2026-02-26	2026-03-23	Devuelto	335	495
353	2026-03-02	2026-03-31	Activo	142	259
354	2026-05-31	2026-06-23	Activo	126	75
355	2026-08-29	2026-09-09	Devuelto	206	451
356	2026-04-29	2026-05-20	Devuelto	448	254
357	2026-07-03	2026-07-26	Devuelto	324	489
358	2026-09-01	2026-09-09	Activo	153	246
359	2025-12-12	2026-01-09	Activo	381	228
360	2026-03-03	2026-03-18	Devuelto	204	141
361	2026-01-11	2026-02-03	Devuelto	67	481
362	2026-09-04	2026-10-03	Devuelto	148	154
363	2026-03-02	2026-03-29	Activo	226	141
364	2026-09-09	2026-09-17	Activo	164	330
365	2026-03-31	2026-04-27	Devuelto	37	251
366	2026-05-09	2026-05-29	Devuelto	402	430
367	2026-03-30	2026-04-12	Devuelto	384	297
368	2026-08-02	2026-08-29	Activo	339	63
369	2026-04-30	2026-05-13	Activo	377	327
370	2026-04-20	2026-05-11	Devuelto	476	503
371	2026-04-24	2026-05-07	Devuelto	377	431
372	2026-03-01	2026-03-21	Devuelto	410	340
373	2026-05-10	2026-05-27	Activo	300	493
374	2026-06-14	2026-06-24	Activo	13	500
375	2026-05-15	2026-06-09	Devuelto	335	155
376	2026-05-08	2026-05-18	Devuelto	217	22
377	2026-01-19	2026-02-05	Devuelto	490	347
378	2026-08-20	2026-09-18	Activo	422	454
379	2026-07-11	2026-08-08	Activo	308	306
380	2026-06-10	2026-06-27	Devuelto	490	82
381	2025-12-22	2026-01-21	Devuelto	43	482
382	2026-05-09	2026-05-21	Devuelto	211	225
383	2026-04-01	2026-04-24	Activo	260	99
384	2026-06-30	2026-07-29	Activo	413	293
385	2026-05-11	2026-06-06	Devuelto	487	17
386	2026-09-03	2026-09-14	Devuelto	500	5
387	2026-10-07	2026-11-03	Devuelto	253	171
388	2026-01-13	2026-02-05	Activo	243	446
389	2026-05-16	2026-06-02	Activo	39	117
390	2026-07-10	2026-08-05	Devuelto	462	52
391	2026-01-18	2026-02-13	Devuelto	184	421
392	2026-07-29	2026-08-05	Devuelto	76	164
393	2026-06-17	2026-07-11	Activo	337	221
394	2026-01-26	2026-02-03	Activo	255	412
395	2026-01-14	2026-02-11	Devuelto	412	110
396	2026-02-17	2026-03-14	Devuelto	120	84
397	2026-04-19	2026-05-07	Devuelto	77	58
398	2026-02-04	2026-02-20	Activo	263	252
399	2026-06-29	2026-07-08	Activo	132	260
400	2026-03-21	2026-04-08	Devuelto	77	406
401	2026-03-13	2026-03-27	Devuelto	83	172
402	2026-07-07	2026-08-04	Devuelto	131	401
403	2026-01-26	2026-02-08	Activo	283	447
404	2026-04-29	2026-05-21	Activo	245	359
405	2026-09-01	2026-09-16	Devuelto	221	273
406	2026-05-21	2026-06-18	Devuelto	360	222
407	2026-02-28	2026-03-22	Devuelto	99	80
408	2026-02-27	2026-03-21	Activo	421	454
409	2025-12-30	2026-01-21	Activo	386	245
410	2026-01-29	2026-02-18	Devuelto	146	175
411	2026-01-30	2026-02-10	Devuelto	288	269
412	2026-02-04	2026-02-13	Devuelto	9	68
413	2026-01-15	2026-01-25	Activo	331	456
414	2026-04-07	2026-04-20	Activo	309	2
415	2026-09-07	2026-10-07	Devuelto	23	59
416	2026-06-17	2026-07-14	Devuelto	277	347
417	2026-07-24	2026-08-05	Devuelto	498	418
418	2025-12-16	2025-12-23	Activo	47	398
419	2026-09-27	2026-10-16	Activo	125	108
420	2026-09-22	2026-10-17	Devuelto	94	343
421	2026-01-20	2026-02-17	Devuelto	360	225
422	2026-03-10	2026-03-29	Devuelto	165	194
423	2026-06-22	2026-07-20	Activo	349	227
424	2026-08-25	2026-09-11	Activo	169	46
425	2026-04-05	2026-04-18	Devuelto	309	18
426	2026-02-03	2026-02-20	Devuelto	346	305
427	2026-10-06	2026-10-26	Devuelto	270	248
428	2026-02-07	2026-03-02	Activo	341	43
429	2026-07-22	2026-08-06	Activo	96	27
430	2026-06-10	2026-06-18	Devuelto	469	320
431	2026-09-03	2026-09-28	Devuelto	175	351
432	2026-07-25	2026-08-05	Devuelto	500	340
433	2026-01-12	2026-02-06	Activo	423	435
434	2026-08-08	2026-08-24	Activo	342	258
435	2026-03-03	2026-04-02	Devuelto	200	241
436	2026-03-24	2026-04-03	Devuelto	456	480
437	2026-05-17	2026-05-28	Devuelto	46	378
438	2026-02-12	2026-03-09	Activo	175	108
439	2026-09-07	2026-09-14	Activo	461	17
440	2026-04-21	2026-05-10	Devuelto	128	478
441	2026-03-29	2026-04-27	Devuelto	432	47
442	2026-04-12	2026-05-05	Devuelto	68	44
443	2026-05-15	2026-05-24	Activo	207	240
444	2026-06-06	2026-06-18	Activo	267	227
445	2026-01-21	2026-02-12	Devuelto	189	457
446	2026-05-12	2026-06-11	Devuelto	429	348
447	2026-02-20	2026-03-08	Devuelto	10	268
448	2026-07-07	2026-07-28	Activo	264	141
449	2026-03-29	2026-04-20	Activo	171	61
450	2026-08-24	2026-09-18	Devuelto	157	92
451	2026-02-14	2026-03-02	Devuelto	54	254
452	2026-08-12	2026-08-23	Devuelto	137	339
453	2026-10-07	2026-10-20	Activo	350	124
454	2026-06-30	2026-07-25	Activo	306	504
455	2026-05-11	2026-06-03	Devuelto	278	493
456	2026-08-30	2026-09-12	Devuelto	380	389
457	2025-12-15	2026-01-04	Devuelto	383	479
458	2026-05-02	2026-05-15	Activo	116	15
459	2026-07-26	2026-08-25	Activo	310	137
460	2026-08-30	2026-09-27	Devuelto	293	453
461	2026-03-24	2026-03-31	Devuelto	340	195
462	2026-08-07	2026-09-02	Devuelto	474	234
463	2026-04-17	2026-05-13	Activo	184	107
464	2026-04-25	2026-05-21	Activo	333	190
465	2026-05-27	2026-06-24	Devuelto	379	271
466	2026-01-16	2026-02-11	Devuelto	318	254
467	2026-08-03	2026-08-11	Devuelto	162	394
468	2025-12-13	2026-01-12	Activo	51	425
469	2026-09-09	2026-09-21	Activo	329	16
470	2026-07-24	2026-08-14	Devuelto	90	391
471	2026-01-03	2026-02-02	Devuelto	457	199
472	2026-08-07	2026-09-06	Devuelto	65	346
473	2026-06-09	2026-07-01	Activo	189	461
474	2026-01-05	2026-01-13	Activo	285	110
475	2026-05-27	2026-06-09	Devuelto	378	10
476	2026-02-12	2026-03-14	Devuelto	252	371
477	2026-03-20	2026-04-03	Devuelto	488	216
478	2026-03-08	2026-03-23	Activo	397	58
479	2026-04-10	2026-05-09	Activo	467	236
480	2026-07-03	2026-08-01	Devuelto	159	324
481	2025-12-18	2026-01-03	Devuelto	465	382
482	2026-05-29	2026-06-09	Devuelto	388	284
483	2026-03-19	2026-04-18	Activo	298	11
484	2026-03-30	2026-04-11	Activo	239	121
485	2026-05-16	2026-06-13	Devuelto	412	412
486	2026-03-30	2026-04-22	Devuelto	266	374
487	2026-08-22	2026-08-30	Devuelto	475	327
488	2026-05-07	2026-06-06	Activo	51	200
489	2026-04-04	2026-04-27	Activo	266	75
490	2026-03-06	2026-04-01	Devuelto	462	432
491	2026-06-08	2026-07-06	Devuelto	382	391
492	2026-05-22	2026-06-14	Devuelto	192	376
493	2026-03-23	2026-04-21	Activo	271	89
494	2026-08-03	2026-08-22	Activo	49	279
495	2025-12-20	2026-01-13	Devuelto	152	361
496	2026-04-02	2026-04-27	Devuelto	223	447
497	2026-03-04	2026-04-03	Devuelto	310	11
498	2026-01-31	2026-02-23	Activo	29	462
499	2026-01-01	2026-01-24	Activo	260	422
500	2026-04-09	2026-04-30	Devuelto	299	275
501	2026-09-09	2026-10-09	Devuelto	399	480
502	2026-09-30	2026-10-10	Devuelto	13	258
503	2026-02-04	2026-02-27	Activo	31	61
504	2026-04-08	2026-04-29	Activo	110	384
505	2025-12-29	2026-01-23	Devuelto	435	495
506	2026-04-23	2026-05-06	Devuelto	380	324
507	2026-04-03	2026-05-01	Devuelto	26	157
508	2026-05-26	2026-06-15	Activo	146	56
\.


--
-- Data for Name: reserva; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.reserva (id_reserva, id_cliente, id_libro, fecha_reserva, estado) FROM stdin;
1	6	1	2026-11-30	Pendiente
2	7	4	2026-12-01	Pendiente
3	8	8	2026-11-28	Completada
4	34	97	2026-09-18	Completada
5	236	499	2026-05-08	Cancelada
6	474	153	2026-02-15	Completada
7	283	144	2026-09-29	Pendiente
8	156	463	2026-09-03	Cancelada
9	402	247	2026-10-21	Completada
10	498	71	2026-10-15	Completada
11	100	302	2026-07-12	Completada
12	139	41	2026-10-01	Pendiente
13	353	426	2026-04-08	Pendiente
14	422	21	2026-06-20	Completada
15	331	47	2026-11-10	Completada
16	61	440	2026-05-30	Cancelada
17	113	450	2026-09-04	Pendiente
18	289	257	2026-11-17	Pendiente
19	339	208	2026-09-22	Pendiente
20	456	157	2026-08-03	Completada
21	49	270	2026-04-19	Completada
22	229	218	2026-10-24	Cancelada
23	102	251	2026-08-01	Cancelada
24	16	480	2026-05-31	Completada
25	188	92	2026-06-11	Pendiente
26	408	448	2026-09-30	Pendiente
27	440	444	2026-03-07	Completada
28	19	138	2026-11-23	Pendiente
29	239	114	2026-12-02	Completada
30	125	413	2026-10-26	Completada
31	392	285	2026-04-19	Cancelada
32	427	412	2026-03-01	Pendiente
33	155	267	2026-05-30	Completada
34	410	497	2026-07-24	Cancelada
35	69	29	2026-10-06	Cancelada
36	265	420	2026-02-21	Cancelada
37	88	194	2026-04-07	Completada
38	409	136	2026-07-05	Cancelada
39	194	283	2026-10-20	Cancelada
40	419	59	2026-03-12	Cancelada
41	454	68	2026-02-17	Cancelada
42	182	376	2026-10-05	Pendiente
43	185	488	2026-09-26	Pendiente
44	79	222	2026-05-23	Cancelada
45	60	289	2026-04-04	Cancelada
46	341	50	2026-12-01	Cancelada
47	82	423	2026-04-03	Completada
48	286	232	2026-02-12	Pendiente
49	356	57	2026-07-25	Cancelada
50	145	173	2026-07-21	Cancelada
51	102	390	2026-10-06	Completada
52	311	17	2026-09-13	Pendiente
53	52	163	2026-03-16	Completada
54	457	194	2026-10-07	Completada
55	218	340	2026-05-02	Pendiente
56	158	242	2026-08-24	Pendiente
57	376	373	2026-07-20	Cancelada
58	432	327	2026-06-07	Cancelada
59	412	472	2026-06-28	Cancelada
60	251	445	2026-09-02	Completada
61	257	386	2026-05-26	Cancelada
62	42	445	2026-05-16	Completada
63	246	323	2026-08-23	Completada
64	331	385	2026-06-21	Cancelada
65	165	242	2026-07-18	Pendiente
66	158	496	2026-05-26	Pendiente
67	410	127	2026-08-10	Cancelada
68	312	457	2026-10-21	Completada
69	479	115	2026-10-03	Completada
70	42	221	2026-05-16	Cancelada
71	195	201	2026-11-07	Cancelada
72	180	112	2026-11-18	Pendiente
73	434	347	2026-04-01	Cancelada
74	226	290	2026-02-27	Cancelada
75	203	460	2026-11-21	Completada
76	293	496	2026-05-09	Pendiente
77	25	509	2026-05-01	Cancelada
78	303	43	2026-10-16	Completada
79	456	333	2026-07-08	Completada
80	84	66	2026-08-05	Cancelada
81	210	144	2026-08-22	Cancelada
82	462	346	2026-06-02	Pendiente
83	285	267	2026-03-23	Cancelada
84	466	176	2026-07-10	Cancelada
85	342	239	2026-10-12	Completada
86	468	45	2026-04-14	Completada
87	180	8	2026-02-17	Completada
88	289	254	2026-05-15	Pendiente
89	287	156	2026-09-24	Pendiente
90	264	510	2026-07-27	Completada
91	58	110	2026-10-05	Completada
92	37	480	2026-11-02	Pendiente
93	96	403	2026-06-16	Completada
94	136	193	2026-07-01	Pendiente
95	334	328	2026-05-31	Pendiente
96	275	341	2026-11-08	Completada
97	192	424	2026-04-24	Completada
98	216	272	2026-04-21	Cancelada
99	194	156	2026-04-20	Completada
100	170	323	2026-04-18	Pendiente
101	192	404	2026-02-15	Completada
102	443	421	2026-09-26	Cancelada
103	382	365	2026-06-22	Cancelada
104	494	117	2026-05-11	Pendiente
105	257	420	2026-11-09	Completada
106	154	101	2026-09-23	Cancelada
107	206	400	2026-09-29	Pendiente
108	59	182	2026-07-16	Pendiente
109	146	315	2026-08-28	Cancelada
110	253	260	2026-10-23	Completada
111	264	403	2026-04-01	Pendiente
112	58	510	2026-05-14	Pendiente
113	291	192	2026-02-11	Cancelada
114	296	448	2026-11-11	Completada
115	362	74	2026-04-20	Pendiente
116	202	69	2026-03-27	Completada
117	62	2	2026-05-24	Cancelada
118	130	328	2026-02-14	Pendiente
119	186	186	2026-08-15	Completada
120	178	455	2026-09-11	Cancelada
121	457	419	2026-04-11	Completada
122	272	297	2026-06-13	Pendiente
123	314	225	2026-12-05	Cancelada
124	365	488	2026-07-31	Completada
125	394	336	2026-06-22	Completada
126	332	94	2026-02-26	Pendiente
127	380	245	2026-11-13	Pendiente
128	54	182	2026-09-20	Pendiente
129	388	8	2026-11-08	Completada
130	364	220	2026-12-01	Cancelada
131	367	308	2026-08-13	Pendiente
132	325	3	2026-04-08	Cancelada
133	327	296	2026-08-07	Pendiente
134	292	411	2026-12-02	Cancelada
135	170	487	2026-08-03	Completada
136	130	239	2026-11-23	Pendiente
137	40	288	2026-06-20	Pendiente
138	292	164	2026-03-18	Completada
139	184	437	2026-04-05	Pendiente
140	368	366	2026-08-18	Cancelada
141	339	6	2026-07-14	Pendiente
142	441	402	2026-07-15	Cancelada
143	114	101	2026-06-11	Completada
144	408	131	2026-12-02	Completada
145	125	74	2026-10-13	Cancelada
146	215	261	2026-07-25	Cancelada
147	146	138	2026-04-17	Cancelada
148	270	474	2026-04-30	Completada
149	286	145	2026-10-23	Completada
150	473	135	2026-11-03	Completada
151	386	393	2026-05-03	Cancelada
152	108	234	2026-09-20	Completada
153	504	219	2026-05-12	Cancelada
154	262	267	2026-06-14	Pendiente
155	100	483	2026-11-25	Pendiente
156	239	282	2026-04-16	Cancelada
157	420	293	2026-10-20	Completada
158	347	430	2026-08-12	Completada
159	485	248	2026-07-21	Cancelada
160	105	38	2026-04-25	Cancelada
161	126	155	2026-05-10	Cancelada
162	386	64	2026-11-07	Cancelada
163	475	276	2026-08-17	Cancelada
164	102	101	2026-11-14	Completada
165	79	433	2026-05-22	Completada
166	137	19	2026-05-14	Completada
167	104	222	2026-06-16	Cancelada
168	506	365	2026-03-13	Cancelada
169	381	29	2026-06-02	Completada
170	448	2	2026-08-05	Cancelada
171	508	283	2026-07-05	Pendiente
172	404	186	2026-04-20	Completada
173	410	316	2026-07-12	Cancelada
174	327	391	2026-05-26	Cancelada
175	423	379	2026-10-20	Pendiente
176	223	32	2026-03-26	Completada
177	372	87	2026-12-04	Completada
178	378	60	2026-10-22	Cancelada
179	150	68	2026-07-08	Pendiente
180	264	162	2026-08-04	Cancelada
181	151	168	2026-08-01	Pendiente
182	49	332	2026-10-18	Cancelada
183	156	79	2026-08-19	Completada
184	481	51	2026-07-01	Pendiente
185	127	377	2026-07-13	Completada
186	128	208	2026-12-06	Completada
187	489	333	2026-05-22	Pendiente
188	319	108	2026-02-14	Cancelada
189	290	187	2026-05-15	Completada
190	362	100	2026-11-20	Cancelada
191	191	378	2026-04-08	Cancelada
192	202	229	2026-08-27	Completada
193	452	16	2026-08-07	Cancelada
194	439	290	2026-10-01	Completada
195	476	491	2026-08-01	Completada
196	97	507	2026-12-01	Completada
197	76	35	2026-11-24	Pendiente
198	195	259	2026-03-01	Pendiente
199	89	461	2026-06-10	Cancelada
200	224	137	2026-07-16	Completada
201	417	76	2026-06-03	Cancelada
202	453	239	2026-11-22	Completada
203	326	251	2026-06-13	Pendiente
204	14	252	2026-10-21	Completada
205	348	322	2026-07-12	Cancelada
206	380	378	2026-12-01	Pendiente
207	157	505	2026-07-13	Completada
208	157	237	2026-04-04	Cancelada
209	367	459	2026-04-09	Pendiente
210	105	94	2026-05-29	Cancelada
211	267	14	2026-02-23	Completada
212	236	140	2026-07-28	Completada
213	480	503	2026-09-04	Completada
214	469	431	2026-04-29	Cancelada
215	367	306	2026-08-16	Cancelada
216	200	457	2026-09-06	Pendiente
217	459	508	2026-10-22	Cancelada
218	506	192	2026-08-21	Pendiente
219	326	192	2026-03-29	Pendiente
220	379	198	2026-09-12	Cancelada
221	465	129	2026-07-11	Completada
222	375	377	2026-09-10	Pendiente
223	351	200	2026-06-14	Pendiente
224	319	309	2026-04-20	Pendiente
225	131	107	2026-10-17	Completada
226	21	458	2026-03-20	Pendiente
227	408	431	2026-03-24	Cancelada
228	330	308	2026-08-17	Completada
229	205	257	2026-03-11	Completada
230	244	348	2026-04-28	Pendiente
231	496	96	2026-06-01	Completada
232	45	31	2026-11-23	Pendiente
233	23	486	2026-10-11	Pendiente
234	222	201	2026-11-29	Cancelada
235	507	13	2026-06-18	Completada
236	284	20	2026-06-04	Completada
237	505	409	2026-11-28	Completada
238	53	441	2026-03-04	Completada
239	411	391	2026-06-09	Cancelada
240	421	85	2026-10-27	Cancelada
241	504	26	2026-12-04	Completada
242	69	370	2026-06-07	Cancelada
243	377	79	2026-06-14	Completada
244	155	133	2026-04-04	Cancelada
245	381	162	2026-05-20	Completada
246	386	468	2026-03-07	Cancelada
247	155	418	2026-08-03	Cancelada
248	198	270	2026-08-16	Completada
249	354	65	2026-04-27	Pendiente
250	50	191	2026-08-20	Cancelada
251	303	256	2026-07-10	Cancelada
252	28	269	2026-09-28	Pendiente
253	273	82	2026-08-11	Cancelada
254	145	62	2026-10-30	Cancelada
255	45	198	2026-10-29	Completada
256	490	97	2026-05-24	Pendiente
257	280	461	2026-05-01	Cancelada
258	331	234	2026-06-03	Cancelada
259	458	150	2026-07-20	Completada
260	276	18	2026-03-28	Pendiente
261	490	223	2026-11-22	Completada
262	117	194	2026-09-23	Pendiente
263	125	56	2026-11-30	Completada
264	229	62	2026-08-16	Cancelada
265	222	49	2026-03-20	Cancelada
266	408	174	2026-05-13	Completada
267	178	107	2026-07-21	Pendiente
268	163	33	2026-08-13	Pendiente
269	163	212	2026-08-01	Cancelada
270	367	77	2026-08-08	Completada
271	374	338	2026-05-23	Cancelada
272	449	397	2026-08-27	Completada
273	167	41	2026-03-16	Pendiente
274	491	330	2026-08-30	Pendiente
275	105	403	2026-10-30	Pendiente
276	68	472	2026-04-25	Cancelada
277	26	159	2026-04-24	Cancelada
278	448	260	2026-11-06	Cancelada
279	362	289	2026-05-30	Cancelada
280	240	204	2026-09-12	Pendiente
281	207	141	2026-07-13	Pendiente
282	334	259	2026-11-26	Pendiente
283	279	430	2026-09-15	Cancelada
284	146	352	2026-09-21	Completada
285	47	509	2026-02-20	Pendiente
286	410	99	2026-02-20	Completada
287	484	362	2026-06-09	Completada
288	147	232	2026-08-09	Pendiente
289	114	227	2026-03-27	Completada
290	310	217	2026-04-09	Cancelada
291	380	18	2026-10-24	Pendiente
292	500	379	2026-10-21	Pendiente
293	352	320	2026-09-01	Pendiente
294	141	268	2026-06-22	Cancelada
295	433	430	2026-12-03	Pendiente
296	119	225	2026-05-19	Pendiente
297	100	483	2026-02-25	Cancelada
298	493	359	2026-05-29	Cancelada
299	26	225	2026-03-06	Cancelada
300	77	314	2026-05-23	Pendiente
301	41	331	2026-11-11	Completada
302	330	387	2026-02-23	Cancelada
303	198	507	2026-09-14	Completada
304	503	50	2026-11-03	Cancelada
305	65	211	2026-04-24	Completada
306	302	200	2026-11-18	Cancelada
307	162	446	2026-11-26	Cancelada
308	36	444	2026-08-31	Pendiente
309	276	195	2026-02-13	Cancelada
310	10	304	2026-09-21	Cancelada
311	73	451	2026-07-29	Pendiente
312	449	371	2026-07-12	Completada
313	346	83	2026-06-16	Completada
314	100	225	2026-07-06	Pendiente
315	161	44	2026-08-31	Pendiente
316	269	478	2026-06-04	Completada
317	181	340	2026-11-25	Completada
318	86	100	2026-07-23	Pendiente
319	179	222	2026-11-24	Pendiente
320	213	139	2026-11-08	Cancelada
321	201	439	2026-12-05	Pendiente
322	484	234	2026-03-20	Pendiente
323	165	177	2026-08-11	Completada
324	106	412	2026-10-25	Pendiente
325	35	272	2026-02-15	Pendiente
326	438	86	2026-03-13	Completada
327	467	182	2026-07-02	Pendiente
328	228	174	2026-08-08	Pendiente
329	362	487	2026-07-16	Completada
330	249	247	2026-08-14	Completada
331	365	485	2026-03-11	Pendiente
332	284	22	2026-02-22	Pendiente
333	68	81	2026-04-23	Pendiente
334	200	202	2026-09-17	Pendiente
335	124	7	2026-07-27	Cancelada
336	248	405	2026-11-20	Pendiente
337	101	398	2026-09-29	Completada
338	96	64	2026-11-11	Completada
339	491	104	2026-08-29	Pendiente
340	238	62	2026-10-12	Cancelada
341	283	509	2026-05-22	Completada
342	78	502	2026-05-09	Pendiente
343	72	66	2026-07-14	Pendiente
344	190	275	2026-09-16	Pendiente
345	504	124	2026-03-30	Cancelada
346	34	68	2026-06-08	Completada
347	282	62	2026-05-15	Completada
348	366	358	2026-03-03	Cancelada
349	232	388	2026-05-31	Cancelada
350	246	249	2026-03-18	Completada
351	363	438	2026-07-26	Completada
352	472	199	2026-08-10	Cancelada
353	124	427	2026-03-07	Completada
354	369	160	2026-03-28	Completada
355	28	270	2026-10-22	Pendiente
356	46	508	2026-03-11	Pendiente
357	449	146	2026-06-15	Completada
358	258	32	2026-08-30	Cancelada
359	57	474	2026-03-28	Cancelada
360	432	68	2026-05-16	Completada
361	429	357	2026-04-27	Pendiente
362	221	392	2026-03-05	Cancelada
363	266	122	2026-03-30	Cancelada
364	78	57	2026-09-13	Completada
365	150	322	2026-04-06	Cancelada
366	486	92	2026-10-22	Cancelada
367	429	488	2026-10-03	Cancelada
368	46	38	2026-10-24	Pendiente
369	230	338	2026-08-15	Completada
370	136	241	2026-12-02	Cancelada
371	287	65	2026-10-14	Pendiente
372	458	313	2026-08-05	Pendiente
373	313	446	2026-05-31	Completada
374	407	484	2026-05-28	Pendiente
375	47	5	2026-04-09	Completada
376	310	165	2026-05-01	Pendiente
377	292	92	2026-09-23	Completada
378	317	180	2026-06-26	Pendiente
379	492	471	2026-08-28	Completada
380	118	352	2026-11-03	Cancelada
381	264	340	2026-12-05	Pendiente
382	127	272	2026-11-12	Completada
383	78	242	2026-04-22	Completada
384	504	55	2026-07-04	Completada
385	201	364	2026-05-20	Pendiente
386	154	137	2026-05-05	Pendiente
387	148	162	2026-02-12	Completada
388	482	34	2026-02-23	Completada
389	279	424	2026-04-17	Completada
390	448	278	2026-11-02	Completada
391	146	272	2026-04-26	Completada
392	203	223	2026-11-11	Pendiente
393	90	306	2026-08-14	Pendiente
394	44	232	2026-05-21	Cancelada
395	29	430	2026-12-06	Completada
396	137	317	2026-07-28	Cancelada
397	228	9	2026-04-22	Cancelada
398	177	452	2026-08-23	Cancelada
399	57	123	2026-09-02	Pendiente
400	412	305	2026-07-05	Pendiente
401	259	490	2026-09-07	Completada
402	437	332	2026-06-21	Cancelada
403	503	127	2026-09-21	Completada
404	205	176	2026-11-14	Completada
405	422	403	2026-09-05	Pendiente
406	26	479	2026-04-30	Cancelada
407	212	341	2026-09-30	Pendiente
408	418	273	2026-03-30	Completada
409	467	125	2026-10-31	Completada
410	446	280	2026-02-27	Completada
411	242	111	2026-03-28	Cancelada
412	200	406	2026-07-29	Pendiente
413	114	228	2026-11-06	Cancelada
414	417	256	2026-06-28	Pendiente
415	384	132	2026-09-28	Cancelada
416	362	485	2026-08-04	Pendiente
417	224	159	2026-04-05	Pendiente
418	160	469	2026-03-06	Cancelada
419	252	327	2026-02-12	Completada
420	59	303	2026-04-06	Completada
421	361	493	2026-03-31	Pendiente
422	508	282	2026-07-27	Pendiente
423	162	372	2026-03-27	Completada
424	54	367	2026-04-08	Cancelada
425	16	250	2026-09-23	Pendiente
426	464	47	2026-09-21	Completada
427	316	494	2026-06-22	Cancelada
428	69	72	2026-05-26	Pendiente
429	74	159	2026-10-17	Completada
430	157	377	2026-06-27	Pendiente
431	432	130	2026-09-02	Pendiente
432	261	63	2026-08-05	Completada
433	106	60	2026-03-12	Completada
434	378	261	2026-07-10	Completada
435	36	66	2026-03-12	Cancelada
436	296	327	2026-08-14	Cancelada
437	230	65	2026-02-11	Cancelada
438	50	380	2026-05-28	Completada
439	215	161	2026-02-15	Completada
440	80	314	2026-09-14	Pendiente
441	386	235	2026-11-28	Pendiente
442	182	106	2026-05-31	Completada
443	409	39	2026-07-21	Completada
444	50	498	2026-10-17	Cancelada
445	409	137	2026-05-22	Pendiente
446	469	256	2026-10-20	Cancelada
447	380	110	2026-09-15	Pendiente
448	453	80	2026-08-23	Pendiente
449	471	310	2026-08-13	Cancelada
450	108	204	2026-06-12	Cancelada
451	177	488	2026-04-21	Pendiente
452	172	428	2026-02-17	Cancelada
453	393	302	2026-10-12	Cancelada
454	131	281	2026-11-03	Cancelada
455	329	408	2026-11-29	Cancelada
456	479	481	2026-06-21	Completada
457	298	474	2026-03-14	Pendiente
458	172	101	2026-11-06	Cancelada
459	332	142	2026-12-05	Cancelada
460	224	47	2026-03-07	Cancelada
461	40	409	2026-03-19	Completada
462	149	413	2026-07-14	Cancelada
463	370	243	2026-04-16	Pendiente
464	143	290	2026-09-04	Cancelada
465	207	356	2026-07-04	Cancelada
466	495	407	2026-10-20	Pendiente
467	87	1	2026-08-02	Completada
468	479	321	2026-11-03	Pendiente
469	28	163	2026-07-31	Pendiente
470	111	421	2026-04-10	Pendiente
471	203	403	2026-09-04	Completada
472	448	161	2026-10-21	Pendiente
473	64	249	2026-05-11	Cancelada
474	452	179	2026-03-01	Cancelada
475	128	206	2026-06-05	Completada
476	389	95	2026-09-11	Completada
477	241	377	2026-12-03	Pendiente
478	344	33	2026-10-23	Pendiente
479	124	190	2026-06-25	Cancelada
480	414	147	2026-12-04	Cancelada
481	145	499	2026-03-08	Completada
482	390	43	2026-03-19	Pendiente
483	173	220	2026-07-06	Cancelada
484	463	484	2026-08-21	Cancelada
485	337	167	2026-09-23	Cancelada
486	508	310	2026-05-17	Completada
487	274	504	2026-10-14	Completada
488	316	166	2026-06-24	Pendiente
489	426	145	2026-02-13	Cancelada
490	12	380	2026-02-13	Completada
491	385	200	2026-11-24	Completada
492	459	83	2026-02-13	Pendiente
493	28	91	2026-06-25	Completada
494	263	435	2026-04-16	Completada
495	291	446	2026-08-13	Pendiente
496	208	190	2026-05-14	Completada
497	329	276	2026-12-02	Completada
498	251	356	2026-08-18	Completada
499	119	42	2026-11-22	Cancelada
500	201	218	2026-06-25	Cancelada
501	278	142	2026-04-06	Completada
502	163	356	2026-03-30	Cancelada
503	267	140	2026-11-05	Completada
\.


--
-- Data for Name: sucursal; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.sucursal (id_sucursal, nombre, direccion, telefono) FROM stdin;
1	Sucursal Centro	Av. Independencia 405, Col. Centro	9511112233
2	Sucursal Norte	Calz. Porfirio Díaz 120, Reforma	9514445566
3	Sucursal Sur	Av. Universidad 890, Ex-Hacienda Candiani	9517778899
4	Sucursal Centro 1	Calle Macedonio Alcalá 427, Col. Azucenas	9510643200
5	Sucursal Reforma 2	Av. Independencia 293, Col. Montoya	9513892469
6	Sucursal Candiani 3	Calle Hidalgo 779, Col. Santa Rosa	9519694511
7	Sucursal Xoxocotlán 4	Av. Ferrocarril 845, Col. Reforma	9511940856
8	Sucursal Jalatlaco 5	Calle Morelos 889, Col. Reforma	9518107141
9	Sucursal Volcanes 6	Av. Juárez 386, Col. Estrella	9514653459
10	Sucursal Estrella 7	Calle Allende 894, Col. Azucenas	9513551082
11	Sucursal Montoya 8	Av. Juárez 675, Col. Xoxocotlán	9516372969
12	Sucursal Santa Rosa 9	Av. Universidad 455, Col. Jalatlaco	9511214804
13	Sucursal San Felipe 10	Av. Ferrocarril 946, Col. Pueblo Nuevo	9511810774
14	Sucursal Palomares 11	Av. Ferrocarril 117, Col. Xoxocotlán	9516473521
15	Sucursal Pueblo Nuevo 12	Calle Allende 119, Col. Reforma	9511117932
16	Sucursal Cinco Señores 13	Calle Morelos 277, Col. Candiani	9519454676
17	Sucursal Del Maestro 14	Calz. Porfirio Díaz 420, Col. San Felipe	9511672996
18	Sucursal Azucenas 15	Av. Independencia 554, Col. Del Maestro	9517656140
19	Sucursal Centro 16	Av. Juárez 378, Col. Centro	9518950909
20	Sucursal Reforma 17	Av. Independencia 426, Col. Jalatlaco	9515424793
21	Sucursal Candiani 18	Calle Allende 198, Col. Jalatlaco	9513936870
22	Sucursal Xoxocotlán 19	Calle Allende 843, Col. Volcanes	9513346258
23	Sucursal Jalatlaco 20	Calle Morelos 239, Col. Jalatlaco	9516547074
24	Sucursal Volcanes 21	Av. Ferrocarril 675, Col. Santa Rosa	9515965957
25	Sucursal Estrella 22	Av. Universidad 900, Col. Santa Rosa	9516461457
26	Sucursal Montoya 23	Calz. Porfirio Díaz 541, Col. Azucenas	9510896174
27	Sucursal Santa Rosa 24	Av. Independencia 696, Col. Cinco Señores	9517511936
28	Sucursal San Felipe 25	Calle Hidalgo 897, Col. Azucenas	9511480503
29	Sucursal Palomares 26	Av. Universidad 231, Col. Jalatlaco	9512642347
30	Sucursal Pueblo Nuevo 27	Calz. Porfirio Díaz 657, Col. Santa Rosa	9513641379
31	Sucursal Cinco Señores 28	Calle Allende 795, Col. Azucenas	9519450803
32	Sucursal Del Maestro 29	Av. Ferrocarril 290, Col. Estrella	9519953733
33	Sucursal Azucenas 30	Av. Ferrocarril 605, Col. Azucenas	9515792176
34	Sucursal Centro 31	Av. Símbolos Patrios 181, Col. Cinco Señores	9514712079
35	Sucursal Reforma 32	Calle Hidalgo 650, Col. Estrella	9518257007
36	Sucursal Candiani 33	Av. Independencia 998, Col. Candiani	9514623837
37	Sucursal Xoxocotlán 34	Calle Hidalgo 675, Col. Del Maestro	9518745952
38	Sucursal Jalatlaco 35	Calle Hidalgo 806, Col. Candiani	9510478533
39	Sucursal Volcanes 36	Calle Hidalgo 999, Col. Cinco Señores	9516740780
40	Sucursal Estrella 37	Av. Símbolos Patrios 715, Col. Del Maestro	9519132837
41	Sucursal Montoya 38	Av. Juárez 916, Col. Azucenas	9515325581
42	Sucursal Santa Rosa 39	Calle Hidalgo 488, Col. Del Maestro	9515113390
43	Sucursal San Felipe 40	Calle Allende 429, Col. Volcanes	9516330296
44	Sucursal Palomares 41	Av. Universidad 475, Col. Pueblo Nuevo	9519245688
45	Sucursal Pueblo Nuevo 42	Av. Universidad 461, Col. Candiani	9514306905
46	Sucursal Cinco Señores 43	Av. Juárez 957, Col. Del Maestro	9511181825
47	Sucursal Del Maestro 44	Av. Universidad 598, Col. Del Maestro	9511724763
48	Sucursal Azucenas 45	Av. Símbolos Patrios 843, Col. Azucenas	9517512069
49	Sucursal Centro 46	Calle Morelos 485, Col. San Felipe	9517880776
50	Sucursal Reforma 47	Av. Juárez 342, Col. Montoya	9514004410
51	Sucursal Candiani 48	Av. Universidad 271, Col. Azucenas	9517314808
52	Sucursal Xoxocotlán 49	Calle Hidalgo 530, Col. Pueblo Nuevo	9518330546
53	Sucursal Jalatlaco 50	Calle Allende 169, Col. Centro	9511736403
54	Sucursal Volcanes 51	Av. Universidad 731, Col. Santa Rosa	9511511117
55	Sucursal Estrella 52	Av. Ferrocarril 171, Col. Volcanes	9511314049
56	Sucursal Montoya 53	Av. Símbolos Patrios 183, Col. Estrella	9518323452
57	Sucursal Santa Rosa 54	Av. Ferrocarril 421, Col. Del Maestro	9510373148
58	Sucursal San Felipe 55	Av. Ferrocarril 554, Col. Jalatlaco	9519973860
59	Sucursal Palomares 56	Av. Ferrocarril 445, Col. Centro	9514216963
60	Sucursal Pueblo Nuevo 57	Av. Universidad 105, Col. Reforma	9516005127
61	Sucursal Cinco Señores 58	Calz. Porfirio Díaz 851, Col. Centro	9515428728
62	Sucursal Del Maestro 59	Calz. Porfirio Díaz 675, Col. Candiani	9515266019
63	Sucursal Azucenas 60	Av. Símbolos Patrios 722, Col. Santa Rosa	9519171411
64	Sucursal Centro 61	Calle Hidalgo 289, Col. Montoya	9514407957
65	Sucursal Reforma 62	Av. Universidad 948, Col. Jalatlaco	9518305011
66	Sucursal Candiani 63	Av. Símbolos Patrios 851, Col. Reforma	9510048012
67	Sucursal Xoxocotlán 64	Calle Allende 628, Col. Palomares	9516384883
68	Sucursal Jalatlaco 65	Calle Macedonio Alcalá 514, Col. Cinco Señores	9511855331
69	Sucursal Volcanes 66	Calle Morelos 676, Col. Xoxocotlán	9516085302
70	Sucursal Estrella 67	Av. Juárez 188, Col. Volcanes	9517990390
71	Sucursal Montoya 68	Av. Universidad 420, Col. Palomares	9510187861
72	Sucursal Santa Rosa 69	Calle Allende 961, Col. Montoya	9514871901
73	Sucursal San Felipe 70	Av. Juárez 381, Col. Montoya	9518634380
74	Sucursal Palomares 71	Calle Hidalgo 506, Col. Estrella	9512984359
75	Sucursal Pueblo Nuevo 72	Av. Universidad 220, Col. Montoya	9512114150
76	Sucursal Cinco Señores 73	Av. Ferrocarril 947, Col. Volcanes	9515479455
77	Sucursal Del Maestro 74	Calle Allende 857, Col. Xoxocotlán	9510528032
78	Sucursal Azucenas 75	Calle Allende 294, Col. Estrella	9519388910
79	Sucursal Centro 76	Av. Independencia 525, Col. Candiani	9510444691
80	Sucursal Reforma 77	Calz. Porfirio Díaz 167, Col. Centro	9518564751
81	Sucursal Candiani 78	Calz. Porfirio Díaz 455, Col. Candiani	9518134752
82	Sucursal Xoxocotlán 79	Av. Ferrocarril 562, Col. Candiani	9512833903
83	Sucursal Jalatlaco 80	Calle Allende 698, Col. San Felipe	9517899633
84	Sucursal Volcanes 81	Av. Universidad 742, Col. Montoya	9513011142
85	Sucursal Estrella 82	Calle Hidalgo 243, Col. Palomares	9514978518
86	Sucursal Montoya 83	Av. Juárez 575, Col. Palomares	9515680076
87	Sucursal Santa Rosa 84	Calle Morelos 881, Col. Centro	9514316377
88	Sucursal San Felipe 85	Av. Universidad 337, Col. Palomares	9510093205
89	Sucursal Palomares 86	Av. Símbolos Patrios 486, Col. Montoya	9517004967
90	Sucursal Pueblo Nuevo 87	Av. Símbolos Patrios 402, Col. Palomares	9510082404
91	Sucursal Cinco Señores 88	Calle Hidalgo 951, Col. Xoxocotlán	9519429397
92	Sucursal Del Maestro 89	Av. Universidad 940, Col. Estrella	9519396213
93	Sucursal Azucenas 90	Av. Juárez 863, Col. Xoxocotlán	9513334524
94	Sucursal Centro 91	Av. Juárez 682, Col. Cinco Señores	9512779643
95	Sucursal Reforma 92	Calle Morelos 562, Col. Azucenas	9515995995
96	Sucursal Candiani 93	Calle Allende 200, Col. Montoya	9516868649
97	Sucursal Xoxocotlán 94	Calle Hidalgo 449, Col. San Felipe	9514416480
98	Sucursal Jalatlaco 95	Calz. Porfirio Díaz 821, Col. Pueblo Nuevo	9513892325
99	Sucursal Volcanes 96	Av. Universidad 689, Col. Azucenas	9518128557
100	Sucursal Estrella 97	Av. Ferrocarril 973, Col. Volcanes	9516967655
101	Sucursal Montoya 98	Av. Ferrocarril 592, Col. Del Maestro	9510797675
102	Sucursal Santa Rosa 99	Calle Allende 809, Col. Centro	9513855139
103	Sucursal San Felipe 100	Calle Morelos 807, Col. Candiani	9517080376
104	Sucursal Palomares 101	Calle Hidalgo 177, Col. Cinco Señores	9514541252
105	Sucursal Pueblo Nuevo 102	Av. Independencia 617, Col. Cinco Señores	9511565771
106	Sucursal Cinco Señores 103	Calz. Porfirio Díaz 800, Col. Montoya	9517186627
107	Sucursal Del Maestro 104	Calle Allende 367, Col. Centro	9513902396
108	Sucursal Azucenas 105	Av. Universidad 795, Col. Cinco Señores	9511518645
109	Sucursal Centro 106	Av. Independencia 262, Col. Volcanes	9510994524
110	Sucursal Reforma 107	Calle Hidalgo 510, Col. Volcanes	9519407538
111	Sucursal Candiani 108	Av. Independencia 973, Col. Reforma	9514057719
112	Sucursal Xoxocotlán 109	Calle Allende 729, Col. Santa Rosa	9516059606
113	Sucursal Jalatlaco 110	Calle Macedonio Alcalá 534, Col. Xoxocotlán	9514891447
114	Sucursal Volcanes 111	Calz. Porfirio Díaz 190, Col. Estrella	9517188706
115	Sucursal Estrella 112	Calle Hidalgo 176, Col. Centro	9510595616
116	Sucursal Montoya 113	Calle Hidalgo 489, Col. Jalatlaco	9517402459
117	Sucursal Santa Rosa 114	Calz. Porfirio Díaz 759, Col. Jalatlaco	9514723521
118	Sucursal San Felipe 115	Calle Macedonio Alcalá 598, Col. Pueblo Nuevo	9514623662
119	Sucursal Palomares 116	Av. Independencia 647, Col. Montoya	9518438621
120	Sucursal Pueblo Nuevo 117	Av. Juárez 162, Col. Pueblo Nuevo	9519710589
121	Sucursal Cinco Señores 118	Av. Juárez 874, Col. Palomares	9510207037
122	Sucursal Del Maestro 119	Calle Hidalgo 710, Col. Reforma	9515184568
123	Sucursal Azucenas 120	Calz. Porfirio Díaz 517, Col. Pueblo Nuevo	9514561165
124	Sucursal Centro 121	Av. Juárez 159, Col. Del Maestro	9511617147
125	Sucursal Reforma 122	Calz. Porfirio Díaz 187, Col. Santa Rosa	9512293094
126	Sucursal Candiani 123	Calle Macedonio Alcalá 901, Col. San Felipe	9516744645
127	Sucursal Xoxocotlán 124	Calz. Porfirio Díaz 744, Col. Reforma	9518590016
128	Sucursal Jalatlaco 125	Calle Hidalgo 508, Col. Del Maestro	9519158821
129	Sucursal Volcanes 126	Av. Juárez 300, Col. Azucenas	9514471723
130	Sucursal Estrella 127	Av. Universidad 231, Col. Cinco Señores	9518736004
131	Sucursal Montoya 128	Av. Independencia 614, Col. San Felipe	9517428965
132	Sucursal Santa Rosa 129	Av. Ferrocarril 797, Col. Xoxocotlán	9519885056
133	Sucursal San Felipe 130	Calz. Porfirio Díaz 879, Col. Jalatlaco	9519030326
134	Sucursal Palomares 131	Calle Macedonio Alcalá 574, Col. Palomares	9510523306
135	Sucursal Pueblo Nuevo 132	Av. Ferrocarril 664, Col. Azucenas	9512142109
136	Sucursal Cinco Señores 133	Calle Allende 645, Col. Candiani	9515132237
137	Sucursal Del Maestro 134	Av. Juárez 796, Col. Pueblo Nuevo	9515847502
138	Sucursal Azucenas 135	Calle Macedonio Alcalá 933, Col. Azucenas	9510171677
139	Sucursal Centro 136	Calle Macedonio Alcalá 774, Col. Pueblo Nuevo	9513245877
140	Sucursal Reforma 137	Av. Independencia 709, Col. Santa Rosa	9512256805
141	Sucursal Candiani 138	Calz. Porfirio Díaz 112, Col. Montoya	9515179346
142	Sucursal Xoxocotlán 139	Calle Hidalgo 138, Col. Del Maestro	9519537746
143	Sucursal Jalatlaco 140	Calz. Porfirio Díaz 945, Col. Azucenas	9518242289
144	Sucursal Volcanes 141	Calle Hidalgo 181, Col. Candiani	9512067265
145	Sucursal Estrella 142	Calle Morelos 331, Col. Candiani	9510095219
146	Sucursal Montoya 143	Calle Macedonio Alcalá 564, Col. Cinco Señores	9516310718
147	Sucursal Santa Rosa 144	Calle Allende 174, Col. Centro	9519728027
148	Sucursal San Felipe 145	Calle Allende 350, Col. Reforma	9514416511
149	Sucursal Palomares 146	Av. Universidad 888, Col. San Felipe	9514326038
150	Sucursal Pueblo Nuevo 147	Av. Símbolos Patrios 330, Col. Reforma	9512902376
151	Sucursal Cinco Señores 148	Av. Ferrocarril 908, Col. Azucenas	9517881332
152	Sucursal Del Maestro 149	Calle Macedonio Alcalá 951, Col. Azucenas	9513021845
153	Sucursal Azucenas 150	Calz. Porfirio Díaz 281, Col. Estrella	9510742049
154	Sucursal Centro 151	Calle Macedonio Alcalá 797, Col. Pueblo Nuevo	9511521730
155	Sucursal Reforma 152	Calle Hidalgo 836, Col. Pueblo Nuevo	9512847157
156	Sucursal Candiani 153	Av. Independencia 338, Col. Palomares	9519408182
157	Sucursal Xoxocotlán 154	Calle Macedonio Alcalá 793, Col. Montoya	9516970523
158	Sucursal Jalatlaco 155	Av. Símbolos Patrios 998, Col. San Felipe	9516347757
159	Sucursal Volcanes 156	Calle Macedonio Alcalá 844, Col. Xoxocotlán	9514928985
160	Sucursal Estrella 157	Av. Símbolos Patrios 105, Col. Pueblo Nuevo	9511391225
161	Sucursal Montoya 158	Av. Ferrocarril 116, Col. Pueblo Nuevo	9518870114
162	Sucursal Santa Rosa 159	Calz. Porfirio Díaz 287, Col. Jalatlaco	9512404812
163	Sucursal San Felipe 160	Av. Universidad 476, Col. Del Maestro	9516388431
164	Sucursal Palomares 161	Calle Macedonio Alcalá 379, Col. Reforma	9510825633
165	Sucursal Pueblo Nuevo 162	Av. Ferrocarril 634, Col. Candiani	9518220898
166	Sucursal Cinco Señores 163	Calle Macedonio Alcalá 610, Col. Volcanes	9515514957
167	Sucursal Del Maestro 164	Av. Universidad 476, Col. San Felipe	9519123665
168	Sucursal Azucenas 165	Calle Hidalgo 846, Col. Pueblo Nuevo	9513605642
169	Sucursal Centro 166	Calle Hidalgo 449, Col. Montoya	9511949235
170	Sucursal Reforma 167	Av. Universidad 400, Col. Xoxocotlán	9519996825
171	Sucursal Candiani 168	Av. Universidad 795, Col. Montoya	9518903992
172	Sucursal Xoxocotlán 169	Av. Universidad 190, Col. Reforma	9513173903
173	Sucursal Jalatlaco 170	Av. Ferrocarril 954, Col. Pueblo Nuevo	9513003887
174	Sucursal Volcanes 171	Av. Símbolos Patrios 156, Col. Reforma	9515243156
175	Sucursal Estrella 172	Av. Ferrocarril 796, Col. Del Maestro	9511890940
176	Sucursal Montoya 173	Calle Hidalgo 787, Col. Del Maestro	9519246715
177	Sucursal Santa Rosa 174	Av. Juárez 340, Col. San Felipe	9515242286
178	Sucursal San Felipe 175	Calle Allende 954, Col. Xoxocotlán	9513002707
179	Sucursal Palomares 176	Av. Ferrocarril 144, Col. Cinco Señores	9512801799
180	Sucursal Pueblo Nuevo 177	Calle Morelos 869, Col. San Felipe	9514301842
181	Sucursal Cinco Señores 178	Av. Independencia 700, Col. Jalatlaco	9511360119
182	Sucursal Del Maestro 179	Calz. Porfirio Díaz 499, Col. Palomares	9511301330
183	Sucursal Azucenas 180	Av. Universidad 167, Col. Palomares	9519405379
184	Sucursal Centro 181	Calle Allende 310, Col. Santa Rosa	9515342380
185	Sucursal Reforma 182	Calle Hidalgo 981, Col. Jalatlaco	9511826026
186	Sucursal Candiani 183	Calle Macedonio Alcalá 323, Col. Cinco Señores	9511134949
187	Sucursal Xoxocotlán 184	Calle Macedonio Alcalá 116, Col. Montoya	9513316586
188	Sucursal Jalatlaco 185	Calle Macedonio Alcalá 446, Col. Candiani	9513200860
189	Sucursal Volcanes 186	Av. Símbolos Patrios 616, Col. Palomares	9516710706
190	Sucursal Estrella 187	Calle Hidalgo 287, Col. Azucenas	9510424075
191	Sucursal Montoya 188	Av. Independencia 980, Col. Cinco Señores	9517703950
192	Sucursal Santa Rosa 189	Calle Hidalgo 807, Col. Montoya	9510953820
193	Sucursal San Felipe 190	Av. Universidad 740, Col. Cinco Señores	9517039628
194	Sucursal Palomares 191	Av. Juárez 953, Col. Del Maestro	9510306314
195	Sucursal Pueblo Nuevo 192	Av. Símbolos Patrios 338, Col. Centro	9512137023
196	Sucursal Cinco Señores 193	Av. Símbolos Patrios 866, Col. Centro	9517520996
197	Sucursal Del Maestro 194	Av. Ferrocarril 772, Col. Xoxocotlán	9511367995
198	Sucursal Azucenas 195	Av. Independencia 637, Col. Volcanes	9515991374
199	Sucursal Centro 196	Calle Macedonio Alcalá 417, Col. Santa Rosa	9518147511
200	Sucursal Reforma 197	Calle Allende 658, Col. Centro	9515013295
201	Sucursal Candiani 198	Av. Universidad 976, Col. Santa Rosa	9517397624
202	Sucursal Xoxocotlán 199	Av. Independencia 267, Col. Montoya	9511894312
203	Sucursal Jalatlaco 200	Av. Símbolos Patrios 473, Col. Xoxocotlán	9517995311
204	Sucursal Volcanes 201	Calle Macedonio Alcalá 781, Col. Reforma	9510512321
205	Sucursal Estrella 202	Av. Independencia 524, Col. Jalatlaco	9512372105
206	Sucursal Montoya 203	Av. Independencia 486, Col. Montoya	9518943991
207	Sucursal Santa Rosa 204	Av. Juárez 731, Col. Pueblo Nuevo	9511589331
208	Sucursal San Felipe 205	Av. Símbolos Patrios 587, Col. San Felipe	9512884042
209	Sucursal Palomares 206	Calle Macedonio Alcalá 957, Col. Estrella	9512979979
210	Sucursal Pueblo Nuevo 207	Av. Juárez 629, Col. Santa Rosa	9518742716
211	Sucursal Cinco Señores 208	Av. Independencia 186, Col. Pueblo Nuevo	9516460698
212	Sucursal Del Maestro 209	Av. Juárez 503, Col. Santa Rosa	9518712721
213	Sucursal Azucenas 210	Av. Universidad 470, Col. Volcanes	9513699687
214	Sucursal Centro 211	Calle Morelos 909, Col. Pueblo Nuevo	9516202966
215	Sucursal Reforma 212	Av. Símbolos Patrios 676, Col. Montoya	9519278271
216	Sucursal Candiani 213	Av. Independencia 918, Col. Reforma	9519947777
217	Sucursal Xoxocotlán 214	Calz. Porfirio Díaz 164, Col. Estrella	9515030413
218	Sucursal Jalatlaco 215	Av. Símbolos Patrios 170, Col. Santa Rosa	9513014432
219	Sucursal Volcanes 216	Calle Morelos 633, Col. Azucenas	9519764573
220	Sucursal Estrella 217	Av. Juárez 530, Col. Del Maestro	9513312001
221	Sucursal Montoya 218	Calle Allende 849, Col. Xoxocotlán	9514706818
222	Sucursal Santa Rosa 219	Av. Símbolos Patrios 382, Col. Santa Rosa	9516125631
223	Sucursal San Felipe 220	Av. Juárez 734, Col. San Felipe	9512028935
224	Sucursal Palomares 221	Av. Universidad 358, Col. Estrella	9513068129
225	Sucursal Pueblo Nuevo 222	Av. Universidad 510, Col. Jalatlaco	9512498869
226	Sucursal Cinco Señores 223	Av. Independencia 198, Col. Montoya	9516030290
227	Sucursal Del Maestro 224	Calz. Porfirio Díaz 176, Col. Santa Rosa	9511367048
228	Sucursal Azucenas 225	Av. Símbolos Patrios 648, Col. Jalatlaco	9517975110
229	Sucursal Centro 226	Calle Allende 297, Col. Azucenas	9510155685
230	Sucursal Reforma 227	Calle Allende 163, Col. Azucenas	9515505390
231	Sucursal Candiani 228	Av. Universidad 298, Col. Pueblo Nuevo	9517210632
232	Sucursal Xoxocotlán 229	Av. Universidad 268, Col. Xoxocotlán	9512143796
233	Sucursal Jalatlaco 230	Calz. Porfirio Díaz 436, Col. Reforma	9518406957
234	Sucursal Volcanes 231	Calz. Porfirio Díaz 608, Col. Palomares	9513674503
235	Sucursal Estrella 232	Calle Allende 937, Col. Cinco Señores	9517040115
236	Sucursal Montoya 233	Calle Macedonio Alcalá 539, Col. Montoya	9511986285
237	Sucursal Santa Rosa 234	Calle Morelos 790, Col. Reforma	9513074755
238	Sucursal San Felipe 235	Av. Símbolos Patrios 640, Col. Palomares	9519410983
239	Sucursal Palomares 236	Av. Juárez 310, Col. Xoxocotlán	9512935062
240	Sucursal Pueblo Nuevo 237	Av. Símbolos Patrios 635, Col. Del Maestro	9515044022
241	Sucursal Cinco Señores 238	Calle Macedonio Alcalá 232, Col. Reforma	9510506687
242	Sucursal Del Maestro 239	Av. Ferrocarril 751, Col. Pueblo Nuevo	9510794443
243	Sucursal Azucenas 240	Calz. Porfirio Díaz 698, Col. Reforma	9519960086
244	Sucursal Centro 241	Calle Morelos 699, Col. Estrella	9515654152
245	Sucursal Reforma 242	Calle Morelos 457, Col. Volcanes	9515109474
246	Sucursal Candiani 243	Calle Macedonio Alcalá 914, Col. Cinco Señores	9518111456
247	Sucursal Xoxocotlán 244	Calle Hidalgo 144, Col. Del Maestro	9518448571
248	Sucursal Jalatlaco 245	Av. Juárez 557, Col. Cinco Señores	9514584264
249	Sucursal Volcanes 246	Calle Macedonio Alcalá 385, Col. Palomares	9515342893
250	Sucursal Estrella 247	Av. Ferrocarril 311, Col. Estrella	9512237334
251	Sucursal Montoya 248	Calz. Porfirio Díaz 714, Col. Centro	9510617908
252	Sucursal Santa Rosa 249	Av. Ferrocarril 999, Col. Candiani	9517222666
253	Sucursal San Felipe 250	Av. Juárez 874, Col. Centro	9519636234
254	Sucursal Palomares 251	Calle Morelos 121, Col. Jalatlaco	9517179569
255	Sucursal Pueblo Nuevo 252	Av. Ferrocarril 516, Col. Centro	9512076708
256	Sucursal Cinco Señores 253	Av. Símbolos Patrios 902, Col. Pueblo Nuevo	9512112596
257	Sucursal Del Maestro 254	Calle Hidalgo 246, Col. Montoya	9513279686
258	Sucursal Azucenas 255	Calle Hidalgo 792, Col. Cinco Señores	9516199080
259	Sucursal Centro 256	Av. Independencia 342, Col. Del Maestro	9512338276
260	Sucursal Reforma 257	Calle Allende 674, Col. Montoya	9513889804
261	Sucursal Candiani 258	Av. Universidad 639, Col. Volcanes	9515882587
262	Sucursal Xoxocotlán 259	Calle Allende 835, Col. Volcanes	9514458714
263	Sucursal Jalatlaco 260	Av. Independencia 339, Col. Pueblo Nuevo	9517638737
264	Sucursal Volcanes 261	Calle Macedonio Alcalá 827, Col. Centro	9519064868
265	Sucursal Estrella 262	Calle Hidalgo 834, Col. Reforma	9511143134
266	Sucursal Montoya 263	Calle Morelos 628, Col. Santa Rosa	9511676749
267	Sucursal Santa Rosa 264	Av. Independencia 706, Col. Del Maestro	9515895429
268	Sucursal San Felipe 265	Calle Allende 175, Col. Jalatlaco	9514469939
269	Sucursal Palomares 266	Av. Universidad 826, Col. Azucenas	9510972442
270	Sucursal Pueblo Nuevo 267	Av. Independencia 600, Col. San Felipe	9511759988
271	Sucursal Cinco Señores 268	Av. Juárez 746, Col. Xoxocotlán	9517474538
272	Sucursal Del Maestro 269	Calz. Porfirio Díaz 142, Col. Pueblo Nuevo	9511367516
273	Sucursal Azucenas 270	Av. Independencia 333, Col. Cinco Señores	9516856564
274	Sucursal Centro 271	Calle Morelos 884, Col. Volcanes	9515170822
275	Sucursal Reforma 272	Calle Macedonio Alcalá 498, Col. Santa Rosa	9511503679
276	Sucursal Candiani 273	Av. Símbolos Patrios 386, Col. Palomares	9519876785
277	Sucursal Xoxocotlán 274	Av. Ferrocarril 791, Col. Pueblo Nuevo	9516795306
278	Sucursal Jalatlaco 275	Calle Allende 873, Col. Jalatlaco	9519807521
279	Sucursal Volcanes 276	Av. Independencia 947, Col. San Felipe	9511885808
280	Sucursal Estrella 277	Av. Independencia 542, Col. San Felipe	9513176757
281	Sucursal Montoya 278	Calle Morelos 430, Col. Santa Rosa	9512454839
282	Sucursal Santa Rosa 279	Calle Hidalgo 147, Col. Reforma	9511548397
283	Sucursal San Felipe 280	Calle Morelos 161, Col. Xoxocotlán	9516303755
284	Sucursal Palomares 281	Av. Juárez 848, Col. Azucenas	9511470942
285	Sucursal Pueblo Nuevo 282	Calle Morelos 763, Col. Azucenas	9516733237
286	Sucursal Cinco Señores 283	Calle Morelos 864, Col. Del Maestro	9514399248
287	Sucursal Del Maestro 284	Calz. Porfirio Díaz 941, Col. Jalatlaco	9515716239
288	Sucursal Azucenas 285	Av. Símbolos Patrios 958, Col. San Felipe	9510731887
289	Sucursal Centro 286	Av. Ferrocarril 113, Col. Cinco Señores	9511465058
290	Sucursal Reforma 287	Av. Ferrocarril 415, Col. San Felipe	9510369906
291	Sucursal Candiani 288	Av. Símbolos Patrios 394, Col. Azucenas	9512782970
292	Sucursal Xoxocotlán 289	Calle Macedonio Alcalá 373, Col. Reforma	9512291550
293	Sucursal Jalatlaco 290	Av. Símbolos Patrios 625, Col. Pueblo Nuevo	9519405329
294	Sucursal Volcanes 291	Calz. Porfirio Díaz 956, Col. Centro	9513004082
295	Sucursal Estrella 292	Calle Macedonio Alcalá 869, Col. Azucenas	9511596740
296	Sucursal Montoya 293	Calle Morelos 938, Col. Centro	9514489279
297	Sucursal Santa Rosa 294	Av. Universidad 392, Col. Centro	9514708879
298	Sucursal San Felipe 295	Calle Morelos 646, Col. Cinco Señores	9510373062
299	Sucursal Palomares 296	Av. Símbolos Patrios 1000, Col. Del Maestro	9511786571
300	Sucursal Pueblo Nuevo 297	Calle Hidalgo 256, Col. Cinco Señores	9517319910
301	Sucursal Cinco Señores 298	Calle Allende 704, Col. San Felipe	9517768650
302	Sucursal Del Maestro 299	Calle Morelos 406, Col. Xoxocotlán	9516026195
303	Sucursal Azucenas 300	Av. Símbolos Patrios 366, Col. San Felipe	9510893802
304	Sucursal Centro 301	Calle Allende 236, Col. Xoxocotlán	9518439416
305	Sucursal Reforma 302	Av. Símbolos Patrios 915, Col. Reforma	9516317269
306	Sucursal Candiani 303	Calz. Porfirio Díaz 197, Col. Centro	9515559489
307	Sucursal Xoxocotlán 304	Av. Universidad 130, Col. Candiani	9515181636
308	Sucursal Jalatlaco 305	Calz. Porfirio Díaz 259, Col. Pueblo Nuevo	9510689210
309	Sucursal Volcanes 306	Calle Hidalgo 677, Col. San Felipe	9515770215
310	Sucursal Estrella 307	Av. Símbolos Patrios 995, Col. Montoya	9515586887
311	Sucursal Montoya 308	Av. Ferrocarril 205, Col. Volcanes	9516852699
312	Sucursal Santa Rosa 309	Calle Allende 141, Col. San Felipe	9513423109
313	Sucursal San Felipe 310	Av. Universidad 978, Col. Montoya	9515145073
314	Sucursal Palomares 311	Calle Morelos 813, Col. Del Maestro	9515317689
315	Sucursal Pueblo Nuevo 312	Av. Universidad 110, Col. Jalatlaco	9515961845
316	Sucursal Cinco Señores 313	Calle Hidalgo 869, Col. Centro	9517330101
317	Sucursal Del Maestro 314	Av. Universidad 196, Col. Del Maestro	9512337189
318	Sucursal Azucenas 315	Av. Ferrocarril 351, Col. Montoya	9512745854
319	Sucursal Centro 316	Calle Hidalgo 348, Col. Candiani	9514046878
320	Sucursal Reforma 317	Calle Macedonio Alcalá 869, Col. Candiani	9513220649
321	Sucursal Candiani 318	Calz. Porfirio Díaz 172, Col. Cinco Señores	9512532853
322	Sucursal Xoxocotlán 319	Calle Allende 992, Col. Cinco Señores	9515650378
323	Sucursal Jalatlaco 320	Calz. Porfirio Díaz 406, Col. Santa Rosa	9516589904
324	Sucursal Volcanes 321	Av. Ferrocarril 548, Col. Pueblo Nuevo	9510806008
325	Sucursal Estrella 322	Calz. Porfirio Díaz 328, Col. Azucenas	9510296127
326	Sucursal Montoya 323	Av. Ferrocarril 222, Col. Estrella	9515486889
327	Sucursal Santa Rosa 324	Av. Ferrocarril 169, Col. Jalatlaco	9517019296
328	Sucursal San Felipe 325	Calle Morelos 240, Col. Pueblo Nuevo	9515645198
329	Sucursal Palomares 326	Av. Juárez 972, Col. Azucenas	9514222634
330	Sucursal Pueblo Nuevo 327	Av. Juárez 145, Col. Pueblo Nuevo	9516404263
331	Sucursal Cinco Señores 328	Av. Independencia 467, Col. Santa Rosa	9517089858
332	Sucursal Del Maestro 329	Calz. Porfirio Díaz 265, Col. Santa Rosa	9517822414
333	Sucursal Azucenas 330	Calle Macedonio Alcalá 321, Col. Montoya	9510789101
334	Sucursal Centro 331	Calle Allende 640, Col. Cinco Señores	9517314150
335	Sucursal Reforma 332	Calle Allende 104, Col. Pueblo Nuevo	9516534435
336	Sucursal Candiani 333	Calle Macedonio Alcalá 465, Col. Volcanes	9516364024
337	Sucursal Xoxocotlán 334	Av. Independencia 159, Col. San Felipe	9513205824
338	Sucursal Jalatlaco 335	Calle Allende 239, Col. Xoxocotlán	9510406088
339	Sucursal Volcanes 336	Av. Universidad 317, Col. Palomares	9513414045
340	Sucursal Estrella 337	Calle Morelos 509, Col. Pueblo Nuevo	9513082927
341	Sucursal Montoya 338	Av. Símbolos Patrios 454, Col. Pueblo Nuevo	9519925047
342	Sucursal Santa Rosa 339	Av. Ferrocarril 214, Col. Jalatlaco	9516717788
343	Sucursal San Felipe 340	Av. Juárez 929, Col. Xoxocotlán	9518257883
344	Sucursal Palomares 341	Av. Símbolos Patrios 321, Col. Xoxocotlán	9513266539
345	Sucursal Pueblo Nuevo 342	Av. Ferrocarril 288, Col. Jalatlaco	9510645167
346	Sucursal Cinco Señores 343	Av. Independencia 354, Col. Montoya	9514585277
347	Sucursal Del Maestro 344	Av. Ferrocarril 306, Col. Azucenas	9516079404
348	Sucursal Azucenas 345	Av. Ferrocarril 388, Col. Reforma	9517112218
349	Sucursal Centro 346	Av. Universidad 511, Col. San Felipe	9519782108
350	Sucursal Reforma 347	Av. Símbolos Patrios 203, Col. Candiani	9511209738
351	Sucursal Candiani 348	Av. Juárez 974, Col. Pueblo Nuevo	9515588933
352	Sucursal Xoxocotlán 349	Calle Allende 681, Col. Montoya	9513182896
353	Sucursal Jalatlaco 350	Av. Independencia 284, Col. Jalatlaco	9510816927
354	Sucursal Volcanes 351	Av. Juárez 960, Col. Candiani	9512051684
355	Sucursal Estrella 352	Calle Allende 220, Col. Del Maestro	9516984816
356	Sucursal Montoya 353	Calle Morelos 550, Col. Centro	9512110089
357	Sucursal Santa Rosa 354	Calz. Porfirio Díaz 278, Col. Volcanes	9513404717
358	Sucursal San Felipe 355	Calle Allende 435, Col. Santa Rosa	9516977196
359	Sucursal Palomares 356	Av. Ferrocarril 910, Col. Centro	9517359571
360	Sucursal Pueblo Nuevo 357	Calz. Porfirio Díaz 776, Col. Estrella	9518872271
361	Sucursal Cinco Señores 358	Av. Universidad 108, Col. Cinco Señores	9515708664
362	Sucursal Del Maestro 359	Calle Morelos 926, Col. Del Maestro	9510467804
363	Sucursal Azucenas 360	Av. Independencia 768, Col. San Felipe	9514363016
364	Sucursal Centro 361	Av. Juárez 581, Col. Xoxocotlán	9516629596
365	Sucursal Reforma 362	Calz. Porfirio Díaz 942, Col. Santa Rosa	9512504390
366	Sucursal Candiani 363	Av. Juárez 379, Col. Del Maestro	9517560265
367	Sucursal Xoxocotlán 364	Calz. Porfirio Díaz 260, Col. Estrella	9514510798
368	Sucursal Jalatlaco 365	Calle Hidalgo 383, Col. Cinco Señores	9511951724
369	Sucursal Volcanes 366	Calle Hidalgo 383, Col. Pueblo Nuevo	9518885101
370	Sucursal Estrella 367	Calle Macedonio Alcalá 339, Col. Estrella	9511371887
371	Sucursal Montoya 368	Calle Hidalgo 373, Col. Del Maestro	9518107332
372	Sucursal Santa Rosa 369	Calle Macedonio Alcalá 696, Col. San Felipe	9516775096
373	Sucursal San Felipe 370	Calle Morelos 233, Col. Santa Rosa	9518354394
374	Sucursal Palomares 371	Calz. Porfirio Díaz 629, Col. Xoxocotlán	9515767815
375	Sucursal Pueblo Nuevo 372	Calle Hidalgo 656, Col. Del Maestro	9519213247
376	Sucursal Cinco Señores 373	Av. Universidad 251, Col. Del Maestro	9517316339
377	Sucursal Del Maestro 374	Av. Independencia 893, Col. Cinco Señores	9513460490
378	Sucursal Azucenas 375	Av. Independencia 284, Col. Santa Rosa	9514993549
379	Sucursal Centro 376	Calle Morelos 705, Col. Palomares	9517244329
380	Sucursal Reforma 377	Av. Universidad 910, Col. Reforma	9510448396
381	Sucursal Candiani 378	Av. Independencia 657, Col. Volcanes	9513399297
382	Sucursal Xoxocotlán 379	Calz. Porfirio Díaz 485, Col. Palomares	9513362698
383	Sucursal Jalatlaco 380	Calle Macedonio Alcalá 844, Col. Santa Rosa	9519154599
384	Sucursal Volcanes 381	Calle Hidalgo 775, Col. Del Maestro	9510864662
385	Sucursal Estrella 382	Av. Universidad 779, Col. Palomares	9510355050
386	Sucursal Montoya 383	Av. Juárez 323, Col. Azucenas	9513551964
387	Sucursal Santa Rosa 384	Av. Símbolos Patrios 418, Col. Pueblo Nuevo	9516958525
388	Sucursal San Felipe 385	Calle Macedonio Alcalá 772, Col. Jalatlaco	9516473982
389	Sucursal Palomares 386	Calle Morelos 493, Col. Xoxocotlán	9513870189
390	Sucursal Pueblo Nuevo 387	Av. Independencia 517, Col. Azucenas	9517530534
391	Sucursal Cinco Señores 388	Av. Ferrocarril 821, Col. Santa Rosa	9518231586
392	Sucursal Del Maestro 389	Av. Juárez 764, Col. Volcanes	9516158313
393	Sucursal Azucenas 390	Calz. Porfirio Díaz 805, Col. Estrella	9515677500
394	Sucursal Centro 391	Av. Independencia 303, Col. Reforma	9518436387
395	Sucursal Reforma 392	Calle Allende 356, Col. Volcanes	9517160619
396	Sucursal Candiani 393	Calle Allende 423, Col. Volcanes	9513735162
397	Sucursal Xoxocotlán 394	Av. Ferrocarril 808, Col. Reforma	9517405918
398	Sucursal Jalatlaco 395	Av. Universidad 960, Col. Cinco Señores	9512556603
399	Sucursal Volcanes 396	Calz. Porfirio Díaz 718, Col. Estrella	9515943979
400	Sucursal Estrella 397	Av. Juárez 420, Col. Xoxocotlán	9510298370
401	Sucursal Montoya 398	Calle Macedonio Alcalá 601, Col. Del Maestro	9517848121
402	Sucursal Santa Rosa 399	Av. Ferrocarril 243, Col. Palomares	9519319397
403	Sucursal San Felipe 400	Calz. Porfirio Díaz 988, Col. Jalatlaco	9518909618
404	Sucursal Palomares 401	Av. Universidad 473, Col. Palomares	9510048566
405	Sucursal Pueblo Nuevo 402	Av. Símbolos Patrios 480, Col. Estrella	9518256062
406	Sucursal Cinco Señores 403	Calle Hidalgo 117, Col. Del Maestro	9514273279
407	Sucursal Del Maestro 404	Av. Ferrocarril 483, Col. Xoxocotlán	9510901192
408	Sucursal Azucenas 405	Calle Hidalgo 907, Col. Volcanes	9510318756
409	Sucursal Centro 406	Av. Símbolos Patrios 236, Col. Xoxocotlán	9515320606
410	Sucursal Reforma 407	Calle Hidalgo 360, Col. Palomares	9511896128
411	Sucursal Candiani 408	Av. Juárez 217, Col. Jalatlaco	9517717649
412	Sucursal Xoxocotlán 409	Av. Ferrocarril 630, Col. Estrella	9514554227
413	Sucursal Jalatlaco 410	Av. Universidad 725, Col. Xoxocotlán	9515219788
414	Sucursal Volcanes 411	Calz. Porfirio Díaz 900, Col. San Felipe	9519761373
415	Sucursal Estrella 412	Av. Ferrocarril 287, Col. San Felipe	9515313787
416	Sucursal Montoya 413	Calle Hidalgo 684, Col. Azucenas	9512717059
417	Sucursal Santa Rosa 414	Calz. Porfirio Díaz 911, Col. Del Maestro	9519433164
418	Sucursal San Felipe 415	Av. Juárez 511, Col. Jalatlaco	9514787249
419	Sucursal Palomares 416	Av. Juárez 814, Col. Candiani	9516807690
420	Sucursal Pueblo Nuevo 417	Av. Símbolos Patrios 578, Col. Centro	9511611248
421	Sucursal Cinco Señores 418	Calle Allende 926, Col. Azucenas	9513604483
422	Sucursal Del Maestro 419	Calle Allende 706, Col. Montoya	9512559118
423	Sucursal Azucenas 420	Av. Independencia 810, Col. Reforma	9519189092
424	Sucursal Centro 421	Calle Macedonio Alcalá 844, Col. Azucenas	9517225463
425	Sucursal Reforma 422	Av. Independencia 614, Col. Xoxocotlán	9518919323
426	Sucursal Candiani 423	Calle Hidalgo 837, Col. Reforma	9518983535
427	Sucursal Xoxocotlán 424	Av. Universidad 298, Col. Santa Rosa	9510012056
428	Sucursal Jalatlaco 425	Calz. Porfirio Díaz 492, Col. Montoya	9515706190
429	Sucursal Volcanes 426	Av. Juárez 839, Col. Centro	9511387700
430	Sucursal Estrella 427	Calz. Porfirio Díaz 522, Col. Santa Rosa	9514169982
431	Sucursal Montoya 428	Av. Independencia 144, Col. Estrella	9517258627
432	Sucursal Santa Rosa 429	Av. Juárez 458, Col. Palomares	9513261294
433	Sucursal San Felipe 430	Calz. Porfirio Díaz 979, Col. Cinco Señores	9518136047
434	Sucursal Palomares 431	Calle Allende 882, Col. San Felipe	9510100680
435	Sucursal Pueblo Nuevo 432	Calle Hidalgo 678, Col. Estrella	9511485093
436	Sucursal Cinco Señores 433	Av. Ferrocarril 771, Col. Jalatlaco	9517191406
437	Sucursal Del Maestro 434	Calle Morelos 643, Col. Del Maestro	9518153263
438	Sucursal Azucenas 435	Calle Morelos 835, Col. Pueblo Nuevo	9516640198
439	Sucursal Centro 436	Calle Macedonio Alcalá 814, Col. Centro	9518697060
440	Sucursal Reforma 437	Av. Símbolos Patrios 496, Col. Cinco Señores	9510028412
441	Sucursal Candiani 438	Calle Allende 106, Col. Pueblo Nuevo	9513312241
442	Sucursal Xoxocotlán 439	Calle Hidalgo 656, Col. Cinco Señores	9518028141
443	Sucursal Jalatlaco 440	Calle Allende 910, Col. San Felipe	9514793246
444	Sucursal Volcanes 441	Av. Juárez 739, Col. Reforma	9514210579
445	Sucursal Estrella 442	Av. Juárez 683, Col. San Felipe	9513761080
446	Sucursal Montoya 443	Calle Allende 536, Col. Montoya	9519707163
447	Sucursal Santa Rosa 444	Calle Hidalgo 420, Col. Del Maestro	9515159050
448	Sucursal San Felipe 445	Av. Juárez 365, Col. Santa Rosa	9516553938
449	Sucursal Palomares 446	Av. Símbolos Patrios 927, Col. Xoxocotlán	9515075738
450	Sucursal Pueblo Nuevo 447	Av. Ferrocarril 698, Col. San Felipe	9519717270
451	Sucursal Cinco Señores 448	Av. Universidad 791, Col. Centro	9510193099
452	Sucursal Del Maestro 449	Calle Allende 274, Col. San Felipe	9517665511
453	Sucursal Azucenas 450	Av. Ferrocarril 482, Col. Estrella	9517540153
454	Sucursal Centro 451	Av. Juárez 321, Col. Jalatlaco	9514425016
455	Sucursal Reforma 452	Av. Símbolos Patrios 350, Col. Candiani	9518788802
456	Sucursal Candiani 453	Calle Macedonio Alcalá 758, Col. Cinco Señores	9518131417
457	Sucursal Xoxocotlán 454	Calle Allende 927, Col. San Felipe	9516498893
458	Sucursal Jalatlaco 455	Calle Macedonio Alcalá 391, Col. Montoya	9518201403
459	Sucursal Volcanes 456	Calz. Porfirio Díaz 121, Col. Palomares	9517166996
460	Sucursal Estrella 457	Av. Ferrocarril 545, Col. Reforma	9517008039
461	Sucursal Montoya 458	Av. Símbolos Patrios 902, Col. Candiani	9516823136
462	Sucursal Santa Rosa 459	Av. Independencia 914, Col. San Felipe	9514053010
463	Sucursal San Felipe 460	Av. Ferrocarril 256, Col. Montoya	9518252098
464	Sucursal Palomares 461	Calle Morelos 188, Col. Palomares	9519287228
465	Sucursal Pueblo Nuevo 462	Calle Morelos 687, Col. Palomares	9518611306
466	Sucursal Cinco Señores 463	Calle Macedonio Alcalá 401, Col. Jalatlaco	9515052696
467	Sucursal Del Maestro 464	Calle Macedonio Alcalá 101, Col. San Felipe	9510207335
468	Sucursal Azucenas 465	Av. Universidad 893, Col. Centro	9517416401
469	Sucursal Centro 466	Av. Ferrocarril 811, Col. Jalatlaco	9510486804
470	Sucursal Reforma 467	Av. Símbolos Patrios 608, Col. Santa Rosa	9510864863
471	Sucursal Candiani 468	Av. Universidad 269, Col. Volcanes	9510119803
472	Sucursal Xoxocotlán 469	Calle Macedonio Alcalá 615, Col. Volcanes	9514593982
473	Sucursal Jalatlaco 470	Av. Símbolos Patrios 807, Col. Palomares	9515969455
474	Sucursal Volcanes 471	Av. Universidad 641, Col. Azucenas	9512673242
475	Sucursal Estrella 472	Av. Independencia 142, Col. Pueblo Nuevo	9517103635
476	Sucursal Montoya 473	Av. Ferrocarril 601, Col. Reforma	9518084940
477	Sucursal Santa Rosa 474	Av. Símbolos Patrios 828, Col. Santa Rosa	9510642399
478	Sucursal San Felipe 475	Av. Ferrocarril 480, Col. Montoya	9514655164
479	Sucursal Palomares 476	Av. Independencia 231, Col. Jalatlaco	9517000999
480	Sucursal Pueblo Nuevo 477	Calz. Porfirio Díaz 756, Col. Palomares	9517817895
481	Sucursal Cinco Señores 478	Calle Morelos 936, Col. Xoxocotlán	9513850582
482	Sucursal Del Maestro 479	Calz. Porfirio Díaz 627, Col. Santa Rosa	9511456892
483	Sucursal Azucenas 480	Calle Hidalgo 789, Col. San Felipe	9515491197
484	Sucursal Centro 481	Av. Símbolos Patrios 522, Col. Azucenas	9519330956
485	Sucursal Reforma 482	Calle Hidalgo 436, Col. Xoxocotlán	9512355238
486	Sucursal Candiani 483	Calle Hidalgo 340, Col. Palomares	9519665674
487	Sucursal Xoxocotlán 484	Av. Independencia 710, Col. Centro	9514068433
488	Sucursal Jalatlaco 485	Calle Allende 891, Col. Reforma	9514215440
489	Sucursal Volcanes 486	Av. Juárez 939, Col. Montoya	9515809719
490	Sucursal Estrella 487	Calz. Porfirio Díaz 870, Col. Reforma	9511848258
491	Sucursal Montoya 488	Calle Allende 631, Col. Jalatlaco	9513969641
492	Sucursal Santa Rosa 489	Av. Universidad 802, Col. Santa Rosa	9510999960
493	Sucursal San Felipe 490	Av. Universidad 151, Col. Montoya	9519693862
494	Sucursal Palomares 491	Calle Allende 195, Col. Santa Rosa	9511305379
495	Sucursal Pueblo Nuevo 492	Calle Hidalgo 577, Col. Reforma	9510292055
496	Sucursal Cinco Señores 493	Av. Independencia 886, Col. Estrella	9515593678
497	Sucursal Del Maestro 494	Calle Allende 302, Col. Estrella	9511432558
498	Sucursal Azucenas 495	Calle Morelos 703, Col. Pueblo Nuevo	9517062093
499	Sucursal Centro 496	Av. Símbolos Patrios 992, Col. Xoxocotlán	9510599707
500	Sucursal Reforma 497	Calle Hidalgo 269, Col. Santa Rosa	9516942447
501	Sucursal Candiani 498	Av. Símbolos Patrios 750, Col. Jalatlaco	9511224916
502	Sucursal Xoxocotlán 499	Calle Hidalgo 680, Col. Estrella	9518674330
503	Sucursal Jalatlaco 500	Av. Ferrocarril 462, Col. Santa Rosa	9513935952
\.


--
-- Data for Name: tipo_membresia; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.tipo_membresia (id_tipo, nombre, limite_prestamos, dias_prestamo, multa_dia) FROM stdin;
1	Básica	2	7	15.00
2	Estudiante	4	14	10.00
3	Investigador	8	30	20.00
4	Plan Oro 1	9	26	16.38
5	Plan Plata 2	3	23	24.85
6	Plan Bronce 3	3	16	14.33
7	Plan Familiar 4	4	19	9.20
8	Plan Senior 5	7	23	16.51
9	Plan Juvenil 6	6	16	9.19
10	Plan Infantil 7	10	25	13.19
11	Plan Corporativo 8	7	8	11.24
12	Plan Oro 9	6	10	12.16
13	Plan Plata 10	7	28	16.16
14	Plan Bronce 11	4	12	17.52
15	Plan Familiar 12	9	30	14.53
16	Plan Senior 13	4	27	11.83
17	Plan Juvenil 14	3	15	14.03
18	Plan Infantil 15	2	17	11.38
19	Plan Corporativo 16	4	29	13.81
20	Plan Oro 17	8	16	8.02
21	Plan Plata 18	6	14	24.18
22	Plan Bronce 19	9	27	22.90
23	Plan Familiar 20	2	12	16.53
24	Plan Senior 21	3	23	26.15
25	Plan Juvenil 22	10	25	7.62
26	Plan Infantil 23	10	23	24.58
27	Plan Corporativo 24	10	24	19.72
28	Plan Oro 25	9	26	25.49
29	Plan Plata 26	8	14	27.16
30	Plan Bronce 27	10	15	9.36
31	Plan Familiar 28	2	19	10.18
32	Plan Senior 29	7	10	16.64
33	Plan Juvenil 30	5	12	22.79
34	Plan Infantil 31	7	20	8.43
35	Plan Corporativo 32	9	8	9.17
36	Plan Oro 33	6	23	8.36
37	Plan Plata 34	6	19	11.80
38	Plan Bronce 35	3	15	24.28
39	Plan Familiar 36	6	28	15.09
40	Plan Senior 37	3	10	13.66
41	Plan Juvenil 38	9	30	9.95
42	Plan Infantil 39	7	11	27.92
43	Plan Corporativo 40	8	26	27.18
44	Plan Oro 41	3	18	21.05
45	Plan Plata 42	8	7	17.91
46	Plan Bronce 43	10	14	5.51
47	Plan Familiar 44	3	22	20.76
48	Plan Senior 45	5	14	5.15
49	Plan Juvenil 46	5	12	5.83
50	Plan Infantil 47	5	21	14.91
51	Plan Corporativo 48	7	13	15.20
52	Plan Oro 49	8	26	23.98
53	Plan Plata 50	5	26	27.53
54	Plan Bronce 51	5	26	13.86
55	Plan Familiar 52	2	12	18.97
56	Plan Senior 53	9	22	12.86
57	Plan Juvenil 54	3	28	30.00
58	Plan Infantil 55	3	22	22.14
59	Plan Corporativo 56	10	27	19.75
60	Plan Oro 57	6	25	12.57
61	Plan Plata 58	9	18	24.18
62	Plan Bronce 59	8	20	14.03
63	Plan Familiar 60	2	10	11.20
64	Plan Senior 61	10	7	5.55
65	Plan Juvenil 62	10	23	14.07
66	Plan Infantil 63	6	14	5.78
67	Plan Corporativo 64	5	20	26.69
68	Plan Oro 65	5	20	7.02
69	Plan Plata 66	8	16	25.55
70	Plan Bronce 67	3	19	28.89
71	Plan Familiar 68	5	17	11.54
72	Plan Senior 69	6	17	13.33
73	Plan Juvenil 70	7	20	6.07
74	Plan Infantil 71	8	15	25.77
75	Plan Corporativo 72	9	20	9.80
76	Plan Oro 73	9	22	8.22
77	Plan Plata 74	5	11	19.60
78	Plan Bronce 75	9	19	16.92
79	Plan Familiar 76	6	28	8.75
80	Plan Senior 77	2	23	7.63
81	Plan Juvenil 78	6	23	23.88
82	Plan Infantil 79	3	23	19.44
83	Plan Corporativo 80	10	23	16.80
84	Plan Oro 81	10	20	28.37
85	Plan Plata 82	4	12	5.16
86	Plan Bronce 83	5	12	11.75
87	Plan Familiar 84	8	23	26.01
88	Plan Senior 85	10	9	20.29
89	Plan Juvenil 86	5	11	20.77
90	Plan Infantil 87	9	14	28.92
91	Plan Corporativo 88	5	8	25.16
92	Plan Oro 89	4	25	29.27
93	Plan Plata 90	4	23	21.57
94	Plan Bronce 91	2	7	21.66
95	Plan Familiar 92	6	12	10.75
96	Plan Senior 93	3	29	9.89
97	Plan Juvenil 94	8	23	21.12
98	Plan Infantil 95	4	7	7.17
99	Plan Corporativo 96	3	20	13.22
100	Plan Oro 97	6	10	28.57
101	Plan Plata 98	5	20	20.85
102	Plan Bronce 99	8	18	19.86
103	Plan Familiar 100	5	20	28.83
104	Plan Senior 101	8	15	7.27
105	Plan Juvenil 102	10	11	13.87
106	Plan Infantil 103	6	25	15.41
107	Plan Corporativo 104	5	10	12.93
108	Plan Oro 105	9	9	28.40
109	Plan Plata 106	8	11	13.28
110	Plan Bronce 107	8	12	10.19
111	Plan Familiar 108	3	8	13.50
112	Plan Senior 109	7	23	24.35
113	Plan Juvenil 110	8	29	28.83
114	Plan Infantil 111	5	8	11.17
115	Plan Corporativo 112	10	21	18.00
116	Plan Oro 113	7	15	15.30
117	Plan Plata 114	7	23	11.15
118	Plan Bronce 115	4	8	7.59
119	Plan Familiar 116	6	9	5.89
120	Plan Senior 117	4	27	17.57
121	Plan Juvenil 118	6	28	24.35
122	Plan Infantil 119	2	11	13.89
123	Plan Corporativo 120	3	13	25.78
124	Plan Oro 121	10	30	18.43
125	Plan Plata 122	6	20	25.77
126	Plan Bronce 123	8	16	23.19
127	Plan Familiar 124	3	11	7.29
128	Plan Senior 125	10	29	10.58
129	Plan Juvenil 126	10	16	15.77
130	Plan Infantil 127	3	12	16.21
131	Plan Corporativo 128	9	9	24.24
132	Plan Oro 129	5	27	16.20
133	Plan Plata 130	6	17	13.20
134	Plan Bronce 131	10	14	17.40
135	Plan Familiar 132	9	18	5.92
136	Plan Senior 133	7	28	29.65
137	Plan Juvenil 134	7	11	8.13
138	Plan Infantil 135	5	11	13.13
139	Plan Corporativo 136	5	17	16.21
140	Plan Oro 137	9	22	16.70
141	Plan Plata 138	5	28	12.22
142	Plan Bronce 139	5	9	24.66
143	Plan Familiar 140	4	16	11.85
144	Plan Senior 141	10	25	28.06
145	Plan Juvenil 142	10	8	7.91
146	Plan Infantil 143	8	13	8.63
147	Plan Corporativo 144	8	30	9.44
148	Plan Oro 145	2	14	23.23
149	Plan Plata 146	3	25	9.07
150	Plan Bronce 147	4	12	21.38
151	Plan Familiar 148	2	15	20.65
152	Plan Senior 149	6	15	13.79
153	Plan Juvenil 150	7	23	12.65
154	Plan Infantil 151	10	18	28.95
155	Plan Corporativo 152	3	30	10.07
156	Plan Oro 153	3	20	22.47
157	Plan Plata 154	2	9	28.49
158	Plan Bronce 155	2	7	27.11
159	Plan Familiar 156	2	24	15.82
160	Plan Senior 157	2	28	27.82
161	Plan Juvenil 158	5	29	12.71
162	Plan Infantil 159	7	29	6.49
163	Plan Corporativo 160	4	25	6.14
164	Plan Oro 161	9	11	27.68
165	Plan Plata 162	9	22	28.51
166	Plan Bronce 163	10	13	17.90
167	Plan Familiar 164	4	29	8.15
168	Plan Senior 165	6	28	27.68
169	Plan Juvenil 166	3	28	9.89
170	Plan Infantil 167	10	30	24.53
171	Plan Corporativo 168	4	17	29.79
172	Plan Oro 169	8	28	20.66
173	Plan Plata 170	8	12	28.30
174	Plan Bronce 171	3	24	7.11
175	Plan Familiar 172	10	11	16.25
176	Plan Senior 173	5	16	20.29
177	Plan Juvenil 174	5	17	18.68
178	Plan Infantil 175	4	23	9.96
179	Plan Corporativo 176	4	22	18.44
180	Plan Oro 177	10	19	29.38
181	Plan Plata 178	3	24	22.02
182	Plan Bronce 179	6	29	9.55
183	Plan Familiar 180	3	28	18.72
184	Plan Senior 181	3	8	23.82
185	Plan Juvenil 182	3	19	14.34
186	Plan Infantil 183	6	25	16.91
187	Plan Corporativo 184	10	26	10.41
188	Plan Oro 185	8	15	14.73
189	Plan Plata 186	8	8	22.01
190	Plan Bronce 187	5	21	8.83
191	Plan Familiar 188	10	27	9.91
192	Plan Senior 189	4	7	17.05
193	Plan Juvenil 190	8	25	10.46
194	Plan Infantil 191	10	24	15.81
195	Plan Corporativo 192	2	13	24.70
196	Plan Oro 193	2	15	8.11
197	Plan Plata 194	9	24	15.17
198	Plan Bronce 195	9	11	16.16
199	Plan Familiar 196	5	16	13.38
200	Plan Senior 197	7	27	11.20
201	Plan Juvenil 198	7	18	25.57
202	Plan Infantil 199	8	13	24.85
203	Plan Corporativo 200	3	26	17.91
204	Plan Oro 201	5	9	25.08
205	Plan Plata 202	7	17	24.90
206	Plan Bronce 203	2	10	13.16
207	Plan Familiar 204	9	10	26.56
208	Plan Senior 205	4	8	16.86
209	Plan Juvenil 206	6	8	13.47
210	Plan Infantil 207	3	13	20.45
211	Plan Corporativo 208	9	22	6.87
212	Plan Oro 209	2	7	8.56
213	Plan Plata 210	2	26	21.35
214	Plan Bronce 211	8	25	6.47
215	Plan Familiar 212	8	23	18.28
216	Plan Senior 213	7	13	25.43
217	Plan Juvenil 214	7	19	24.25
218	Plan Infantil 215	8	14	5.98
219	Plan Corporativo 216	10	30	9.69
220	Plan Oro 217	2	10	27.81
221	Plan Plata 218	8	26	23.01
222	Plan Bronce 219	4	25	28.20
223	Plan Familiar 220	3	30	9.95
224	Plan Senior 221	9	23	11.14
225	Plan Juvenil 222	2	11	24.07
226	Plan Infantil 223	5	27	14.93
227	Plan Corporativo 224	8	27	21.57
228	Plan Oro 225	9	25	29.41
229	Plan Plata 226	10	14	14.96
230	Plan Bronce 227	9	21	29.04
231	Plan Familiar 228	2	12	23.58
232	Plan Senior 229	6	18	11.84
233	Plan Juvenil 230	2	23	15.03
234	Plan Infantil 231	8	30	11.89
235	Plan Corporativo 232	5	13	7.20
236	Plan Oro 233	4	26	17.46
237	Plan Plata 234	3	19	29.39
238	Plan Bronce 235	10	26	10.64
239	Plan Familiar 236	5	29	5.51
240	Plan Senior 237	4	17	14.85
241	Plan Juvenil 238	5	26	17.69
242	Plan Infantil 239	9	15	5.13
243	Plan Corporativo 240	3	11	6.71
244	Plan Oro 241	2	28	20.62
245	Plan Plata 242	8	7	27.33
246	Plan Bronce 243	3	19	19.28
247	Plan Familiar 244	5	30	28.67
248	Plan Senior 245	4	14	21.03
249	Plan Juvenil 246	10	29	29.18
250	Plan Infantil 247	4	22	23.99
251	Plan Corporativo 248	2	14	24.37
252	Plan Oro 249	5	14	27.54
253	Plan Plata 250	8	23	21.94
254	Plan Bronce 251	2	25	22.97
255	Plan Familiar 252	2	25	14.45
256	Plan Senior 253	8	23	27.75
257	Plan Juvenil 254	7	21	25.56
258	Plan Infantil 255	10	24	10.40
259	Plan Corporativo 256	8	16	19.71
260	Plan Oro 257	10	28	28.73
261	Plan Plata 258	3	11	9.04
262	Plan Bronce 259	5	30	29.79
263	Plan Familiar 260	2	8	9.73
264	Plan Senior 261	10	18	17.07
265	Plan Juvenil 262	5	17	23.59
266	Plan Infantil 263	6	27	16.21
267	Plan Corporativo 264	2	28	20.00
268	Plan Oro 265	5	25	16.80
269	Plan Plata 266	2	22	17.71
270	Plan Bronce 267	5	23	5.42
271	Plan Familiar 268	6	26	15.63
272	Plan Senior 269	3	20	11.64
273	Plan Juvenil 270	2	11	27.89
274	Plan Infantil 271	7	14	6.21
275	Plan Corporativo 272	3	18	28.63
276	Plan Oro 273	9	28	25.21
277	Plan Plata 274	3	30	20.73
278	Plan Bronce 275	10	23	9.89
279	Plan Familiar 276	7	27	9.38
280	Plan Senior 277	5	16	25.64
281	Plan Juvenil 278	4	12	20.77
282	Plan Infantil 279	7	7	12.22
283	Plan Corporativo 280	6	7	28.78
284	Plan Oro 281	7	27	19.03
285	Plan Plata 282	9	7	21.59
286	Plan Bronce 283	4	23	6.33
287	Plan Familiar 284	8	29	6.10
288	Plan Senior 285	3	13	20.67
289	Plan Juvenil 286	10	29	18.18
290	Plan Infantil 287	6	13	22.75
291	Plan Corporativo 288	2	21	8.18
292	Plan Oro 289	3	27	14.16
293	Plan Plata 290	7	15	23.73
294	Plan Bronce 291	7	15	13.06
295	Plan Familiar 292	8	25	11.15
296	Plan Senior 293	4	17	28.86
297	Plan Juvenil 294	7	14	25.97
298	Plan Infantil 295	6	20	13.49
299	Plan Corporativo 296	4	22	18.54
300	Plan Oro 297	2	27	14.32
301	Plan Plata 298	3	30	15.85
302	Plan Bronce 299	9	20	19.71
303	Plan Familiar 300	3	23	16.72
304	Plan Senior 301	8	14	10.52
305	Plan Juvenil 302	10	25	17.02
306	Plan Infantil 303	6	15	22.22
307	Plan Corporativo 304	7	22	17.53
308	Plan Oro 305	8	28	12.33
309	Plan Plata 306	8	20	6.69
310	Plan Bronce 307	7	20	27.30
311	Plan Familiar 308	9	29	20.74
312	Plan Senior 309	4	13	21.32
313	Plan Juvenil 310	3	30	9.59
314	Plan Infantil 311	10	18	27.36
315	Plan Corporativo 312	3	30	7.44
316	Plan Oro 313	9	22	19.23
317	Plan Plata 314	7	12	25.60
318	Plan Bronce 315	6	29	5.68
319	Plan Familiar 316	7	9	28.90
320	Plan Senior 317	9	28	26.75
321	Plan Juvenil 318	9	30	22.75
322	Plan Infantil 319	7	10	29.46
323	Plan Corporativo 320	2	17	23.80
324	Plan Oro 321	2	9	20.52
325	Plan Plata 322	2	11	18.44
326	Plan Bronce 323	2	27	16.72
327	Plan Familiar 324	5	8	29.24
328	Plan Senior 325	4	30	13.87
329	Plan Juvenil 326	5	12	7.93
330	Plan Infantil 327	7	18	11.41
331	Plan Corporativo 328	6	24	29.34
332	Plan Oro 329	2	27	28.34
333	Plan Plata 330	9	21	23.53
334	Plan Bronce 331	5	15	23.39
335	Plan Familiar 332	2	19	15.73
336	Plan Senior 333	10	10	17.08
337	Plan Juvenil 334	6	7	21.39
338	Plan Infantil 335	5	7	23.53
339	Plan Corporativo 336	5	29	16.77
340	Plan Oro 337	2	23	19.93
341	Plan Plata 338	4	13	29.21
342	Plan Bronce 339	7	29	18.65
343	Plan Familiar 340	10	8	22.61
344	Plan Senior 341	2	25	14.83
345	Plan Juvenil 342	10	28	13.00
346	Plan Infantil 343	8	16	25.42
347	Plan Corporativo 344	5	17	26.48
348	Plan Oro 345	2	26	10.85
349	Plan Plata 346	3	29	13.33
350	Plan Bronce 347	8	16	23.43
351	Plan Familiar 348	10	18	24.78
352	Plan Senior 349	9	12	23.41
353	Plan Juvenil 350	5	20	20.95
354	Plan Infantil 351	2	8	24.50
355	Plan Corporativo 352	8	27	21.13
356	Plan Oro 353	10	28	29.66
357	Plan Plata 354	2	13	24.54
358	Plan Bronce 355	10	29	16.38
359	Plan Familiar 356	2	7	5.78
360	Plan Senior 357	10	28	27.05
361	Plan Juvenil 358	9	29	23.98
362	Plan Infantil 359	6	30	22.64
363	Plan Corporativo 360	10	17	19.76
364	Plan Oro 361	4	21	25.61
365	Plan Plata 362	6	28	20.95
366	Plan Bronce 363	7	27	18.97
367	Plan Familiar 364	4	24	21.34
368	Plan Senior 365	3	7	16.94
369	Plan Juvenil 366	7	18	23.70
370	Plan Infantil 367	7	29	10.43
371	Plan Corporativo 368	2	17	11.66
372	Plan Oro 369	10	19	12.71
373	Plan Plata 370	10	13	14.60
374	Plan Bronce 371	8	25	27.15
375	Plan Familiar 372	5	13	11.82
376	Plan Senior 373	10	21	5.22
377	Plan Juvenil 374	5	29	11.18
378	Plan Infantil 375	8	19	11.40
379	Plan Corporativo 376	6	29	24.06
380	Plan Oro 377	9	30	8.94
381	Plan Plata 378	6	28	25.55
382	Plan Bronce 379	10	8	8.59
383	Plan Familiar 380	9	19	20.09
384	Plan Senior 381	3	28	11.53
385	Plan Juvenil 382	9	19	18.50
386	Plan Infantil 383	4	19	15.42
387	Plan Corporativo 384	5	25	13.26
388	Plan Oro 385	10	19	7.85
389	Plan Plata 386	9	13	23.36
390	Plan Bronce 387	8	9	15.96
391	Plan Familiar 388	4	11	10.16
392	Plan Senior 389	3	23	8.74
393	Plan Juvenil 390	3	30	18.41
394	Plan Infantil 391	4	26	21.16
395	Plan Corporativo 392	5	16	18.55
396	Plan Oro 393	9	16	7.19
397	Plan Plata 394	5	26	29.75
398	Plan Bronce 395	10	17	9.17
399	Plan Familiar 396	2	13	6.76
400	Plan Senior 397	6	30	18.01
401	Plan Juvenil 398	5	14	24.56
402	Plan Infantil 399	2	28	14.48
403	Plan Corporativo 400	10	21	14.38
404	Plan Oro 401	5	13	17.31
405	Plan Plata 402	7	17	29.18
406	Plan Bronce 403	2	28	16.26
407	Plan Familiar 404	7	16	17.29
408	Plan Senior 405	10	19	28.08
409	Plan Juvenil 406	8	11	18.98
410	Plan Infantil 407	5	30	12.32
411	Plan Corporativo 408	9	28	12.45
412	Plan Oro 409	8	19	15.74
413	Plan Plata 410	9	22	5.11
414	Plan Bronce 411	9	7	13.73
415	Plan Familiar 412	9	9	21.61
416	Plan Senior 413	7	26	24.56
417	Plan Juvenil 414	8	18	24.87
418	Plan Infantil 415	10	22	24.89
419	Plan Corporativo 416	2	21	29.69
420	Plan Oro 417	7	7	16.23
421	Plan Plata 418	3	15	22.62
422	Plan Bronce 419	4	21	6.61
423	Plan Familiar 420	10	15	14.91
424	Plan Senior 421	7	27	29.78
425	Plan Juvenil 422	6	20	18.78
426	Plan Infantil 423	6	10	17.69
427	Plan Corporativo 424	7	21	19.08
428	Plan Oro 425	4	28	25.27
429	Plan Plata 426	8	10	14.74
430	Plan Bronce 427	6	24	20.21
431	Plan Familiar 428	8	9	7.40
432	Plan Senior 429	7	19	6.22
433	Plan Juvenil 430	7	24	25.89
434	Plan Infantil 431	2	10	13.19
435	Plan Corporativo 432	2	27	23.95
436	Plan Oro 433	9	30	7.15
437	Plan Plata 434	3	21	12.22
438	Plan Bronce 435	9	8	13.02
439	Plan Familiar 436	8	19	9.48
440	Plan Senior 437	4	30	22.16
441	Plan Juvenil 438	6	30	25.35
442	Plan Infantil 439	4	30	25.27
443	Plan Corporativo 440	5	14	6.00
444	Plan Oro 441	4	11	24.36
445	Plan Plata 442	9	28	21.69
446	Plan Bronce 443	10	24	25.35
447	Plan Familiar 444	4	27	21.53
448	Plan Senior 445	4	13	13.39
449	Plan Juvenil 446	8	10	5.10
450	Plan Infantil 447	4	11	7.31
451	Plan Corporativo 448	5	12	27.70
452	Plan Oro 449	4	30	28.09
453	Plan Plata 450	10	13	16.08
454	Plan Bronce 451	10	19	10.22
455	Plan Familiar 452	4	16	10.29
456	Plan Senior 453	4	29	23.58
457	Plan Juvenil 454	9	27	26.75
458	Plan Infantil 455	5	22	12.89
459	Plan Corporativo 456	8	19	9.14
460	Plan Oro 457	2	7	25.23
461	Plan Plata 458	7	9	9.34
462	Plan Bronce 459	4	13	23.01
463	Plan Familiar 460	6	9	11.77
464	Plan Senior 461	4	9	16.03
465	Plan Juvenil 462	7	30	25.11
466	Plan Infantil 463	8	19	23.50
467	Plan Corporativo 464	4	24	29.29
468	Plan Oro 465	7	16	7.07
469	Plan Plata 466	5	27	13.41
470	Plan Bronce 467	9	16	7.13
471	Plan Familiar 468	9	23	28.30
472	Plan Senior 469	7	13	21.22
473	Plan Juvenil 470	5	20	9.95
474	Plan Infantil 471	4	7	5.91
475	Plan Corporativo 472	3	21	17.42
476	Plan Oro 473	3	8	9.62
477	Plan Plata 474	4	23	19.45
478	Plan Bronce 475	7	23	20.54
479	Plan Familiar 476	3	13	8.79
480	Plan Senior 477	4	14	18.42
481	Plan Juvenil 478	9	28	6.73
482	Plan Infantil 479	4	27	24.17
483	Plan Corporativo 480	7	21	7.63
484	Plan Oro 481	5	14	26.86
485	Plan Plata 482	3	23	26.26
486	Plan Bronce 483	3	8	15.21
487	Plan Familiar 484	8	7	19.23
488	Plan Senior 485	7	30	17.27
489	Plan Juvenil 486	5	15	26.02
490	Plan Infantil 487	6	25	19.00
491	Plan Corporativo 488	9	28	22.77
492	Plan Oro 489	2	28	15.54
493	Plan Plata 490	10	27	20.88
494	Plan Bronce 491	9	28	18.90
495	Plan Familiar 492	8	9	22.54
496	Plan Senior 493	3	25	23.54
497	Plan Juvenil 494	6	28	27.02
498	Plan Infantil 495	9	29	8.54
499	Plan Corporativo 496	2	12	19.45
500	Plan Oro 497	9	15	24.50
501	Plan Plata 498	2	7	11.39
502	Plan Bronce 499	8	29	29.18
503	Plan Familiar 500	5	18	19.17
\.


--
-- Name: autor_id_autor_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.autor_id_autor_seq', 508, true);


--
-- Name: catalogo_id_catalogo_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.catalogo_id_catalogo_seq', 506, true);


--
-- Name: cliente_id_cliente_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.cliente_id_cliente_seq', 508, true);


--
-- Name: detalle_prestamo_id_detalle_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.detalle_prestamo_id_detalle_seq', 1011, true);


--
-- Name: editorial_id_editorial_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.editorial_id_editorial_seq', 506, true);


--
-- Name: empleado_id_empleado_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.empleado_id_empleado_seq', 504, true);


--
-- Name: libro_id_libro_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.libro_id_libro_seq', 510, true);


--
-- Name: multa_id_multa_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.multa_id_multa_seq', 502, true);


--
-- Name: prestamo_id_prestamo_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.prestamo_id_prestamo_seq', 508, true);


--
-- Name: reserva_id_reserva_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.reserva_id_reserva_seq', 503, true);


--
-- Name: sucursal_id_sucursal_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.sucursal_id_sucursal_seq', 503, true);


--
-- Name: tipo_membresia_id_tipo_seq; Type: SEQUENCE SET; Schema: datashelf; Owner: postgres
--

SELECT pg_catalog.setval('datashelf.tipo_membresia_id_tipo_seq', 503, true);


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

\unrestrict pNo4HUUJFgxbVHce3LVsccg3RFhiZGYY5brKiZfR574HMlFDimkWpJSFVqIFV0V

