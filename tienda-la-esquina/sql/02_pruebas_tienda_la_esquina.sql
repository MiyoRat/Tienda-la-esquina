/* =====================================================================
   PRUEBAS Y DEMOSTRACIÓN - Tienda La Esquina
   Ejecutar con la cuenta administradora DESPUÉS de 01_tienda_la_esquina.sql
   Ejecutar las secciones en orden: los resultados esperados dependen de
   los datos de ejemplo y de las secciones anteriores.
   Las líneas comentadas de la sección 8 son ERRORES ESPERADOS: quita el
   "--" y ejecútalas de una en una (un error detiene el script en Workbench).
   ===================================================================== */
USE tienda_la_esquina;

/* ---------- 1. PROCEDIMIENTOS: inserción y actualización ---------- */
CALL sp_alta_categoria('Limpieza');                                   -- INSERCIÓN (id 4)
CALL sp_alta_producto('Cloro', '1 L', NULL, NULL, 4, 22.00, 5);       -- INSERCIÓN (id 6)
CALL sp_modificar_producto(6, 'Cloro', '1 L', 'Limpiex', NULL, 4, 24.00, 5, 1);  -- ACTUALIZACIÓN
CALL sp_modificar_categoria(4, 'Limpieza del hogar', 1);              -- ACTUALIZACIÓN
SELECT * FROM v_categorias;
SELECT * FROM v_existencias WHERE id_producto = 6;   -- marca Limpiex, precio 24.00, existencia 0

/* ---------- 2. TRIGGER DE RECEPCIÓN ---------- */
SELECT id_producto, nombre, existencia FROM v_existencias WHERE reabastecer = 1;  -- Frijol (5) y Cloro (0)
CALL sp_registrar_recepcion(5, 10, 'Reposición', NULL);
SELECT existencia FROM v_existencias WHERE id_producto = 5;           -- 5 + 10 = 15
SELECT id_producto, nombre, existencia FROM v_existencias WHERE reabastecer = 1;  -- sólo Cloro
SELECT * FROM v_recepciones ORDER BY fecha DESC;                      -- historial

/* ---------- 3. FUNCIONES con datos conocidos ---------- */
SELECT fn_total_venta(1) AS total_venta_1,      -- 88.00  (3*18 + 2*17)
       fn_total_venta(2) AS total_venta_2,      -- 104.00 (2*28 + 4*12)
       fn_total_venta(3) AS total_venta_3;      -- 35.00  (1*35)
SELECT fn_ingresos(CURDATE(), CURDATE()) AS ingresos_hoy;             -- 88.00 (sólo la venta 1 está pagada)

/* ---------- 4. PRECIO HISTÓRICO Y PRECIO AL CONFIRMAR ---------- */
-- 4a. Cambiar el precio no altera una venta ya confirmada
CALL sp_modificar_producto(1, 'Refresco de cola', '600 ml', 'Cola Rica', '7501000000011', 1, 25.00, 12, 1);
SELECT precio_unitario FROM v_detalle_venta WHERE id_venta = 1 AND id_producto = 1;  -- sigue en 18.00
CALL sp_modificar_producto(1, 'Refresco de cola', '600 ml', 'Cola Rica', '7501000000011', 1, 18.00, 12, 1);

-- 4b. Al confirmar se aplica el precio vigente (venta 3 estaba en captura con 35.00)
CALL sp_modificar_producto(5, 'Frijol negro', '900 g', NULL, NULL, 3, 36.00, 6, 1);
CALL sp_confirmar_venta(3);
SELECT precio_unitario, total_venta FROM v_detalle_venta WHERE id_venta = 3;         -- 36.00 y 36.00
CALL sp_modificar_producto(5, 'Frijol negro', '900 g', NULL, NULL, 3, 35.00, 6, 1);
SELECT existencia FROM v_existencias WHERE id_producto = 5;           -- 15 - 1 = 14

/* ---------- 5. FLUJO COMPLETO (demostración) ---------- */
-- Catálogo y existencias
SELECT * FROM v_existencias WHERE activo = 1;

