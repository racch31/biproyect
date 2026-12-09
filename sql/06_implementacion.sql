-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 06_implementacion.sql  |  Rubro 5: implementacion
--   5a) Particiones de la tabla de hechos (creadas en 03_hecho.sql)
--   5b) Vista materializada MV_VENTAS (se usa en la explotacion)
--   5c) Tres indices bitmap
-- Para cada rubro se muestra el plan de ejecucion de una consulta que
-- demuestra su uso por el optimizador.
-- =====================================================================
SET LINESIZE 200
SET PAGESIZE 200

-- ---------------------------------------------------------------------
-- 5c) Indices bitmap (locales, porque la tabla esta particionada)
-- Columnas de baja cardinalidad que se usan para filtrar y agrupar.
-- ---------------------------------------------------------------------
CREATE BITMAP INDEX bix_h_indicador ON H_PRODUCTO (id_indicador)      LOCAL;
CREATE BITMAP INDEX bix_h_producto  ON H_PRODUCTO (id_producto)       LOCAL;
CREATE BITMAP INDEX bix_h_suc_venta ON H_PRODUCTO (id_sucursal_venta) LOCAL;

-- ---------------------------------------------------------------------
-- 5b) Vista materializada: ventas agregadas por mes, sucursal que vende,
-- producto y descuento. Alimenta las consultas, APEX y la visualizacion.
-- ---------------------------------------------------------------------
CREATE MATERIALIZED VIEW MV_VENTAS
BUILD IMMEDIATE
REFRESH COMPLETE ON DEMAND
ENABLE QUERY REWRITE
AS
SELECT t.anio, t.bimestre, t.mes, t.nombre_mes,
       s.region, s.estado, s.nivel,
       p.tipo_producto, p.producto,
       i.descuento,
       COUNT(*)               AS productos,
       SUM(h.imp_venta)       AS venta,
       SUM(h.imp_adquisicion) AS adquisicion,
       SUM(h.utilidad)        AS utilidad,
       SUM(h.dias_inventario) AS dias_inventario
FROM   H_PRODUCTO h, D_TIEMPO t, D_SUCURSAL s, D_PRODUCTO p, D_INDICADOR i
WHERE  t.id_tiempo    = h.id_tiempo_venta
AND    s.id_sucursal  = h.id_sucursal_venta
AND    p.id_producto  = h.id_producto
AND    i.id_indicador = h.id_indicador
AND    i.vendido      = 'si'
GROUP  BY t.anio, t.bimestre, t.mes, t.nombre_mes,
          s.region, s.estado, s.nivel,
          p.tipo_producto, p.producto, i.descuento;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'H_PRODUCTO', cascade => TRUE);
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'MV_VENTAS');
END;
/

-- Objetos creados
SELECT index_name, index_type, partitioned, status FROM user_indexes WHERE table_name = 'H_PRODUCTO' ORDER BY index_name;
SELECT mview_name, refresh_mode, refresh_method, rewrite_enabled, staleness FROM user_mviews;
SELECT COUNT(*) AS renglones_mv, SUM(productos) AS productos, SUM(venta) AS venta FROM MV_VENTAS;

-- =====================================================================
-- PLANES DE EJECUCION
-- =====================================================================

PROMPT ===== PLAN 5a: PARTICIONES (poda de particiones: Pstart = Pstop = 4) =====
EXPLAIN PLAN FOR
SELECT COUNT(*), SUM(imp_venta), SUM(utilidad)
FROM   H_PRODUCTO
WHERE  id_tiempo_venta BETWEEN 20160701 AND 20160831;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

PROMPT ===== PLAN 5b-1: VISTA MATERIALIZADA consultada directamente =====
EXPLAIN PLAN FOR
SELECT anio, bimestre, SUM(venta) AS venta, SUM(utilidad) AS utilidad
FROM   MV_VENTAS
GROUP  BY anio, bimestre
ORDER  BY anio, bimestre;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

PROMPT ===== PLAN 5b-2: VISTA MATERIALIZADA por reescritura de consulta (query rewrite) =====
EXPLAIN PLAN FOR
SELECT t.anio, t.bimestre, SUM(h.imp_venta) AS venta, SUM(h.utilidad) AS utilidad
FROM   H_PRODUCTO h, D_TIEMPO t, D_SUCURSAL s, D_PRODUCTO p, D_INDICADOR i
WHERE  t.id_tiempo    = h.id_tiempo_venta
AND    s.id_sucursal  = h.id_sucursal_venta
AND    p.id_producto  = h.id_producto
AND    i.id_indicador = h.id_indicador
AND    i.vendido      = 'si'
GROUP  BY t.anio, t.bimestre;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

PROMPT ===== PLAN 5c-1: INDICE BITMAP bix_h_indicador =====
EXPLAIN PLAN FOR
SELECT COUNT(*) FROM H_PRODUCTO WHERE id_indicador = 6;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

PROMPT ===== PLAN 5c-2: INDICE BITMAP bix_h_producto =====
EXPLAIN PLAN FOR
SELECT COUNT(*) FROM H_PRODUCTO WHERE id_producto IN (48, 57);
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

PROMPT ===== PLAN 5c-3: INDICE BITMAP bix_h_suc_venta =====
EXPLAIN PLAN FOR
SELECT COUNT(*) FROM H_PRODUCTO WHERE id_sucursal_venta = 15;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

PROMPT ===== PLAN 5c-4: LOS TRES INDICES BITMAP combinados (BITMAP AND) =====
EXPLAIN PLAN FOR
SELECT COUNT(*)
FROM   H_PRODUCTO
WHERE  id_indicador = 5
AND    id_producto = 63
AND    id_sucursal_venta = 15;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);
