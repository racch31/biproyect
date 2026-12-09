-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 03_hecho.sql  |  Rubro 3b: tabla de hechos H_PRODUCTO
-- Ejecutar despues de 02_dimensiones.sql.
-- Grano: un renglon por folio de producto adquirido; las columnas de
-- venta se llenan solo si el producto ya se vendio.
-- Cuando se crea el hecho: el renglon se crea cuando Montpawn ADQUIERE el
-- producto (fecha de adquisicion, fecha disponible, sucursal que adquiere,
-- producto e importes de adquisicion y valuacion) y se COMPLETA cuando el
-- producto se VENDE (fecha y sucursal de venta, importe de venta, utilidad
-- y dias de inventario). Mientras no se vende, las llaves de venta valen -1
-- y las medidas de venta quedan nulas.
-- La tabla nace particionada por fecha de venta (rubro 5a).
-- =====================================================================

CREATE TABLE H_PRODUCTO (
  folio_producto          NUMBER       NOT NULL,
  id_tiempo_adquisicion   NUMBER(8)    NOT NULL,
  id_tiempo_disponible    NUMBER(8)    NOT NULL,
  id_tiempo_venta         NUMBER(8)    NOT NULL,
  id_sucursal_adquisicion NUMBER       NOT NULL,
  id_sucursal_venta       NUMBER       NOT NULL,
  id_producto             NUMBER       NOT NULL,
  id_indicador            NUMBER(2)    NOT NULL,
  id_venta                NUMBER,
  id_proveedor            NUMBER,
  id_cliente              NUMBER,
  imp_adquisicion         NUMBER(14,2) NOT NULL,
  imp_valuacion           NUMBER(14,2) NOT NULL,
  imp_venta               NUMBER(14,2),
  utilidad                NUMBER(14,2),
  utilidad_teorica        NUMBER(14,2) NOT NULL,
  dias_inventario         NUMBER(5),
  cantidad                NUMBER(1)    DEFAULT 1 NOT NULL,
  CONSTRAINT pk_h_producto   PRIMARY KEY (folio_producto),
  CONSTRAINT fk_h_t_adq      FOREIGN KEY (id_tiempo_adquisicion)   REFERENCES D_TIEMPO (id_tiempo),
  CONSTRAINT fk_h_t_disp     FOREIGN KEY (id_tiempo_disponible)    REFERENCES D_TIEMPO (id_tiempo),
  CONSTRAINT fk_h_t_venta    FOREIGN KEY (id_tiempo_venta)         REFERENCES D_TIEMPO (id_tiempo),
  CONSTRAINT fk_h_suc_adq    FOREIGN KEY (id_sucursal_adquisicion) REFERENCES D_SUCURSAL (id_sucursal),
  CONSTRAINT fk_h_suc_venta  FOREIGN KEY (id_sucursal_venta)       REFERENCES D_SUCURSAL (id_sucursal),
  CONSTRAINT fk_h_producto   FOREIGN KEY (id_producto)             REFERENCES D_PRODUCTO (id_producto),
  CONSTRAINT fk_h_indicador  FOREIGN KEY (id_indicador)            REFERENCES D_INDICADOR (id_indicador)
)
PARTITION BY RANGE (id_tiempo_venta) (
  PARTITION p_sin_venta  VALUES LESS THAN (0),          -- productos no vendidos (id -1)
  PARTITION p_2016_b1_b2 VALUES LESS THAN (20160501),   -- enero-abril 2016
  PARTITION p_2016_b3    VALUES LESS THAN (20160701),   -- mayo-junio
  PARTITION p_2016_b4    VALUES LESS THAN (20160901),   -- julio-agosto
  PARTITION p_2016_b5    VALUES LESS THAN (20161101),   -- septiembre-octubre
  PARTITION p_2016_b6    VALUES LESS THAN (20170101),   -- noviembre-diciembre
  PARTITION p_futuro     VALUES LESS THAN (MAXVALUE)
);

-- ---------------------------------------------------------------------
-- Carga. Reglas aplicadas:
--  1. Ventas duplicadas (24 folios vendidos dos veces): se conserva la
--     venta de fecha mas reciente.
--  2. Anomalia = importe_adquisicion >= importe_valuacion (ambos a 2 decimales). Correccion:
--       vendido sin descuento -> valuacion = precio de venta
--       vendido con descuento -> valuacion = precio de venta + 10%
--       no vendido            -> se intercambian adquisicion y valuacion
--     El tipo de correccion queda en D_INDICADOR.
--  3. Todos los importes a 2 decimales.
--  4. Fecha disponible = fecha de adquisicion + 150 dias (5 meses de 30
--     dias). dias_inventario = fecha de venta - fecha disponible.
--  5. Productos huerfanos: las adquisiciones de los 6 productos que no
--     estan en el catalogo no se cargan (30,500 renglones, ninguno vendido).
--  6. Sucursales huerfanas: si la sucursal que adquiere no esta en el
--     catalogo, el renglon se asigna a la sucursal 999.
-- ---------------------------------------------------------------------
INSERT INTO H_PRODUCTO (
  folio_producto, id_tiempo_adquisicion, id_tiempo_disponible, id_tiempo_venta,
  id_sucursal_adquisicion, id_sucursal_venta, id_producto, id_indicador,
  id_venta, id_proveedor, id_cliente,
  imp_adquisicion, imp_valuacion, imp_venta, utilidad, utilidad_teorica,
  dias_inventario, cantidad)