-- Crear venta, agregar varios productos y corregirla mientras está en captura
CALL sp_crear_venta();
SET @v4 = LAST_INSERT_ID();
CALL sp_agregar_producto_venta(@v4, 1, 2);       -- Cola x2 = 36.00
CALL sp_agregar_producto_venta(@v4, 4, 1);       -- Arroz x1 = 28.00
CALL sp_agregar_producto_venta(@v4, 2, 3);       -- Agua x3 = 36.00
CALL sp_modificar_cantidad_venta(@v4, 2, 2);     -- corrige Agua a x2 = 24.00
CALL sp_agregar_producto_venta(@v4, 3, 1);       -- Papas x1 (se quitará)
CALL sp_quitar_producto_venta(@v4, 3);
SELECT * FROM v_detalle_venta WHERE id_venta = @v4;                   -- 3 renglones
SELECT fn_total_venta(@v4) AS total;                                  -- 36 + 28 + 24 = 88.00

-- Confirmar: descuenta inventario (Cola 45->43, Arroz 18->17, Agua 56->54)
CALL sp_confirmar_venta(@v4);
SELECT id_producto, nombre, existencia FROM v_existencias WHERE id_producto IN (1,2,4);

-- TRIGGER DE PAGO: registrar pagos y ver el cambio de estado_cobro
SELECT id_venta, estado, estado_cobro, total FROM v_ventas WHERE estado_cobro = 'PENDIENTE';  -- ventas 2, 3 y @v4
CALL sp_registrar_pago(@v4, 88.00, 'TARJETA');
CALL sp_registrar_pago(2, 104.00, 'TRANSFERENCIA');
SELECT id_venta, estado, estado_cobro, total, metodo FROM v_ventas;  -- ventas 1, 2 y @v4 PAGADA; venta 3 PENDIENTE (36.00)

/* ---------- 6. INFORMES ---------- */
-- Ingresos por día y por periodo (por función)
SELECT * FROM v_ingresos_por_dia;                                      -- hoy: 3 ventas cobradas, 280.00
SELECT fn_ingresos(CURDATE(), CURDATE()) AS ingresos_periodo;          -- 88 + 88 + 104 = 280.00
-- Productos más vendidos en un periodo
SELECT nombre_producto, presentacion, SUM(unidades_vendidas) AS unidades, SUM(importe_vendido) AS importe
  FROM v_productos_vendidos
 WHERE dia BETWEEN CURDATE() AND CURDATE()
 GROUP BY nombre_producto, presentacion
 ORDER BY unidades DESC;       -- Agua 6, Cola 5, Arroz 3, Papas 2, Frijol 1
-- Búsquedas
SELECT * FROM v_existencias WHERE nombre LIKE '%cola%' OR marca LIKE '%cola%'
    OR categoria LIKE '%cola%' OR codigo_barras = 'cola';              -- por nombre/marca/categoría/código
SELECT * FROM v_existencias WHERE codigo_barras = '7501000000042';     -- Arroz
SELECT * FROM v_ventas WHERE DATE(fecha) = CURDATE();                  -- ventas del día
SELECT * FROM v_ventas WHERE estado = 'CONFIRMADA' AND estado_cobro = 'PENDIENTE';  -- pendientes de cobro
SELECT * FROM v_ventas WHERE id_venta = 1;                             -- por número

/* ---------- 7. COHERENCIA DEL INVENTARIO (debe devolver 0 filas) ---------- */
SELECT p.id_producto, p.existencia,
       IFNULL(r.rec, 0) - IFNULL(v.ven, 0) AS esperado
  FROM producto p
  LEFT JOIN (SELECT id_producto, SUM(cantidad) AS rec FROM recepcion GROUP BY id_producto) r
         ON r.id_producto = p.id_producto
  LEFT JOIN (SELECT d.id_producto, SUM(d.cantidad) AS ven
               FROM detalle_venta d JOIN venta ve ON ve.id_venta = d.id_venta
              WHERE ve.estado = 'CONFIRMADA' GROUP BY d.id_producto) v
         ON v.id_producto = p.id_producto
 WHERE p.existencia <> IFNULL(r.rec, 0) - IFNULL(v.ven, 0);

