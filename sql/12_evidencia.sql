-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 12_evidencia.sql | Rubros 1 y 2: consultas de evidencia
-- Cada consulta respalda una cifra que se cita en el reporte, y su
-- captura esta en los anexos de fuentes y de diseno.
-- Ejecutar en la base local CF2 despues de 03_hecho.sql, porque E4 y E6
-- leen H_PRODUCTO. Las demas leen las tablas de stage.
-- =====================================================================

-- ---------------------------------------------------------------------
-- E1. Anomalia por sucursal: mediana y sucursales con 20% o mas (captura 01b_ev_anomalia_mediana)
--     Esperado: 317 sucursales | 316 con anomalia | mediana 9.44 | 52 con 20% o mas
-- ---------------------------------------------------------------------
SELECT COUNT(*)                                          AS sucursales,
       SUM(CASE WHEN anomalias > 0 THEN 1 ELSE 0 END)    AS con_anomalia,
       ROUND(MEDIAN(pct), 2)                             AS mediana_pct,
       SUM(CASE WHEN pct >= 20 THEN 1 ELSE 0 END)        AS con_20_o_mas
FROM  (SELECT sucursal_adquisicion,
              SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2)
                       THEN 1 ELSE 0 END)                AS anomalias,
              100 * SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2)
                             THEN 1 ELSE 0 END) / COUNT(*) AS pct
       FROM   ADQUISICIONES
       GROUP  BY sucursal_adquisicion);

-- ---------------------------------------------------------------------
-- E2. Anomalia con mayor o igual y con mayor estricto (captura 01b_ev_anomalia_estricta)
--     Esperado: a 2 decimales 17,656 | 16,656 | 1,000 iguales
--               sin redondear 17,651 | 16,687 |   964 iguales
-- ---------------------------------------------------------------------
SELECT 'A 2 decimales' AS importes,
       SUM(CASE WHEN ROUND(importe_adquisicion, 2) >= ROUND(importe_valuacion, 2)
                THEN 1 ELSE 0 END) AS mayor_o_igual,
       SUM(CASE WHEN ROUND(importe_adquisicion, 2) >  ROUND(importe_valuacion, 2)
                THEN 1 ELSE 0 END) AS mayor_estricto,
       SUM(CASE WHEN ROUND(importe_adquisicion, 2) =  ROUND(importe_valuacion, 2)
                THEN 1 ELSE 0 END) AS iguales
FROM   ADQUISICIONES
UNION ALL
SELECT 'Sin redondear',
       SUM(CASE WHEN importe_adquisicion >= importe_valuacion THEN 1 ELSE 0 END),
       SUM(CASE WHEN importe_adquisicion >  importe_valuacion THEN 1 ELSE 0 END),
       SUM(CASE WHEN importe_adquisicion =  importe_valuacion THEN 1 ELSE 0 END)
FROM   ADQUISICIONES;

-- ---------------------------------------------------------------------
-- E3. Estados distintos en el catalogo y sucursales en Tlaxcala (captura 01b_ev_tlaxcala)
--     Esperado: 326 sucursales | 31 estados | 0 en Tlaxcala
-- ---------------------------------------------------------------------
SELECT COUNT(*)                                                         AS sucursales,
       COUNT(DISTINCT UPPER(TRIM(estado)))                              AS estados_distintos,
       SUM(CASE WHEN UPPER(estado) LIKE '%TLAXCALA%' THEN 1 ELSE 0 END) AS sucursales_en_tlaxcala
FROM   SUCURSALES;

-- ---------------------------------------------------------------------
-- E4. Dias de inventario negativos con 150 dias y con meses de calendario (captura 02b_ev_dias_negativos)
--     Esperado: 91,583 vendidos | 14 con 150 dias | 5,534 con 5 meses | 5,634 con ADD_MONTHS
--     ADD_MONTHS lleva el 29/02/2016 al 31/07/2016 y por eso cuenta 100 ventas mas.
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS vendidos,
       SUM(CASE WHEN dias_inventario < 0 THEN 1 ELSE 0 END)      AS negativos_con_150_dias,
       SUM(CASE WHEN MONTHS_BETWEEN(venta, adq) < 5 THEN 1 ELSE 0 END) AS negativos_con_5_meses,
       SUM(CASE WHEN venta < ADD_MONTHS(adq, 5) THEN 1 ELSE 0 END)     AS negativos_con_add_months
