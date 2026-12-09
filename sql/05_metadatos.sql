-- =====================================================================
-- Caso Final Montpawn - Inteligencia de Negocios
-- 05_metadatos.sql  |  Rubro 4b: metadatos tecnicos de la tabla de hechos
-- Registra los comentarios en el diccionario de datos y los consulta.
-- =====================================================================

COMMENT ON TABLE H_PRODUCTO IS 'Tabla de hechos. El renglon se crea cuando se compra el producto y se completa cuando se vende. No trae los productos que no estan en el catalogo.';

COMMENT ON COLUMN H_PRODUCTO.folio_producto          IS 'Folio del producto (llave primaria)';
COMMENT ON COLUMN H_PRODUCTO.id_tiempo_adquisicion   IS 'Fecha de compra';
COMMENT ON COLUMN H_PRODUCTO.id_tiempo_disponible    IS 'Fecha en que ya se puede vender (compra + 150 dias)';
COMMENT ON COLUMN H_PRODUCTO.id_tiempo_venta         IS 'Fecha de venta, -1 si no se ha vendido. Por esta columna se particiona';
COMMENT ON COLUMN H_PRODUCTO.id_sucursal_adquisicion IS 'Sucursal que lo compro. Si no esta en el catalogo va a la 999';
COMMENT ON COLUMN H_PRODUCTO.id_sucursal_venta       IS 'Sucursal que lo vendio, -1 si no se ha vendido';
COMMENT ON COLUMN H_PRODUCTO.id_producto             IS 'Producto (solo los del catalogo)';
COMMENT ON COLUMN H_PRODUCTO.id_indicador            IS 'Si se vendio, si tuvo descuento y si se corrigio';
COMMENT ON COLUMN H_PRODUCTO.id_venta                IS 'Numero de venta';
COMMENT ON COLUMN H_PRODUCTO.id_proveedor            IS 'Quien le vendio el producto a Montpawn';
COMMENT ON COLUMN H_PRODUCTO.id_cliente              IS 'Cliente que lo compro';
COMMENT ON COLUMN H_PRODUCTO.imp_adquisicion         IS 'Lo que pago Montpawn';
COMMENT ON COLUMN H_PRODUCTO.imp_valuacion           IS 'Lo que vale segun el valuador (ya corregido)';
COMMENT ON COLUMN H_PRODUCTO.imp_venta               IS 'En cuanto se vendio';
COMMENT ON COLUMN H_PRODUCTO.utilidad                IS 'Venta menos adquisicion. KPI: mas de 35%';
COMMENT ON COLUMN H_PRODUCTO.utilidad_teorica        IS 'Valuacion menos adquisicion';
COMMENT ON COLUMN H_PRODUCTO.dias_inventario         IS 'Dias que tardo en venderse desde que estuvo disponible. KPI: menos de 30';
COMMENT ON COLUMN H_PRODUCTO.cantidad                IS 'Siempre 1, para contar';

COMMENT ON TABLE D_TIEMPO    IS 'Calendario, un renglon por dia';
COMMENT ON TABLE D_SUCURSAL  IS 'Sucursales. La 999 es para las que no estan en el catalogo';
COMMENT ON TABLE D_PRODUCTO  IS 'Productos con su tipo';
COMMENT ON TABLE D_INDICADOR IS 'Vendido, descuento y correccion';

-- ---------------------------------------------------------------------
-- Consultas al diccionario de datos (capturas del rubro 4b)
-- ---------------------------------------------------------------------
SET LINESIZE 200
COLUMN columna    FORMAT A26
COLUMN tipo       FORMAT A14
COLUMN nulos      FORMAT A5
COLUMN comentario FORMAT A120
COLUMN comments   FORMAT A150

-- M1. Comentario de la tabla
SELECT table_name, comments FROM user_tab_comments WHERE table_name = 'H_PRODUCTO';

-- M2. Columnas, tipo, nulos y comentario
SELECT c.column_name AS columna,
       c.data_type || CASE WHEN c.data_precision IS NOT NULL
                           THEN '(' || c.data_precision || CASE WHEN c.data_scale > 0 THEN ',' || c.data_scale END || ')' END AS tipo,
       c.nullable AS nulos,
       m.comments AS comentario
FROM   user_tab_columns c
JOIN   user_col_comments m ON m.table_name = c.table_name AND m.column_name = c.column_name
WHERE  c.table_name = 'H_PRODUCTO'
ORDER  BY c.column_id;

-- M3. Restricciones (llave primaria y llaves foraneas)
COLUMN restriccion FORMAT A16
COLUMN columna_fk  FORMAT A26
COLUMN referencia  FORMAT A16
SELECT c.constraint_name AS restriccion,
       DECODE(c.constraint_type, 'P', 'Primaria', 'R', 'Foranea') AS tipo,
       cc.column_name AS columna_fk,
       r.table_name AS referencia
FROM   user_constraints c
JOIN   user_cons_columns cc ON cc.constraint_name = c.constraint_name
LEFT JOIN user_constraints r ON r.constraint_name = c.r_constraint_name
WHERE  c.table_name = 'H_PRODUCTO' AND c.constraint_type IN ('P', 'R')
ORDER  BY c.constraint_type, c.constraint_name;

-- M4. Particiones
COLUMN particion FORMAT A14
COLUMN limite    FORMAT A12
SELECT partition_name AS particion, partition_position AS posicion, num_rows AS renglones
FROM   user_tab_partitions
WHERE  table_name = 'H_PRODUCTO'
ORDER  BY partition_position;
