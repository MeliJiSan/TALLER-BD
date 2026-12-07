--
-- PostgreSQL database dump
--

\restrict 9AtdYAgWLFdu95Udcrd24wZhbGzzhLyFMEf5PWJs6dGtuN51GfHbOeJ1fcfLhHa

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
-- Data for Name: tipo_membresia; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.tipo_membresia (id_tipo, nombre, limite_prestamos, dias_prestamo, multa_dia) FROM stdin;
1	Básica	2	7	15.00
2	Estudiante	4	14	10.00
3	Investigador	8	30	20.00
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
-- Data for Name: sucursal; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.sucursal (id_sucursal, nombre, direccion, telefono) FROM stdin;
1	Sucursal Centro	Av. Independencia 405, Col. Centro	9511112233
2	Sucursal Norte	Calz. Porfirio Díaz 120, Reforma	9514445566
3	Sucursal Sur	Av. Universidad 890, Ex-Hacienda Candiani	9517778899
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
-- Data for Name: reserva; Type: TABLE DATA; Schema: datashelf; Owner: postgres
--

COPY datashelf.reserva (id_reserva, id_cliente, id_libro, fecha_reserva, estado) FROM stdin;
1	6	1	2026-11-30	Pendiente
2	7	4	2026-12-01	Pendiente
3	8	8	2026-11-28	Completada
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
-- PostgreSQL database dump complete
--

\unrestrict 9AtdYAgWLFdu95Udcrd24wZhbGzzhLyFMEf5PWJs6dGtuN51GfHbOeJ1fcfLhHa

