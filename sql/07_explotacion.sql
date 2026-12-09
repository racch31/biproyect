-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 07_explotacion.sql | Rubro 6a: respuestas a las preguntas del caso
-- Ejecutar despues de 06_implementacion.sql (esquema CF2 o WKSP_MONTPAWNRG).
-- Las preguntas de ventas leen MV_VENTAS (rubro 5b); las que necesitan
-- datos que la vista no guarda leen H_PRODUCTO y sus dimensiones.
-- Cada consulta trae el resultado obtenido en Oracle Autonomous Database
-- (workspace APEX MONTPAWN_RG).
-- =====================================================================

-- ---------------------------------------------------------------------
-- P1. Monto de ventas y de utilidad bimestral                [MV_VENTAS]
-- Resultado: B3 32,899,315.34 / 10,387,261.18 | B4 54,228,155.59 / 14,110,048.31
--            B5 47,698,060.03 / 12,041,166.95 | B6 27,040,871.98 / 7,296,372.12
--            (B1 y B2 tienen 1 venta cada uno: las 2 fechas atipicas)
-- ---------------------------------------------------------------------
SELECT anio, bimestre,
       SUM(productos)            AS productos_vendidos,
       ROUND(SUM(venta), 2)      AS monto_venta,
       ROUND(SUM(utilidad), 2)   AS utilidad,
       ROUND((SUM(venta) / SUM(adquisicion) - 1) * 100, 2) AS pct_utilidad
FROM   MV_VENTAS
GROUP  BY anio, bimestre
ORDER  BY anio, bimestre;

-- ---------------------------------------------------------------------
-- P2. Porcentaje de registros con datos corregidos           [H_PRODUCTO]
-- Resultado: adquisiciones 5.86 % (17,656 de 301,461)
--           ventas 8.61 % (7,883 de 91,583)
-- ---------------------------------------------------------------------
SELECT 'Adquisiciones' AS tabla,
       COUNT(*)                                            AS registros,
       SUM(CASE WHEN i.corregido = 'si' THEN 1 ELSE 0 END) AS corregidos,
       ROUND(AVG(CASE WHEN i.corregido = 'si' THEN 100 ELSE 0 END), 2) AS pct_corregidos
FROM   H_PRODUCTO h JOIN D_INDICADOR i ON i.id_indicador = h.id_indicador
UNION ALL
SELECT 'Ventas',
       COUNT(*),
       SUM(CASE WHEN i.corregido = 'si' THEN 1 ELSE 0 END),
       ROUND(AVG(CASE WHEN i.corregido = 'si' THEN 100 ELSE 0 END), 2)
FROM   H_PRODUCTO h JOIN D_INDICADOR i ON i.id_indicador = h.id_indicador
WHERE  i.vendido = 'si';

-- ---------------------------------------------------------------------
-- P3. Las 5 sucursales mas compradoras por numero de productos [H_PRODUCTO]
-- Se excluye la sucursal 999, que agrupa a las 203 sucursales huerfanas
-- (87,403 adquisiciones) y no es una sucursal real.
-- Resultado: 162 Jalisco 9,626 | 204 Baja California 9,141 | 207 Guanajuato 8,666
--           | 195 Michoacan 7,708 | 189 Veracruz 6,971
-- ---------------------------------------------------------------------
SELECT *
FROM  (SELECT s.cod_sucursal, s.estado, s.region, s.nivel,
              COUNT(*) AS productos_adquiridos,
              RANK() OVER (ORDER BY COUNT(*) DESC) AS lugar
       FROM   H_PRODUCTO h
       JOIN   D_SUCURSAL s ON s.id_sucursal = h.id_sucursal_adquisicion
       WHERE  s.cod_sucursal <> 999
       GROUP  BY s.cod_sucursal, s.estado, s.region, s.nivel)
WHERE  lugar <= 5
ORDER  BY lugar;

-- ---------------------------------------------------------------------
-- P4. Los 3 productos mas vendidos por region, sin Otros      [MV_VENTAS]
-- Resultado: Taladros es el 1o en todas las regiones salvo SUR
--           (Herramientas Mecanicas 456, Taladros 369, Televisores 306)
-- ---------------------------------------------------------------------
SELECT region, lugar, producto, tipo_producto, productos_vendidos
FROM  (SELECT region, producto, tipo_producto,
              SUM(productos) AS productos_vendidos,
              RANK() OVER (PARTITION BY region ORDER BY SUM(productos) DESC) AS lugar
       FROM   MV_VENTAS
       WHERE  producto <> 'Otros'
       GROUP  BY region, producto, tipo_producto)
WHERE  lugar <= 3
ORDER  BY region, lugar;

-- ---------------------------------------------------------------------
-- P5. Los 2 tipos de producto que menos se venden por region  [MV_VENTAS]
-- Resultado: Oro y Vehiculos en todas las regiones salvo SUR (Oro 33, Hogar 128)
-- ---------------------------------------------------------------------
SELECT region, lugar, tipo_producto, productos_vendidos
FROM  (SELECT region, tipo_producto,
              SUM(productos) AS productos_vendidos,
              RANK() OVER (PARTITION BY region ORDER BY SUM(productos) ASC) AS lugar
       FROM   MV_VENTAS
       GROUP  BY region, tipo_producto)
WHERE  lugar <= 2
ORDER  BY region, lugar;

-- ---------------------------------------------------------------------
-- P6. Porcentaje de productos por region vendidos con descuento [MV_VENTAS]
-- Resultado: NORTE 57.80 | METROPOLITANA 53.68 | CENTRO 53.23 | OCCIDENTE 52.32
--           | CONURBADA 46.27 | SUR 30.12
-- ---------------------------------------------------------------------
SELECT region,
       SUM(productos)                                              AS vendidos,
       SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)   AS con_descuento,
       ROUND(SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)
             / SUM(productos) * 100, 2)                            AS pct_con_descuento
