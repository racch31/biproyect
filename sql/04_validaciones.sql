-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 04_validaciones.sql  |  Pruebas del ETL (rubro 4c) e integridad
-- referencial (rubro 1b). Cada consulta trae el resultado esperado.
-- =====================================================================

-- V1. Integridad referencial en las fuentes (va en el cuadro del 1b)
--     Esperado: sucursales de adquisicion 203 codigos / 93,903 registros
--               productos de adquisicion    6 ids    / 30,500 registros
--               sucursales de venta         0 / 0 ; folios de venta 0 / 0
SELECT 'Adquisiciones.sucursal sin catalogo' prueba,
       COUNT(DISTINCT a.sucursal_adquisicion) codigos, COUNT(*) registros
FROM   ADQUISICIONES a
WHERE  NOT EXISTS (SELECT 1 FROM SUCURSALES s WHERE s.id_sucursal = a.sucursal_adquisicion)
UNION ALL
SELECT 'Adquisiciones.producto sin catalogo', COUNT(DISTINCT a.id_producto), COUNT(*)
FROM   ADQUISICIONES a
WHERE  NOT EXISTS (SELECT 1 FROM PRODUCTOS p WHERE p.id_producto = a.id_producto)
UNION ALL
SELECT 'Ventas.sucursal sin catalogo', COUNT(DISTINCT v.sucursal_venta), COUNT(*)
FROM   VENTAS v
WHERE  NOT EXISTS (SELECT 1 FROM SUCURSALES s WHERE s.id_sucursal = v.sucursal_venta)
UNION ALL
SELECT 'Ventas.folio sin adquisicion', COUNT(DISTINCT v.folio_producto), COUNT(*)
FROM   VENTAS v
WHERE  NOT EXISTS (SELECT 1 FROM ADQUISICIONES a WHERE a.folio_producto = v.folio_producto);

-- V2. Proporcion TOTAL de la anomalia adquisicion >= valuacion (pedida en el caso)
--     Esperado: 17,656 de 331,961 = 5.32 %
SELECT COUNT(*) total,
       SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2) THEN 1 ELSE 0 END) con_anomalia,
       ROUND(100 * SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2) THEN 1 ELSE 0 END) / COUNT(*), 2) pct
FROM   ADQUISICIONES;

-- V3. Proporcion de la anomalia POR SUCURSAL (pedida en el caso)
--     Esperado en los primeros renglones: 756 = 60.58 %, 894 = 44.80 %, 693 = 43.67 %, 252 = 43.53 %
SELECT sucursal_adquisicion,
       COUNT(*) total,
       SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2) THEN 1 ELSE 0 END) con_anomalia,
       ROUND(100 * SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2) THEN 1 ELSE 0 END) / COUNT(*), 2) pct
FROM   ADQUISICIONES
GROUP  BY sucursal_adquisicion
ORDER  BY pct DESC;

-- V4. El hecho tiene un renglon por folio adquirido y no pierde ventas
--     (un renglon por folio adquirido de un producto del catalogo)
--     Esperado: 301,461 renglones | 91,583 vendidos | 209,878 sin vender
SELECT COUNT(*) renglones,
       COUNT(id_venta) vendidos,
       COUNT(*) - COUNT(id_venta) sin_vender
FROM   H_PRODUCTO;

-- V5. Reparto por tipo de correccion
--     Esperado: 1 = 200,105 | 2 = 9,773 | 3 = 35,275 | 4 = 7,878 | 5 = 48,425 | 6 = 5
SELECT i.id_indicador, i.vendido, i.descuento, i.tipo_correccion, COUNT(*) renglones
FROM   H_PRODUCTO h JOIN D_INDICADOR i ON i.id_indicador = h.id_indicador
GROUP  BY i.id_indicador, i.vendido, i.descuento, i.tipo_correccion
ORDER  BY i.id_indicador;

-- V6. Totales de control
--     Esperado: adquisicion 705,308,178.82 | valuacion 1,683,625,706.47
--               venta 161,881,460.92 | utilidad 43,836,945.42
SELECT SUM(imp_adquisicion) adquisicion, SUM(imp_valuacion) valuacion,
       SUM(imp_venta) venta, SUM(utilidad) utilidad
FROM   H_PRODUCTO;