/* ---------- 8. ERRORES ESPERADOS (ejecutar uno a uno) ---------- */
-- Existencia insuficiente: no confirma nada (la existencia de Papas no cambia)
--   CALL sp_crear_venta(); SET @x = LAST_INSERT_ID();
--   CALL sp_agregar_producto_venta(@x, 3, 1);
--   CALL sp_agregar_producto_venta(@x, 5, 99);
--   CALL sp_confirmar_venta(@x);                                  -- ERROR: Existencia insuficiente
--   SELECT existencia FROM v_existencias WHERE id_producto = 3;   -- sigue en 28
-- Confirmar sin productos o venta inexistente:
--   CALL sp_crear_venta(); CALL sp_confirmar_venta(LAST_INSERT_ID());   -- ERROR
--   CALL sp_confirmar_venta(99999);                                     -- ERROR
-- Cantidades y datos inválidos:
--   CALL sp_agregar_producto_venta(@x, 3, 0);                     -- ERROR
--   CALL sp_registrar_recepcion(1, -5, NULL, NULL);               -- ERROR (trigger de recepción)
--   CALL sp_registrar_recepcion(99999, 5, NULL, NULL);            -- ERROR: producto inexistente
--   CALL sp_alta_producto('Prueba', '1 pza', NULL, NULL, 1, -1, 0);   -- ERROR: precio negativo
--   CALL sp_alta_categoria('Bebidas');                            -- ERROR: categoría repetida
--   CALL sp_alta_producto('Arroz', '1 kg', NULL, NULL, 3, 30, 0); -- ERROR: producto repetido
-- Producto desactivado no se vende ni recibe mercancía:
--   CALL sp_modificar_producto(3, 'Papas fritas', '45 g', 'Crujix', '7501000000035', 2, 17.00, 10, 0);
--   CALL sp_agregar_producto_venta(@x, 3, 1);                     -- ERROR
--   CALL sp_registrar_recepcion(3, 5, NULL, NULL);                -- ERROR
--   CALL sp_modificar_producto(3, 'Papas fritas', '45 g', 'Crujix', '7501000000035', 2, 17.00, 10, 1);
-- Venta confirmada bloqueada:
--   CALL sp_agregar_producto_venta(1, 2, 1);                      -- ERROR
--   CALL sp_modificar_cantidad_venta(1, 1, 99);                   -- ERROR
--   CALL sp_quitar_producto_venta(1, 1);                          -- ERROR
-- Pagos inválidos (trigger de pago):
--   CALL sp_registrar_pago(99999, 10, 'EFECTIVO');                -- ERROR: venta inexistente
--   CALL sp_registrar_pago(1, 88.00, 'EFECTIVO');                 -- ERROR: pago duplicado
--   CALL sp_registrar_pago(@x, 0, 'EFECTIVO');                    -- ERROR: venta no confirmada
--   CALL sp_registrar_pago(3, 10.00, 'EFECTIVO');                 -- ERROR: importe distinto del total
--   CALL sp_registrar_pago(3, 36.00, 'CHEQUE');                   -- ERROR: método inválido
--   SELECT estado_cobro FROM v_ventas WHERE id_venta = 3;         -- sigue PENDIENTE
-- Historial protegido (como administrador):
--   DELETE FROM producto WHERE id_producto = 1;                   -- ERROR: tiene historial
--   DELETE FROM categoria WHERE id_categoria = 1;                 -- ERROR

/* =====================================================================
   9. DOCUMENTACIÓN DE TRIGGERS
   ---------------------------------------------------------------------
   trg_recepcion_bi  | BEFORE INSERT en recepcion
       Modifica: nada; rechaza la recepción si el producto no existe, está
       desactivado o la cantidad no es positiva.
       Prueba: sección 8 (recepción negativa / producto inexistente / desactivado).
   trg_recepcion_ai  | AFTER INSERT en recepcion
       Modifica: producto.existencia = existencia + cantidad recibida.
       Prueba: sección 2 (Frijol 5 -> 15). Sección 7 comprueba la coherencia.
   trg_detalle_bi/bu/bd | BEFORE INSERT/UPDATE/DELETE en detalle_venta
       Modifica: nada; bloquea cambios si la venta ya está confirmada y
       rechaza cantidades no positivas o productos desactivados.
       Prueba: sección 5 (corregir venta en captura) y sección 8 (venta confirmada).
   trg_pago_bi       | BEFORE INSERT en pago
       Modifica: nada; rechaza pagos de ventas inexistentes o sin confirmar,
       pagos duplicados e importes distintos del total.
       Prueba: sección 8 (pagos inválidos).
   trg_pago_ai       | AFTER INSERT en pago
       Modifica: venta.estado_cobro de PENDIENTE a PAGADA.
       Prueba: sección 5 (ventas @v4 y 2 pasan a PAGADA; la venta 3 sigue PENDIENTE).
   ===================================================================== */