FROM  (SELECT dias_inventario,
              TO_DATE(TO_CHAR(id_tiempo_venta), 'YYYYMMDD')       AS venta,
              TO_DATE(TO_CHAR(id_tiempo_adquisicion), 'YYYYMMDD') AS adq
       FROM   H_PRODUCTO
       WHERE  id_tiempo_venta > 0);

-- ---------------------------------------------------------------------
-- E5. Ventas en la misma sucursal que adquirio el producto (captura 02b_ev_misma_sucursal)
--     Esperado: 91,607 ventas | 0 en la misma sucursal
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS ventas,
       SUM(CASE WHEN v.sucursal_venta = a.sucursal_adquisicion THEN 1 ELSE 0 END) AS en_la_misma_sucursal
FROM   VENTAS v
JOIN   ADQUISICIONES a ON a.folio_producto = v.folio_producto;

-- ---------------------------------------------------------------------
-- E6. Clientes y proveedores distintos, en las fuentes y en el modelo (captura 02b_ev_clientes)
--     Esperado: 61,812 | 208,410 | 61,812 | 193,738
-- ---------------------------------------------------------------------
SELECT (SELECT COUNT(DISTINCT id_cliente_venta)     FROM VENTAS)        AS clientes_fuente,
       (SELECT COUNT(DISTINCT id_cliente_proveedor) FROM ADQUISICIONES) AS proveedores_fuente,
       (SELECT COUNT(DISTINCT id_cliente)           FROM H_PRODUCTO)    AS clientes_modelo,
       (SELECT COUNT(DISTINCT id_proveedor)         FROM H_PRODUCTO)    AS proveedores_modelo
FROM   dual;

-- ---------------------------------------------------------------------
-- E7. Perfilado de id_cliente_venta en VENTAS (captura 01b_ev_perfilado_id_cliente_venta)
--     Esperado: 61,812 clientes | 91,607 ventas | 48,211 con una compra | 13,601 con dos o mas | maximo 197
-- ---------------------------------------------------------------------
SELECT COUNT(*)                                     AS clientes,
       SUM(compras)                                 AS ventas,
       SUM(CASE WHEN compras = 1 THEN 1 ELSE 0 END) AS con_una_compra,
       SUM(CASE WHEN compras > 1 THEN 1 ELSE 0 END) AS con_dos_o_mas,
       MAX(compras)                                 AS maximo_de_compras
FROM  (SELECT id_cliente_venta, COUNT(*) AS compras
       FROM   VENTAS
       GROUP  BY id_cliente_venta);

-- ---------------------------------------------------------------------
-- E8. Perfilado de imp_venta en VENTAS (captura 01b_ev_perfilado_imp_venta)
--     Esperado: minimo 0.2478 | maximo 235,520.92 | media 1,767.78 | mediana 1,062.00
--               suma 161,941,068.50 | 0 nulos | 0 ceros o negativos | 32,387 con mas de 2 decimales
-- ---------------------------------------------------------------------
SELECT MIN(imp_venta) AS minimo, MAX(imp_venta) AS maximo,
       ROUND(AVG(imp_venta), 2) AS media, MEDIAN(imp_venta) AS mediana,
       ROUND(SUM(imp_venta), 2) AS suma,
       COUNT(*) - COUNT(imp_venta)                     AS nulos,
       SUM(CASE WHEN imp_venta <= 0 THEN 1 ELSE 0 END) AS ceros_o_negativos,
       SUM(CASE WHEN imp_venta <> ROUND(imp_venta, 2)
                THEN 1 ELSE 0 END)                     AS mas_de_2_decimales
FROM   VENTAS;