-- V7. Renglones por particion (rubro 5a)
--     Esperado: sin venta 209,878 | b1_b2 2 | b3 19,807 | b4 30,256 | b5 26,916 | b6 14,602 | futuro 0
SELECT 'P_SIN_VENTA' particion, COUNT(*) renglones FROM H_PRODUCTO PARTITION (p_sin_venta) UNION ALL
SELECT 'P_2016_B1_B2', COUNT(*) FROM H_PRODUCTO PARTITION (p_2016_b1_b2) UNION ALL
SELECT 'P_2016_B3', COUNT(*) FROM H_PRODUCTO PARTITION (p_2016_b3) UNION ALL
SELECT 'P_2016_B4', COUNT(*) FROM H_PRODUCTO PARTITION (p_2016_b4) UNION ALL
SELECT 'P_2016_B5', COUNT(*) FROM H_PRODUCTO PARTITION (p_2016_b5) UNION ALL
SELECT 'P_2016_B6', COUNT(*) FROM H_PRODUCTO PARTITION (p_2016_b6) UNION ALL
SELECT 'P_FUTURO', COUNT(*) FROM H_PRODUCTO PARTITION (p_futuro);

-- V8. Limpieza de catalogos
--     Esperado: 0 renglones con 'Distrito Federal' o 'Baja California Norte';
--               regiones en mayusculas (CENTRO, CONURBADA, METROPOLITANA, NORTE, OCCIDENTE, SUR,
--               mas NO CATALOGADA y SIN VENTA); tipos Juegos = 2 productos y Tecnologia = 12
SELECT estado, COUNT(*) sucursales FROM D_SUCURSAL GROUP BY estado ORDER BY estado;
SELECT region, COUNT(*) sucursales FROM D_SUCURSAL GROUP BY region ORDER BY region;
SELECT id_tipo, tipo_producto, COUNT(*) productos FROM D_PRODUCTO GROUP BY id_tipo, tipo_producto ORDER BY id_tipo;

-- V9. Indicadores del caso (adelanto de explotacion)
--     Esperado: % corregidos en adquisiciones 5.86 (17,656 de 301,461) | en ventas 8.61
--     Criterios de los KPI (solo productos vendidos):
--       dias de inventario = promedio de (fecha de venta - fecha disponible),
--         con fecha disponible = fecha de adquisicion + 150 dias
--         bien: menos de 30 | advertencia: de 30 a 45 | malo: mas de 45
--       % de utilidad = (suma de venta / suma de adquisicion - 1) x 100
--         bien: mas de 35 | advertencia: de 30 a 35 | malo: menos de 30
--       El caso da el limite (30 dias y 35 %); el segundo corte (45 dias y
--       30 %) lo fijo el equipo para tener las 3 senales.
--               dias de inventario promedio 24.12 | % de utilidad 37.14
SELECT ROUND(100 * SUM(CASE WHEN i.corregido = 'si' THEN 1 ELSE 0 END) / COUNT(*), 2) pct_corr_adquisiciones,
       ROUND(100 * SUM(CASE WHEN i.corregido = 'si' AND i.vendido = 'si' THEN 1 ELSE 0 END)
                 / SUM(CASE WHEN i.vendido = 'si' THEN 1 ELSE 0 END), 2) pct_corr_ventas,
       ROUND(AVG(h.dias_inventario), 2) dias_inventario_prom,
       ROUND((SUM(h.imp_venta) / SUM(CASE WHEN i.vendido = 'si' THEN h.imp_adquisicion END) - 1) * 100, 2) pct_utilidad
FROM   H_PRODUCTO h JOIN D_INDICADOR i ON i.id_indicador = h.id_indicador;

-- V10. Productos huerfanos eliminados y sucursal 999
--     Esperado: 331,961 adquisiciones en el stage | 30,500 de productos huerfanos
--               | 301,461 renglones en el hecho | 0 huerfanos en el hecho
--               | 87,403 renglones en la sucursal 999
SELECT (SELECT COUNT(*) FROM ADQUISICIONES) adquisiciones_stage,
       (SELECT COUNT(*) FROM ADQUISICIONES a
         WHERE NOT EXISTS (SELECT 1 FROM PRODUCTOS p WHERE p.id_producto = a.id_producto)) huerfanos_eliminados,
       (SELECT COUNT(*) FROM H_PRODUCTO) renglones_hecho,
       (SELECT COUNT(*) FROM H_PRODUCTO h
         WHERE NOT EXISTS (SELECT 1 FROM PRODUCTOS p WHERE p.id_producto = h.id_producto)) huerfanos_en_hecho,
       (SELECT COUNT(*) FROM H_PRODUCTO h JOIN D_SUCURSAL s ON s.id_sucursal = h.id_sucursal_adquisicion
         WHERE s.cod_sucursal = 999) renglones_sucursal_999
FROM   dual;