WITH ventas_unicas AS (
  SELECT id_venta, folio_producto, descuento, f_venta, imp_venta, id_cliente_venta, sucursal_venta
  FROM  (SELECT s.id_venta, s.folio_producto, LOWER(TRIM(s.descuento)) AS descuento,
                TRUNC(s.fecha_venta) AS f_venta,
                ROUND(s.imp_venta, 2) AS imp_venta, s.id_cliente_venta, s.sucursal_venta,
                ROW_NUMBER() OVER (PARTITION BY s.folio_producto
                                   ORDER BY TRUNC(s.fecha_venta) DESC, s.imp_venta DESC) AS rn
         FROM   VENTAS s)
  WHERE  rn = 1
),
base AS (
  SELECT a.folio_producto, a.id_cliente_proveedor,
         NVL(sc.id_sucursal, 999) AS sucursal_adquisicion,   -- 999 si la sucursal no esta en el catalogo
         a.id_producto,
         TRUNC(a.fecha_adquisicion) AS f_adq,
         ROUND(a.importe_adquisicion, 2) AS adq0,
         ROUND(a.importe_valuacion, 2)   AS val0,
         CASE WHEN ROUND(a.importe_adquisicion, 2) >= ROUND(a.importe_valuacion, 2) THEN 1 ELSE 0 END AS anomalia,
         v.id_venta, v.descuento, v.f_venta, v.imp_venta, v.id_cliente_venta, v.sucursal_venta
  FROM   ADQUISICIONES a
  JOIN   PRODUCTOS pr ON pr.id_producto = a.id_producto     -- deja fuera los productos huerfanos
  LEFT JOIN SUCURSALES sc ON sc.id_sucursal = a.sucursal_adquisicion
  LEFT JOIN ventas_unicas v ON v.folio_producto = a.folio_producto
),
corr AS (
  SELECT b.*,
         CASE WHEN anomalia = 1 AND id_venta IS NULL THEN val0 ELSE adq0 END AS imp_adq,
         CASE WHEN anomalia = 1 AND id_venta IS NULL THEN adq0
              WHEN anomalia = 1 AND descuento = 'no' THEN imp_venta
              WHEN anomalia = 1 AND descuento = 'si' THEN ROUND(imp_venta * 1.10, 2)
              ELSE val0 END AS imp_val,
         CASE WHEN id_venta IS NULL AND anomalia = 0 THEN 1
              WHEN id_venta IS NULL AND anomalia = 1 THEN 2
              WHEN descuento = 'no' AND anomalia = 0 THEN 3
              WHEN descuento = 'no' AND anomalia = 1 THEN 4
              WHEN descuento = 'si' AND anomalia = 0 THEN 5
              ELSE 6 END AS id_indicador
  FROM   base b
)
SELECT c.folio_producto,
       TO_NUMBER(TO_CHAR(c.f_adq, 'YYYYMMDD')),
       TO_NUMBER(TO_CHAR(c.f_adq + 150, 'YYYYMMDD')),
       NVL(TO_NUMBER(TO_CHAR(c.f_venta, 'YYYYMMDD')), -1),
       sa.id_sucursal,
       NVL(sv.id_sucursal, -1),
       c.id_producto,
       c.id_indicador,
       c.id_venta,
       c.id_cliente_proveedor,
       c.id_cliente_venta,
       c.imp_adq,
       c.imp_val,
       c.imp_venta,
       c.imp_venta - c.imp_adq,
       c.imp_val - c.imp_adq,
       c.f_venta - (c.f_adq + 150),
       1
FROM   corr c
JOIN   D_SUCURSAL sa ON sa.cod_sucursal = c.sucursal_adquisicion AND sa.vigente = 'si'
LEFT JOIN D_SUCURSAL sv ON sv.cod_sucursal = c.sucursal_venta AND sv.vigente = 'si';

COMMIT;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'H_PRODUCTO');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'D_TIEMPO');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'D_SUCURSAL');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'D_PRODUCTO');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'D_INDICADOR');
END;
/
