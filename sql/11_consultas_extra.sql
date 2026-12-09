-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 11_consultas_extra.sql | Rubros 6a y 6b: consultas que completan la explotacion
--   P06ZONA  lectura region-zona de la pregunta 6 del caso (region y nivel)
--   B6 a B9  cuatro consultas mas con SQL analitico (se suman a A1-A5)
-- Ejecutar despues de 06_implementacion.sql (esquema CF2 o WKSP_MONTPAWNRG).
-- Correr una consulta a la vez (seleccionarla y Ctrl+Enter) y tomar la
-- captura que indica cada bloque. Los resultados todavia no se conocen:
-- COPIA el resultado de cada una para el reporte.
-- =====================================================================

-- ---------------------------------------------------------------------
-- P06ZONA. Pregunta: que porcentaje de los productos vendidos lleva
--     descuento por region y por nivel de sucursal? Sucursales no tiene
--     columna zona, asi que se dan las dos lecturas de "region-zona":
--     region sola y region por nivel (antiguedad o prestigio).
-- Funciones: GROUPING SETS, GROUPING(), RANK() OVER (PARTITION BY)
-- Fuente: MV_VENTAS (region y nivel de la sucursal que vende)
-- Esperado en los renglones de region sola: los mismos valores de P6
--   (NORTE 57.80 | METROPOLITANA 53.68 | CENTRO 53.23 | OCCIDENTE 52.32
--   | CONURBADA 46.27 | SUR 30.12)
-- CAPTURA 06a_p06_zona
-- ---------------------------------------------------------------------
SELECT region, nivel, vendidos, con_descuento, pct_con_descuento,
       CASE WHEN g_nivel = 0
            THEN RANK() OVER (PARTITION BY g_region, g_nivel, region
                              ORDER BY pct_con_descuento DESC) END AS lugar_en_region
FROM (
  SELECT CASE WHEN GROUPING(region) = 1 THEN 'TOTAL' ELSE region END AS region,
         CASE WHEN GROUPING(nivel)  = 1 THEN '(todos)' ELSE nivel END AS nivel,
         GROUPING(region) AS g_region,
         GROUPING(nivel)  AS g_nivel,
         SUM(productos)                                            AS vendidos,
         SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END) AS con_descuento,
         ROUND(100 * SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)
               / SUM(productos), 2)                                AS pct_con_descuento
  FROM   MV_VENTAS
  GROUP  BY GROUPING SETS ((region, nivel), (region), ()))
ORDER  BY g_region, region, g_nivel DESC, pct_con_descuento DESC;

-- ---------------------------------------------------------------------
-- B6. Pregunta: en que regiones y en que sucursales cometen los
--     valuadores mas errores de captura (adquisicion mayor o igual a la
--     valuacion)? Se ordenan las regiones por su proporcion de anomalia
--     y, dentro de cada region, las 3 sucursales con mayor proporcion.
-- Funciones: SUM() OVER (PARTITION BY), DENSE_RANK() OVER,
--            RANK() OVER (PARTITION BY region)
-- Fuente: H_PRODUCTO con D_SUCURSAL (sucursal que adquiere) y
--         D_INDICADOR (corregido = 'si' marca la anomalia, 17,656 folios)
-- NO CATALOGADA aparece como una region mas, con una sola sucursal, la 999,
-- que agrupa a las sucursales huerfanas.
-- CAPTURA 06b_b6
-- ---------------------------------------------------------------------
WITH suc AS (
  SELECT s.region, s.cod_sucursal, s.estado,
         COUNT(*)                                            AS adquisiciones,
         SUM(CASE WHEN i.corregido = 'si' THEN 1 ELSE 0 END) AS con_anomalia
  FROM   H_PRODUCTO h
  JOIN   D_SUCURSAL  s ON s.id_sucursal  = h.id_sucursal_adquisicion
  JOIN   D_INDICADOR i ON i.id_indicador = h.id_indicador
  GROUP  BY s.region, s.cod_sucursal, s.estado
),
reg AS (
  SELECT suc.*,
         SUM(con_anomalia)  OVER (PARTITION BY region) AS anomalia_region,
         SUM(adquisiciones) OVER (PARTITION BY region) AS adquisiciones_region
  FROM   suc
),
lugares AS (
  SELECT region,
         DENSE_RANK() OVER (ORDER BY anomalia_region / adquisiciones_region DESC) AS lugar_region,
         ROUND(100 * anomalia_region / adquisiciones_region, 2)                  AS pct_region,
         cod_sucursal, estado, adquisiciones, con_anomalia,
         ROUND(100 * con_anomalia / adquisiciones, 2)                            AS pct_sucursal,
         RANK() OVER (PARTITION BY region
                      ORDER BY con_anomalia / adquisiciones DESC, adquisiciones DESC) AS lugar_en_region
  FROM   reg
)
SELECT *
FROM   lugares
WHERE  lugar_en_region <= 3
ORDER  BY lugar_region, lugar_en_region;

