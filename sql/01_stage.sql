-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 01_stage.sql  |  Rubro 1a: creacion y verificacion del area de stage
-- Las cuatro tablas de stage las creo y las cargo el asistente de
-- importacion de SQL Developer (metodo Insert), un archivo a la vez, en
-- el esquema CF2. El bloque 1 es el DDL equivalente al que genero el
-- asistente, con los tipos que muestra USER_TAB_COLUMNS (captura
-- 01a_stage_columnas). El bloque 2 son las consultas de verificacion.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Creacion de las tablas de stage (DDL equivalente al del asistente)
-- ---------------------------------------------------------------------
CREATE TABLE SUCURSALES (
  ID_SUCURSAL           NUMBER,
  ESTADO                VARCHAR2(26),
  REGION                VARCHAR2(26),
  NIVEL                 VARCHAR2(26)
);

CREATE TABLE PRODUCTOS (
  ID_PRODUCTO           NUMBER,
  ID_TIPO               NUMBER,
  PRODUCTO              VARCHAR2(128),
  TIPO_PRODUCTO         VARCHAR2(26),
  PESADO                VARCHAR2(26)
);

CREATE TABLE VENTAS (
  ID_VENTA              NUMBER,
  FOLIO_PRODUCTO        NUMBER,
  DESCUENTO             VARCHAR2(26),
  FECHA_VENTA           DATE,
  IMP_VENTA             NUMBER,
  ID_CLIENTE_VENTA      NUMBER,
  SUCURSAL_VENTA        NUMBER
);

CREATE TABLE ADQUISICIONES (
  ID_CLIENTE_PROVEEDOR  NUMBER,
  SUCURSAL_ADQUISICION  NUMBER,
  FECHA_ADQUISICION     DATE,
  ID_PRODUCTO           NUMBER,
  FOLIO_PRODUCTO        NUMBER,
  IMPORTE_ADQUISICION   NUMBER,
  IMPORTE_VALUACION     NUMBER
);

-- ---------------------------------------------------------------------
-- 2. Verificacion del stage (capturas 01a_stage_tablas y 01a_stage_columnas)
-- ---------------------------------------------------------------------
SELECT USER AS usuario FROM dual;

-- Renglones por tabla segun el diccionario de datos
--   ADQUISICIONES 331,961 | PRODUCTOS 49 | SUCURSALES 326 | VENTAS 91,607
SELECT table_name, num_rows
FROM   user_tables
WHERE  table_name IN ('SUCURSALES', 'PRODUCTOS', 'VENTAS', 'ADQUISICIONES')
ORDER  BY table_name;

SELECT banner FROM v$version;

-- Estructura de las tablas de stage
SELECT table_name || ' | ' || column_name || ' | ' || data_type || '(' || data_length || ')' AS columnas
FROM   user_tab_columns
WHERE  table_name IN ('SUCURSALES', 'PRODUCTOS', 'VENTAS', 'ADQUISICIONES')
ORDER  BY table_name, column_id;

-- Control con COUNT(*), da los mismos totales que NUM_ROWS
SELECT 'SUCURSALES' tabla, COUNT(*) registros FROM SUCURSALES UNION ALL
SELECT 'PRODUCTOS', COUNT(*) FROM PRODUCTOS UNION ALL
SELECT 'VENTAS', COUNT(*) FROM VENTAS UNION ALL
SELECT 'ADQUISICIONES', COUNT(*) FROM ADQUISICIONES;
