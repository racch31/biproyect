-- =====================================================================
-- 10_export_tableau.sql
-- Consulta que genera el archivo de entrada para Tableau Public
-- (subapartado 6.4). El resultado se exporto a utilidad_por_estado.csv
-- (separado por comas, UTF-8) y ese archivo se subio a Tableau.
-- Se agrupa solo por estado porque en el catalogo de sucursales algunos
-- estados aparecen en dos regiones (Coahuila, Estado de Mexico y
-- Baja California) y el mapa necesita un renglon por estado.
-- =====================================================================
SELECT 'México'                                            AS "Pais",
       estado                                              AS "Estado",
       SUM(productos)                                      AS "Productos vendidos",
       ROUND(SUM(venta), 2)                                AS "Venta",
       ROUND(SUM(utilidad), 2)                             AS "Utilidad",
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS "Pct utilidad"
FROM   MV_VENTAS
GROUP  BY estado
ORDER  BY "Utilidad" DESC;