-- ---------------------------------------------------------------------
-- B7. Pregunta: que regiones abastecen los productos que venden las
--     otras regiones? Matriz de flujo de la region que adquiere (columnas)
--     a la region que vende (renglones). Cada celda es el porcentaje de lo
--     vendido en esa region que se adquirio en la region de la columna, asi
--     que cada renglon suma 100. La diagonal es lo que se queda en casa.
-- Funciones: RATIO_TO_REPORT() OVER (PARTITION BY), SUM() OVER (PARTITION BY), PIVOT
-- Fuente: H_PRODUCTO con D_SUCURSAL dos veces (role-playing: adquiere y vende)
-- CAPTURA 06b_b7
-- ---------------------------------------------------------------------
SELECT *
FROM (
  SELECT sv.region AS region_vende,
         SUM(COUNT(*)) OVER (PARTITION BY sv.region) AS vendidos_region,
         sa.region AS region_adquiere,
         ROUND(100 * RATIO_TO_REPORT(COUNT(*)) OVER (PARTITION BY sv.region), 2) AS pct
  FROM   H_PRODUCTO h
  JOIN   D_SUCURSAL sa ON sa.id_sucursal = h.id_sucursal_adquisicion
  JOIN   D_SUCURSAL sv ON sv.id_sucursal = h.id_sucursal_venta
  WHERE  h.id_tiempo_venta > 0
  GROUP  BY sv.region, sa.region)
PIVOT (MAX(pct) FOR region_adquiere IN ('CENTRO'        AS centro,
                                        'CONURBADA'     AS conurbada,
                                        'METROPOLITANA' AS metropolitana,
                                        'NORTE'         AS norte,
                                        'OCCIDENTE'     AS occidente,
                                        'SUR'           AS sur,
                                        'NO CATALOGADA' AS no_catalogada))
ORDER  BY region_vende;

-- ---------------------------------------------------------------------
-- B8. Pregunta: los dos KPI del caso (dias de inventario promedio y
--     porcentaje de utilidad) mejoran o empeoran a lo largo del ano?
--     Tendencia mensual con el cambio contra el mes anterior.
-- Funciones: LAG() OVER (ORDER BY mes)
-- Fuente: MV_VENTAS, de mayo a diciembre de 2016 (antes de mayo solo hay
--         2 ventas atipicas)
-- Referencia del apartado 6e: dias 6.67 en mayo y 33.2 en noviembre;
--         utilidad 48.82 en mayo y 33.46 en diciembre (3 dias de datos)
-- CAPTURA 06b_b8
-- ---------------------------------------------------------------------
SELECT mes, nombre_mes,
       dias_inventario,
       dias_inventario - LAG(dias_inventario) OVER (ORDER BY mes) AS cambio_dias,
       pct_utilidad,
       pct_utilidad - LAG(pct_utilidad) OVER (ORDER BY mes)       AS cambio_pct_utilidad
FROM (
  SELECT mes, nombre_mes,
         ROUND(SUM(dias_inventario) / SUM(productos), 2)     AS dias_inventario,
         ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS pct_utilidad
  FROM   MV_VENTAS
  WHERE  anio = 2016 AND mes >= 5
  GROUP  BY mes, nombre_mes)
ORDER  BY mes;

-- ---------------------------------------------------------------------
-- B9. Pregunta: cuanta utilidad cuesta el descuento en cada tipo de
--     producto? Utilidad por tipo y descuento con subtotales, y la
--     diferencia en puntos de porcentaje de utilidad contra vender sin
--     descuento.
-- Funciones: CUBE, GROUPING(), MAX() OVER (PARTITION BY), RATIO_TO_REPORT() OVER
-- Fuente: MV_VENTAS
-- CAPTURA 06b_b9
-- ---------------------------------------------------------------------
SELECT tipo_producto, descuento, vendidos, utilidad, utilidad_por_producto, pct_utilidad,
       CASE WHEN g_descuento = 0
            THEN pct_utilidad - MAX(CASE WHEN descuento = 'no' THEN pct_utilidad END)
                                OVER (PARTITION BY g_tipo, tipo_producto) END AS puntos_vs_sin_descuento,
       ROUND(100 * RATIO_TO_REPORT(utilidad) OVER (PARTITION BY g_tipo, g_descuento), 2) AS pct_de_la_utilidad
FROM (
  SELECT CASE WHEN GROUPING(tipo_producto) = 1 THEN 'TOTAL' ELSE tipo_producto END AS tipo_producto,
         CASE WHEN GROUPING(descuento)     = 1 THEN '(ambos)' ELSE descuento END   AS descuento,
         GROUPING(tipo_producto) AS g_tipo,
         GROUPING(descuento)     AS g_descuento,
         SUM(productos)                                      AS vendidos,
         ROUND(SUM(utilidad), 2)                             AS utilidad,
         ROUND(SUM(utilidad) / SUM(productos), 2)            AS utilidad_por_producto,
         ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS pct_utilidad
  FROM   MV_VENTAS
  GROUP  BY CUBE (tipo_producto, descuento))
ORDER  BY g_tipo, tipo_producto, g_descuento, descuento;
