-- =====================================================================
-- 09_apex_vistas.sql
-- Vistas que alimentan la aplicacion APEX "Montpawn - Dashboard BI"
-- (subapartados 6.3 y 6.5). Ejecutar despues de 06_implementacion.sql.
-- Todas leen de MV_VENTAS, salvo V_DASH_DIA, que necesita el dia de la
-- semana y por eso lee H_PRODUCTO con D_TIEMPO.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Graficas de la pagina "Dashboard de ventas"
-- ---------------------------------------------------------------------

-- Grafica 1: venta y utilidad por bimestre
CREATE OR REPLACE VIEW V_DASH_BIMESTRE AS
SELECT anio, bimestre,
       'B' || bimestre || ' ' || anio AS periodo,
       SUM(productos)          AS productos,
       ROUND(SUM(venta), 2)    AS venta,
       ROUND(SUM(utilidad), 2) AS utilidad
FROM   MV_VENTAS
WHERE  anio = 2016 AND bimestre >= 3
GROUP  BY anio, bimestre
ORDER  BY anio, bimestre;

-- Grafica 2: utilidad por estado
CREATE OR REPLACE VIEW V_DASH_ESTADO AS
SELECT estado, region,
       SUM(productos)          AS productos,
       ROUND(SUM(venta), 2)    AS venta,
       ROUND(SUM(utilidad), 2) AS utilidad,
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS pct_utilidad
FROM   MV_VENTAS
GROUP  BY estado, region
ORDER  BY utilidad DESC;

-- Grafica 3: venta por tipo de producto
CREATE OR REPLACE VIEW V_DASH_TIPO AS
SELECT tipo_producto,
       SUM(productos)          AS productos,
       ROUND(SUM(venta), 2)    AS venta,
       ROUND(SUM(utilidad), 2) AS utilidad,
       ROUND(100 * SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)
             / SUM(productos), 2) AS pct_con_descuento
FROM   MV_VENTAS
GROUP  BY tipo_producto
ORDER  BY venta DESC;

-- Grafica 4: productos vendidos por dia de la semana
CREATE OR REPLACE VIEW V_DASH_DIA AS
SELECT t.dia_semana, t.nombre_dia,
       COUNT(*)                   AS productos,
       ROUND(SUM(h.imp_venta), 2) AS venta
FROM   H_PRODUCTO h
JOIN   D_TIEMPO t ON t.id_tiempo = h.id_tiempo_venta
WHERE  h.id_tiempo_venta > 0
GROUP  BY t.dia_semana, t.nombre_dia
ORDER  BY t.dia_semana;

-- ---------------------------------------------------------------------
-- Pagina "Ventas detalladas" (reporte interactivo). Consulta de la region
-- ---------------------------------------------------------------------
-- SELECT anio, bimestre, nombre_mes, region, estado, nivel, tipo_producto,
--        producto, descuento, productos, venta, adquisicion, utilidad,
--        ROUND((venta / NULLIF(adquisicion, 0) - 1) * 100, 2) AS pct_utilidad
-- FROM   MV_VENTAS;

-- ---------------------------------------------------------------------
-- Pagina "Resumen por region" (reporte fijo)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_RESUMEN_REGION AS
SELECT region AS "Región",
       SUM(productos)          AS "Productos vendidos",
       ROUND(SUM(venta), 2)    AS "Venta",
       ROUND(SUM(utilidad), 2) AS "Utilidad",
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS "% utilidad",
       ROUND(SUM(dias_inventario) / SUM(productos), 2)     AS "Días de inventario prom.",
       ROUND(100 * SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)
             / SUM(productos), 2) AS "% con descuento"
FROM   MV_VENTAS
GROUP  BY region;

-- ---------------------------------------------------------------------
-- Pagina "Venta por region y bimestre (pivot)"
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_PIVOT_REGION_BIMESTRE AS
SELECT "Región", "May-Jun", "Jul-Ago", "Sep-Oct", "Nov-Dic"
FROM  (SELECT region AS "Región", 'B' || bimestre AS bim, venta
       FROM   MV_VENTAS
       WHERE  anio = 2016 AND bimestre >= 3)
PIVOT (SUM(venta) FOR bim IN ('B3' AS "May-Jun", 'B4' AS "Jul-Ago",
                              'B5' AS "Sep-Oct", 'B6' AS "Nov-Dic"));

-- ---------------------------------------------------------------------
-- Pagina "KPI del negocio" (6.5)
-- Semaforo: dias de inventario  < 30 bien, 30 a 45 advertencia, > 45 mal
--           % de utilidad       > 35 bien, 30 a 35 advertencia, < 30 mal
-- Los circulos de color se generan con UNISTR (verde, amarillo, rojo).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW V_KPI_MENSUAL AS
SELECT mes, nombre_mes AS "Mes",
       ROUND(SUM(dias_inventario) / SUM(productos), 2) AS "Días de inventario",
       CASE WHEN SUM(dias_inventario) / SUM(productos) <  30 THEN UNISTR('\D83D\DFE2') || ' Bien'
            WHEN SUM(dias_inventario) / SUM(productos) <= 45 THEN UNISTR('\D83D\DFE1') || ' Advertencia'
            ELSE UNISTR('\D83D\DD34') || ' Mal' END AS "Semáforo días",
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS "% utilidad",
       CASE WHEN (SUM(venta) / SUM(adquisicion) - 1) * 100 >  35 THEN UNISTR('\D83D\DFE2') || ' Bien'
            WHEN (SUM(venta) / SUM(adquisicion) - 1) * 100 >= 30 THEN UNISTR('\D83D\DFE1') || ' Advertencia'
            ELSE UNISTR('\D83D\DD34') || ' Mal' END AS "Semáforo utilidad"
FROM   MV_VENTAS
WHERE  anio = 2016 AND mes >= 5
GROUP  BY mes, nombre_mes;

CREATE OR REPLACE VIEW V_KPI_GLOBAL AS
SELECT 'Días de inventario promedio' AS indicador,
       ROUND(SUM(dias_inventario) / SUM(productos), 2) AS valor,
       'Menor a 30 días' AS meta,
       CASE WHEN SUM(dias_inventario) / SUM(productos) <  30 THEN 'Bien'
            WHEN SUM(dias_inventario) / SUM(productos) <= 45 THEN 'Advertencia'
            ELSE 'Mal' END AS semaforo
FROM   MV_VENTAS
UNION ALL
SELECT '% de utilidad',
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2),
       'Mayor a 35%',
       CASE WHEN (SUM(venta) / SUM(adquisicion) - 1) * 100 >  35 THEN 'Bien'
            WHEN (SUM(venta) / SUM(adquisicion) - 1) * 100 >= 30 THEN 'Advertencia'
            ELSE 'Mal' END
FROM   MV_VENTAS;