FROM   MV_VENTAS
GROUP  BY region
ORDER  BY pct_con_descuento DESC;

-- ---------------------------------------------------------------------
-- P7. Maximo, minimo, promedio y desviacion estandar de la utilidad
--     teorica (valuacion - adquisicion) por region            [H_PRODUCTO]
-- La utilidad teorica nace al comprar, por eso se agrupa por la region
-- de la sucursal que adquiere. NO CATALOGADA es la sucursal 999 (las
-- sucursales huerfanas) y concentra el atipico de 415 millones.
-- Resultado (promedio): SUR 2,082.66 | NORTE 2,051.08 | METROPOLITANA 2,008.28
--           | CENTRO 1,801.04 | OCCIDENTE 1,511.93 | CONURBADA 1,475.40
--           | NO CATALOGADA 6,674.25
-- ---------------------------------------------------------------------
SELECT s.region,
       COUNT(*)                              AS productos,
       MAX(h.utilidad_teorica)               AS maximo,
       MIN(h.utilidad_teorica)               AS minimo,
       ROUND(AVG(h.utilidad_teorica), 2)     AS promedio,
       ROUND(STDDEV(h.utilidad_teorica), 2)  AS desviacion_estandar
FROM   H_PRODUCTO h
JOIN   D_SUCURSAL s ON s.id_sucursal = h.id_sucursal_adquisicion
GROUP  BY s.region
ORDER  BY promedio DESC;

-- ---------------------------------------------------------------------
-- P8. Los 10 productos y su tipo con mas dias en inventario   [H_PRODUCTO]
-- Resultado: el maximo es 204 dias (2 folios de Otros vendidos el 22/11/2016)
-- ---------------------------------------------------------------------
SELECT *
FROM  (SELECT h.folio_producto, p.producto, p.tipo_producto,
              td.fecha AS fecha_disponible, tv.fecha AS fecha_venta,
              h.dias_inventario,
              ROW_NUMBER() OVER (ORDER BY h.dias_inventario DESC, h.folio_producto) AS lugar
       FROM   H_PRODUCTO h
       JOIN   D_PRODUCTO p  ON p.id_producto = h.id_producto
       JOIN   D_TIEMPO  td  ON td.id_tiempo  = h.id_tiempo_disponible
       JOIN   D_TIEMPO  tv  ON tv.id_tiempo  = h.id_tiempo_venta
       WHERE  h.id_tiempo_venta > 0)
WHERE  lugar <= 10
ORDER  BY lugar;

-- ---------------------------------------------------------------------
-- P9. Numero de productos vendidos por dia de la semana       [H_PRODUCTO]
-- Resultado: Lun 13,137 | Mar 11,276 | Mie 0 | Jue 15,711 | Vie 19,643
--           | Sab 17,760 | Dom 14,056
-- (MV_VENTAS no guarda el dia, por eso se lee el hecho)
-- ---------------------------------------------------------------------
SELECT t.dia_semana, t.nombre_dia,
       COUNT(*) AS productos_vendidos
FROM   H_PRODUCTO h
JOIN   D_TIEMPO t ON t.id_tiempo = h.id_tiempo_venta
WHERE  h.id_tiempo_venta > 0
GROUP  BY t.dia_semana, t.nombre_dia
ORDER  BY t.dia_semana;

-- ---------------------------------------------------------------------
-- P10. Estados con mayor numero de sucursales                 [D_SUCURSAL]
-- Solo sucursales del catalogo (sin la 999 No catalogado ni Sin venta).
-- Resultado: Estado de Mexico 48 | Ciudad de Mexico 47 | Veracruz 36
--           | Jalisco 24 | Nuevo Leon 22
-- ---------------------------------------------------------------------
SELECT *
FROM  (SELECT estado,
              COUNT(*) AS sucursales,
              RANK() OVER (ORDER BY COUNT(*) DESC) AS lugar
       FROM   D_SUCURSAL
       WHERE  vigente = 'si'
       AND    estado NOT IN ('No catalogado', 'Sin venta')
       GROUP  BY estado)
WHERE  lugar <= 5
ORDER  BY lugar;

-- ---------------------------------------------------------------------
-- P11. Los 8 clientes mas compradores por monto               [H_PRODUCTO]
-- Resultado: 1o cliente 809569 con 1,416,681.85 en 39 compras
-- ---------------------------------------------------------------------
SELECT *
FROM  (SELECT h.id_cliente,
              COUNT(*)                 AS compras,
              ROUND(SUM(h.imp_venta), 2) AS monto,
              RANK() OVER (ORDER BY SUM(h.imp_venta) DESC) AS lugar
       FROM   H_PRODUCTO h
       WHERE  h.id_tiempo_venta > 0
       GROUP  BY h.id_cliente)
WHERE  lugar <= 8
ORDER  BY lugar;

-- ---------------------------------------------------------------------
-- P12. Porcentaje de productos vendidos con descuento, por tipo [MV_VENTAS]
-- Resultado: Juegos 80.22 | Cultura y decoracion 71.64 | Herramientas 69.80
--           | Tecnologia 66.14 | Hogar 56.45 | Vehiculos 47.98 | Oro 46.92 | Otros 3.74
-- ---------------------------------------------------------------------
SELECT tipo_producto,
       SUM(productos)                                              AS vendidos,
       SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)   AS con_descuento,
       ROUND(SUM(CASE WHEN descuento = 'si' THEN productos ELSE 0 END)
             / SUM(productos) * 100, 2)                            AS pct_con_descuento
FROM   MV_VENTAS
GROUP  BY tipo_producto
ORDER  BY pct_con_descuento DESC;
