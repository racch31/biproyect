-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 08_sql_analitico.sql | Rubro 6b: consultas adicionales con SQL analitico
-- Ejecutar despues de 06_implementacion.sql.
-- =====================================================================

-- ---------------------------------------------------------------------
-- A1. Pregunta: dentro de cada region, que sucursales generan mas
--     utilidad y que parte de la utilidad de su region aportan?
-- Funciones: RANK() OVER (PARTITION BY), RATIO_TO_REPORT
-- ---------------------------------------------------------------------
SELECT region, lugar, cod_sucursal, estado, utilidad, pct_de_la_region
FROM (
  SELECT s.region, s.cod_sucursal, s.estado,
         SUM(h.utilidad) AS utilidad,
         RANK() OVER (PARTITION BY s.region ORDER BY SUM(h.utilidad) DESC) AS lugar,
         ROUND(100 * RATIO_TO_REPORT(SUM(h.utilidad)) OVER (PARTITION BY s.region), 2) AS pct_de_la_region
  FROM H_PRODUCTO h
  JOIN D_SUCURSAL s ON s.id_sucursal = h.id_sucursal_venta
  WHERE h.id_tiempo_venta > 0
  GROUP BY s.region, s.cod_sucursal, s.estado)
WHERE lugar <= 2
ORDER BY region, lugar;

-- ---------------------------------------------------------------------
-- A2. Pregunta: como evoluciona la utilidad mes a mes, cuanto cambia
--     contra el mes anterior y cuanto se lleva acumulado en el ano?
-- Funciones: LAG, SUM() OVER (ORDER BY ... ROWS UNBOUNDED PRECEDING)
-- ---------------------------------------------------------------------
SELECT mes, nombre_mes, utilidad,
       utilidad - LAG(utilidad) OVER (ORDER BY mes) AS cambio_vs_mes_anterior,
       ROUND(100 * (utilidad / LAG(utilidad) OVER (ORDER BY mes) - 1), 2) AS pct_cambio,
       SUM(utilidad) OVER (ORDER BY mes ROWS UNBOUNDED PRECEDING) AS utilidad_acumulada,
       pct_utilidad
FROM (
  SELECT mes, nombre_mes, SUM(utilidad) AS utilidad,
         ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS pct_utilidad
  FROM MV_VENTAS
  WHERE anio = 2016 AND mes >= 5
  GROUP BY mes, nombre_mes)
ORDER BY mes;

-- ---------------------------------------------------------------------
-- A3. Pregunta: que tipos de producto concentran la venta (analisis
--     de Pareto) y que porcentaje acumulado representan?
-- Funciones: RATIO_TO_REPORT, SUM() OVER (ORDER BY)
-- ---------------------------------------------------------------------
SELECT tipo_producto, venta, pct_venta,
       SUM(pct_venta) OVER (ORDER BY venta DESC ROWS UNBOUNDED PRECEDING) AS pct_acumulado
FROM (
  SELECT tipo_producto, SUM(venta) AS venta,
         ROUND(100 * RATIO_TO_REPORT(SUM(venta)) OVER (), 2) AS pct_venta
  FROM MV_VENTAS
  GROUP BY tipo_producto)
ORDER BY venta DESC;

-- ---------------------------------------------------------------------
-- A4. Pregunta: los productos que tardan mas en venderse dejan mas o
--     menos utilidad? Se dividen los productos en cuartiles segun sus
--     dias promedio de inventario.
-- Funciones: NTILE(4) OVER (ORDER BY)
-- ---------------------------------------------------------------------
SELECT cuartil,
       COUNT(*) AS productos,
       MIN(dias_promedio) AS dias_min, MAX(dias_promedio) AS dias_max,
       SUM(vendidos) AS vendidos,
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS pct_utilidad
FROM (
  SELECT producto, SUM(productos) AS vendidos, SUM(venta) AS venta, SUM(adquisicion) AS adquisicion,
         ROUND(SUM(dias_inventario) / SUM(productos), 1) AS dias_promedio,
         NTILE(4) OVER (ORDER BY SUM(dias_inventario) / SUM(productos)) AS cuartil
  FROM MV_VENTAS
  GROUP BY producto)
GROUP BY cuartil
ORDER BY cuartil;

-- ---------------------------------------------------------------------
-- A5. Pregunta: cual es la tendencia de las ventas diarias al cierre
--     del periodo? Promedio movil de 7 dias de los ultimos 12 dias.
-- Funciones: AVG() OVER (ORDER BY ... ROWS BETWEEN 6 PRECEDING AND CURRENT ROW)
-- ---------------------------------------------------------------------
SELECT fecha, nombre_dia, productos, venta, promedio_movil_7d
FROM (
  SELECT t.fecha, t.nombre_dia, COUNT(*) AS productos, SUM(h.imp_venta) AS venta,
         ROUND(AVG(SUM(h.imp_venta)) OVER (ORDER BY t.fecha ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 2) AS promedio_movil_7d,
         ROW_NUMBER() OVER (ORDER BY t.fecha DESC) AS rn
  FROM H_PRODUCTO h
  JOIN D_TIEMPO t ON t.id_tiempo = h.id_tiempo_venta
  WHERE h.id_tiempo_venta > 0
  GROUP BY t.fecha, t.nombre_dia)
WHERE rn <= 12
ORDER BY fecha;
