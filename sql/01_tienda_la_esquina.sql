/* =====================================================================
   TIENDA LA ESQUINA - Catálogo, existencias, ventas y pagos
   Motor: MySQL 8.0.16 o superior (necesita CHECK reales)
   Orden de ejecución (con una cuenta administradora, p. ej. root):
     1) 01_tienda_la_esquina.sql   (este archivo: crea y prepara la base)
     2) 03_usuario_app.sql         (crea la cuenta limitada de la aplicación)
     3) 02_pruebas_tienda_la_esquina.sql (demostración y pruebas)

   SUPUESTOS
   S1. Un producto se identifica por nombre + presentación (únicos juntos).
   S2. Marca y código de barras son opcionales: si no se conocen o no
       aplican se guardan como NULL (los procedimientos convierten el
       texto vacío en NULL). El código de barras, si existe, no se repite.
   S3. Desactivar = poner activo = 0. Nada con historial se borra
       (llaves foráneas con RESTRICT).
   S4. La venta tiene dos estados: EN_CAPTURA y CONFIRMADA. El total no se
       guarda: lo calcula fn_total_venta con el detalle, que queda
       bloqueado al confirmar.
   S5. En captura el renglón guarda un precio provisional. Al confirmar se
       toma el precio vigente del catálogo y se congelan nombre,
       presentación y precio.
   S6. Si se agrega dos veces el mismo producto a una venta, se suma la
       cantidad en un solo renglón.
   S7. Nivel mínimo por defecto = 0. Hay que reabastecer si
       existencia <= nivel mínimo.
   S8. Las ventas se buscan por fecha de venta; los ingresos se calculan
       por fecha de pago.
   S9. Sólo se paga una venta confirmada, una sola vez y por su total.
       Al pagar, la venta pasa de estado_cobro PENDIENTE a PAGADA.
   S10. La aplicación sólo lee vistas y ejecuta procedimientos/funciones;
        no accede directamente a las tablas (ver 03_usuario_app.sql).
   ===================================================================== */

DROP DATABASE IF EXISTS tienda_la_esquina;
CREATE DATABASE tienda_la_esquina CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE tienda_la_esquina;

SET SQL_SAFE_UPDATES = 0;   -- Workbench lo activa por defecto y bloquea algunos UPDATE

/* =====================================================================
   1. TABLAS
   ===================================================================== */

CREATE TABLE categoria (
  id_categoria INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  nombre       VARCHAR(60) NOT NULL UNIQUE,
  activa       INT NOT NULL DEFAULT 1,
  CHECK (CHAR_LENGTH(TRIM(nombre)) > 0),
  CHECK (activa IN (0,1))
);

CREATE TABLE producto (
  id_producto    INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  nombre         VARCHAR(100) NOT NULL,
  presentacion   VARCHAR(60)  NOT NULL,
  marca          VARCHAR(60)  NULL,
  codigo_barras  VARCHAR(20)  NULL UNIQUE,
  id_categoria   INT NOT NULL,
  precio_vigente DECIMAL(10,2) NOT NULL,
  existencia     INT NOT NULL DEFAULT 0,
  nivel_minimo   INT NOT NULL DEFAULT 0,
  activo         INT NOT NULL DEFAULT 1,
  UNIQUE (nombre, presentacion),
  FOREIGN KEY (id_categoria) REFERENCES categoria (id_categoria)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CHECK (CHAR_LENGTH(TRIM(nombre)) > 0),
  CHECK (CHAR_LENGTH(TRIM(presentacion)) > 0),
  CHECK (precio_vigente >= 0),
  CHECK (existencia >= 0),
  CHECK (nivel_minimo >= 0),
  CHECK (activo IN (0,1))
);

CREATE TABLE recepcion (
  id_recepcion INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  fecha        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  id_producto  INT NOT NULL,
  cantidad     INT NOT NULL,
  nota         VARCHAR(200) NULL,
  FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CHECK (cantidad > 0)
);

CREATE TABLE venta (
  id_venta     INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  fecha        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  estado       ENUM('EN_CAPTURA','CONFIRMADA') NOT NULL DEFAULT 'EN_CAPTURA',
  estado_cobro ENUM('PENDIENTE','PAGADA') NOT NULL DEFAULT 'PENDIENTE'
);

CREATE TABLE detalle_venta (
  id_detalle      INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  id_venta        INT NOT NULL,
  id_producto     INT NOT NULL,
  nombre_producto VARCHAR(100) NOT NULL,   -- copia: no cambia si cambia el catálogo
  presentacion    VARCHAR(60)  NOT NULL,   -- copia
  cantidad        INT NOT NULL,
  precio_unitario DECIMAL(10,2) NOT NULL,  -- precio acordado
  UNIQUE (id_venta, id_producto),
  FOREIGN KEY (id_venta) REFERENCES venta (id_venta)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  FOREIGN KEY (id_producto) REFERENCES producto (id_producto)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CHECK (cantidad > 0),
  CHECK (precio_unitario >= 0)
);

CREATE TABLE pago (
  id_pago  INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  id_venta INT NOT NULL UNIQUE,            -- un solo pago por venta
  fecha    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  importe  DECIMAL(12,2) NOT NULL,
  metodo   ENUM('EFECTIVO','TARJETA','TRANSFERENCIA') NOT NULL,
  FOREIGN KEY (id_venta) REFERENCES venta (id_venta)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CHECK (importe >= 0)
);

/* =====================================================================
   2. FUNCIONES
   ===================================================================== */
DELIMITER $$

-- Total de una venta: suma de cantidad * precio de su detalle
CREATE FUNCTION fn_total_venta(p_id_venta INT) RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
  RETURN IFNULL((SELECT SUM(cantidad * precio_unitario)
                   FROM detalle_venta WHERE id_venta = p_id_venta), 0);
END$$

-- Total de ingresos cobrados entre dos fechas (inclusive)
CREATE FUNCTION fn_ingresos(p_ini DATE, p_fin DATE) RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
  RETURN IFNULL((SELECT SUM(importe) FROM pago
                  WHERE fecha >= p_ini AND fecha < DATE_ADD(p_fin, INTERVAL 1 DAY)), 0);
END$$

/* =====================================================================
   3. TRIGGERS
   ===================================================================== */

-- Recepción (antes de insertar): producto válido y activo, cantidad positiva
CREATE TRIGGER trg_recepcion_bi BEFORE INSERT ON recepcion FOR EACH ROW
BEGIN
  DECLARE v_activo INT;
  IF NEW.cantidad IS NULL OR NEW.cantidad <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La cantidad recibida debe ser mayor que cero.';
  END IF;
  SELECT activo INTO v_activo FROM producto WHERE id_producto = NEW.id_producto;
  IF v_activo IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto no existe en el catálogo.';
  ELSEIF v_activo = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto está desactivado; no se puede recibir mercancía.';
  END IF;
END$$

-- Recepción (después de insertar): aumenta la existencia del producto
CREATE TRIGGER trg_recepcion_ai AFTER INSERT ON recepcion FOR EACH ROW
BEGIN
  UPDATE producto SET existencia = existencia + NEW.cantidad
   WHERE id_producto = NEW.id_producto;
END$$

-- Detalle de venta: sólo se agrega/cambia/quita mientras la venta está en captura
CREATE TRIGGER trg_detalle_bi BEFORE INSERT ON detalle_venta FOR EACH ROW
BEGIN
  DECLARE v_estado VARCHAR(20);
  DECLARE v_activo INT;
  IF NEW.cantidad IS NULL OR NEW.cantidad <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La cantidad vendida debe ser mayor que cero.';
  END IF;
  SELECT estado INTO v_estado FROM venta WHERE id_venta = NEW.id_venta;
  IF v_estado IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta no existe.';
  ELSEIF v_estado <> 'EN_CAPTURA' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta ya está confirmada: no se pueden agregar productos.';
  END IF;
  SELECT activo INTO v_activo FROM producto WHERE id_producto = NEW.id_producto;
  IF v_activo IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto no existe en el catálogo.';
  ELSEIF v_activo = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto está desactivado y no puede venderse.';
  END IF;
END$$

CREATE TRIGGER trg_detalle_bu BEFORE UPDATE ON detalle_venta FOR EACH ROW
BEGIN
  DECLARE v_estado VARCHAR(20);
  SELECT estado INTO v_estado FROM venta WHERE id_venta = OLD.id_venta;
  IF v_estado <> 'EN_CAPTURA' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta está confirmada: productos, cantidades y precios están bloqueados.';
  END IF;
  IF NEW.cantidad <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La cantidad vendida debe ser mayor que cero.';
  END IF;
END$$

CREATE TRIGGER trg_detalle_bd BEFORE DELETE ON detalle_venta FOR EACH ROW
BEGIN
  DECLARE v_estado VARCHAR(20);
  SELECT estado INTO v_estado FROM venta WHERE id_venta = OLD.id_venta;
  IF v_estado <> 'EN_CAPTURA' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta está confirmada: no se pueden quitar productos.';
  END IF;
END$$

-- Pago (antes de insertar): venta existente y confirmada, sin pago previo, importe = total
CREATE TRIGGER trg_pago_bi BEFORE INSERT ON pago FOR EACH ROW
BEGIN
  DECLARE v_estado VARCHAR(20);
  DECLARE v_total  DECIMAL(12,2);
  DECLARE v_msg    VARCHAR(128);
  SELECT estado INTO v_estado FROM venta WHERE id_venta = NEW.id_venta;
  IF v_estado IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede pagar una venta que no existe.';
  ELSEIF v_estado <> 'CONFIRMADA' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Sólo se pueden pagar ventas confirmadas.';
  END IF;
  IF EXISTS (SELECT 1 FROM pago WHERE id_venta = NEW.id_venta) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta ya tiene un pago registrado.';
  END IF;
  SET v_total = fn_total_venta(NEW.id_venta);
  IF NEW.importe <> v_total THEN
    SET v_msg = LEFT(CONCAT('El importe debe ser igual al total de la venta: ', v_total), 128);
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;
END$$

-- Pago (después de insertar): marca la venta como PAGADA
CREATE TRIGGER trg_pago_ai AFTER INSERT ON pago FOR EACH ROW
BEGIN
  UPDATE venta SET estado_cobro = 'PAGADA' WHERE id_venta = NEW.id_venta;
END$$

DELIMITER ;

/* =====================================================================
   4. VISTAS (lo que consulta el programa)
   ===================================================================== */

CREATE VIEW v_categorias AS
SELECT id_categoria, nombre, activa FROM categoria;

-- Catálogo con existencia actual y alerta de reabastecimiento
CREATE VIEW v_existencias AS
SELECT p.id_producto, p.nombre, p.presentacion, p.marca, p.codigo_barras,
       p.id_categoria, c.nombre AS categoria, p.precio_vigente,
       p.existencia, p.nivel_minimo, p.activo,
       IF(p.existencia <= p.nivel_minimo, 1, 0) AS reabastecer
FROM producto p
JOIN categoria c ON c.id_categoria = p.id_categoria;

CREATE VIEW v_recepciones AS
SELECT r.id_recepcion, r.fecha, r.id_producto, p.nombre, p.presentacion, r.cantidad, r.nota
FROM recepcion r
JOIN producto p ON p.id_producto = r.id_producto;

-- Encabezado de ventas con total y estado de cobro
CREATE VIEW v_ventas AS
SELECT v.id_venta, v.fecha, v.estado, v.estado_cobro,
       fn_total_venta(v.id_venta) AS total,
       pg.fecha AS fecha_pago, pg.metodo
FROM venta v
LEFT JOIN pago pg ON pg.id_venta = v.id_venta;

-- Detalle legible de ventas: productos, presentaciones, cantidades, precios, estado e importes
CREATE VIEW v_detalle_venta AS
SELECT d.id_venta, v.fecha, v.estado, v.estado_cobro,
       d.id_producto, d.nombre_producto, d.presentacion, d.cantidad, d.precio_unitario,
       d.cantidad * d.precio_unitario AS subtotal,
       fn_total_venta(d.id_venta) AS total_venta
FROM detalle_venta d
JOIN venta v ON v.id_venta = d.id_venta;

-- Ingresos cobrados por día (para un periodo: WHERE dia BETWEEN ... AND ...)
CREATE VIEW v_ingresos_por_dia AS
SELECT DATE(fecha) AS dia, COUNT(*) AS ventas_cobradas, SUM(importe) AS ingresos
FROM pago
GROUP BY DATE(fecha);

-- Productos vendidos por día en ventas confirmadas (para un periodo: filtrar y SUM por producto)
CREATE VIEW v_productos_vendidos AS
SELECT DATE(v.fecha) AS dia, d.id_producto, d.nombre_producto, d.presentacion,
       SUM(d.cantidad) AS unidades_vendidas,
       SUM(d.cantidad * d.precio_unitario) AS importe_vendido
FROM detalle_venta d
JOIN venta v ON v.id_venta = d.id_venta
WHERE v.estado = 'CONFIRMADA'
GROUP BY DATE(v.fecha), d.id_producto, d.nombre_producto, d.presentacion;

/* =====================================================================
   5. PROCEDIMIENTOS (todas las altas y modificaciones pasan por aquí)
   ===================================================================== */
DELIMITER $$

/* ---------- Categorías ---------- */
CREATE PROCEDURE sp_alta_categoria(IN p_nombre VARCHAR(60))
BEGIN
  DECLARE EXIT HANDLER FOR 1062
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ya existe una categoría con ese nombre.';
  IF p_nombre IS NULL OR TRIM(p_nombre) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La categoría debe tener nombre.';
  END IF;
  INSERT INTO categoria (nombre) VALUES (TRIM(p_nombre));
  SELECT LAST_INSERT_ID() AS id_categoria;
END$$

-- Modifica nombre y/o estado (p_activa = 0 desactiva, 1 activa)
CREATE PROCEDURE sp_modificar_categoria(IN p_id_categoria INT, IN p_nombre VARCHAR(60), IN p_activa INT)
BEGIN
  DECLARE EXIT HANDLER FOR 1062
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ya existe una categoría con ese nombre.';
  IF NOT EXISTS (SELECT 1 FROM categoria WHERE id_categoria = p_id_categoria) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La categoría no existe.';
  END IF;
  IF p_nombre IS NULL OR TRIM(p_nombre) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La categoría debe tener nombre.';
  END IF;
  IF p_activa IS NULL OR p_activa NOT IN (0,1) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El estado de la categoría debe ser 0 (desactivada) o 1 (activa).';
  END IF;
  UPDATE categoria SET nombre = TRIM(p_nombre), activa = p_activa
   WHERE id_categoria = p_id_categoria;
END$$

/* ---------- Productos ---------- */
CREATE PROCEDURE sp_alta_producto(
  IN p_nombre VARCHAR(100), IN p_presentacion VARCHAR(60),
  IN p_marca VARCHAR(60), IN p_codigo_barras VARCHAR(20),
  IN p_id_categoria INT, IN p_precio DECIMAL(10,2), IN p_nivel_minimo INT)
BEGIN
  DECLARE v_activa INT;
  DECLARE EXIT HANDLER FOR 1062
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Ya existe un producto con ese nombre y presentación, o con ese código de barras.';

  IF p_nombre IS NULL OR TRIM(p_nombre) = '' OR p_presentacion IS NULL OR TRIM(p_presentacion) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto debe tener nombre y presentación.';
  END IF;
  IF p_precio IS NULL OR p_precio < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El precio no puede ser negativo ni vacío.';
  END IF;
  IF p_nivel_minimo IS NULL OR p_nivel_minimo < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nivel mínimo no puede ser negativo ni vacío.';
  END IF;
  SELECT activa INTO v_activa FROM categoria WHERE id_categoria = p_id_categoria;
  IF v_activa IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La categoría indicada no existe.';
  ELSEIF v_activa = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La categoría está desactivada.';
  END IF;

  INSERT INTO producto (nombre, presentacion, marca, codigo_barras, id_categoria, precio_vigente, nivel_minimo)
  VALUES (TRIM(p_nombre), TRIM(p_presentacion), NULLIF(TRIM(p_marca), ''),
          NULLIF(TRIM(p_codigo_barras), ''), p_id_categoria, p_precio, p_nivel_minimo);
  SELECT LAST_INSERT_ID() AS id_producto;
END$$

-- Modifica los datos del producto (no la existencia). p_activo = 0 lo desactiva.
CREATE PROCEDURE sp_modificar_producto(
  IN p_id_producto INT, IN p_nombre VARCHAR(100), IN p_presentacion VARCHAR(60),
  IN p_marca VARCHAR(60), IN p_codigo_barras VARCHAR(20),
  IN p_id_categoria INT, IN p_precio DECIMAL(10,2), IN p_nivel_minimo INT, IN p_activo INT)
BEGIN
  DECLARE v_activa INT;
  DECLARE EXIT HANDLER FOR 1062
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Ya existe un producto con ese nombre y presentación, o con ese código de barras.';

  IF NOT EXISTS (SELECT 1 FROM producto WHERE id_producto = p_id_producto) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto no existe.';
  END IF;
  IF p_nombre IS NULL OR TRIM(p_nombre) = '' OR p_presentacion IS NULL OR TRIM(p_presentacion) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto debe tener nombre y presentación.';
  END IF;
  IF p_precio IS NULL OR p_precio < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El precio no puede ser negativo ni vacío.';
  END IF;
  IF p_nivel_minimo IS NULL OR p_nivel_minimo < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El nivel mínimo no puede ser negativo ni vacío.';
  END IF;
  IF p_activo IS NULL OR p_activo NOT IN (0,1) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El estado del producto debe ser 0 (desactivado) o 1 (activo).';
  END IF;
  SELECT activa INTO v_activa FROM categoria WHERE id_categoria = p_id_categoria;
  IF v_activa IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La categoría indicada no existe.';
  ELSEIF v_activa = 0 AND p_activo = 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede activar un producto en una categoría desactivada.';
  END IF;

  UPDATE producto
     SET nombre = TRIM(p_nombre), presentacion = TRIM(p_presentacion),
         marca = NULLIF(TRIM(p_marca), ''), codigo_barras = NULLIF(TRIM(p_codigo_barras), ''),
         id_categoria = p_id_categoria, precio_vigente = p_precio,
         nivel_minimo = p_nivel_minimo, activo = p_activo
   WHERE id_producto = p_id_producto;
END$$

/* ---------- Recepción de mercancía ---------- */
-- Las validaciones y el aumento de existencia los hacen los triggers de recepcion
CREATE PROCEDURE sp_registrar_recepcion(
  IN p_id_producto INT, IN p_cantidad INT, IN p_nota VARCHAR(200), IN p_fecha DATETIME)
BEGIN
  INSERT INTO recepcion (fecha, id_producto, cantidad, nota)
  VALUES (IFNULL(p_fecha, NOW()), p_id_producto, p_cantidad, NULLIF(TRIM(p_nota), ''));
  SELECT LAST_INSERT_ID() AS id_recepcion;
END$$

/* ---------- Ventas ---------- */
CREATE PROCEDURE sp_crear_venta()
BEGIN
  INSERT INTO venta () VALUES ();
  SELECT LAST_INSERT_ID() AS id_venta;
END$$

-- Agrega un producto a una venta en captura (si ya está, suma la cantidad)
CREATE PROCEDURE sp_agregar_producto_venta(IN p_id_venta INT, IN p_id_producto INT, IN p_cantidad INT)
BEGIN
  DECLARE v_activo INT;
  IF p_cantidad IS NULL OR p_cantidad <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La cantidad debe ser mayor que cero.';
  END IF;
  SELECT activo INTO v_activo FROM producto WHERE id_producto = p_id_producto;
  IF v_activo IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto no existe en el catálogo.';
  ELSEIF v_activo = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El producto está desactivado y no puede venderse.';
  END IF;

  IF EXISTS (SELECT 1 FROM detalle_venta
              WHERE id_venta = p_id_venta AND id_producto = p_id_producto) THEN
    UPDATE detalle_venta SET cantidad = cantidad + p_cantidad
     WHERE id_venta = p_id_venta AND id_producto = p_id_producto;
  ELSE
    INSERT INTO detalle_venta (id_venta, id_producto, nombre_producto, presentacion, cantidad, precio_unitario)
    SELECT p_id_venta, id_producto, nombre, presentacion, p_cantidad, precio_vigente
      FROM producto WHERE id_producto = p_id_producto;
  END IF;
END$$

-- Corrige la cantidad de un producto en una venta en captura
CREATE PROCEDURE sp_modificar_cantidad_venta(IN p_id_venta INT, IN p_id_producto INT, IN p_cantidad INT)
BEGIN
  IF p_cantidad IS NULL OR p_cantidad <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La cantidad debe ser mayor que cero (para quitar el producto use sp_quitar_producto_venta).';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM detalle_venta
                  WHERE id_venta = p_id_venta AND id_producto = p_id_producto) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ese producto no está en la venta.';
  END IF;
  UPDATE detalle_venta SET cantidad = p_cantidad
   WHERE id_venta = p_id_venta AND id_producto = p_id_producto;
END$$

-- Quita un producto de una venta en captura
CREATE PROCEDURE sp_quitar_producto_venta(IN p_id_venta INT, IN p_id_producto INT)
BEGIN
  IF NOT EXISTS (SELECT 1 FROM detalle_venta
                  WHERE id_venta = p_id_venta AND id_producto = p_id_producto) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ese producto no está en la venta.';
  END IF;
  DELETE FROM detalle_venta WHERE id_venta = p_id_venta AND id_producto = p_id_producto;
END$$

-- Confirma una venta: todo o nada
CREATE PROCEDURE sp_confirmar_venta(IN p_id_venta INT)
BEGIN
  DECLARE v_estado    VARCHAR(20);
  DECLARE v_renglones INT;
  DECLARE v_inactivos INT;
  DECLARE v_faltantes VARCHAR(500);
  DECLARE v_msg       VARCHAR(128);

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;     -- si algo falla, se deshace todo
    RESIGNAL;     -- y el error llega al programa
  END;

  START TRANSACTION;

  SELECT estado INTO v_estado FROM venta WHERE id_venta = p_id_venta FOR UPDATE;
  IF v_estado IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta no existe.';
  ELSEIF v_estado <> 'EN_CAPTURA' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta ya estaba confirmada.';
  END IF;

  -- Cuenta renglones y bloquea los productos para que nadie más venda la misma existencia
  SELECT COUNT(*), IFNULL(SUM(p.activo = 0), 0) INTO v_renglones, v_inactivos
    FROM detalle_venta d JOIN producto p ON p.id_producto = d.id_producto
   WHERE d.id_venta = p_id_venta
   FOR UPDATE;
  IF v_renglones = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede confirmar una venta sin productos.';
  END IF;
  IF v_inactivos > 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La venta incluye productos desactivados; quítelos antes de confirmar.';
  END IF;

  -- Si falta existencia de cualquier producto, no se confirma nada
  SELECT GROUP_CONCAT(CONCAT(d.nombre_producto, ' ', d.presentacion,
                             ' (pide ', d.cantidad, ', hay ', p.existencia, ')') SEPARATOR '; ')
    INTO v_faltantes
    FROM detalle_venta d JOIN producto p ON p.id_producto = d.id_producto
   WHERE d.id_venta = p_id_venta AND p.existencia < d.cantidad;
  IF v_faltantes IS NOT NULL THEN
    SET v_msg = LEFT(CONCAT('Existencia insuficiente: ', v_faltantes), 128);
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_msg;
  END IF;

  -- Se aplica el precio vigente y se congelan nombre, presentación y precio
  UPDATE detalle_venta d JOIN producto p ON p.id_producto = d.id_producto
     SET d.nombre_producto = p.nombre,
         d.presentacion    = p.presentacion,
         d.precio_unitario = p.precio_vigente
   WHERE d.id_venta = p_id_venta;

  -- Se descuenta el inventario
  UPDATE producto p JOIN detalle_venta d ON d.id_producto = p.id_producto
     SET p.existencia = p.existencia - d.cantidad
   WHERE d.id_venta = p_id_venta;

  UPDATE venta SET estado = 'CONFIRMADA' WHERE id_venta = p_id_venta;

  COMMIT;
  SELECT * FROM v_ventas WHERE id_venta = p_id_venta;
END$$

/* ---------- Pagos ---------- */
-- Las validaciones (venta confirmada, sin pago previo, importe = total) y el cambio
-- de estado_cobro los hacen los triggers de pago
CREATE PROCEDURE sp_registrar_pago(IN p_id_venta INT, IN p_importe DECIMAL(12,2), IN p_metodo VARCHAR(20))
BEGIN
  IF p_importe IS NULL OR p_importe < 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El importe del pago no puede ser negativo ni vacío.';
  END IF;
  IF p_metodo IS NULL OR UPPER(TRIM(p_metodo)) NOT IN ('EFECTIVO','TARJETA','TRANSFERENCIA') THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Método de pago inválido: use EFECTIVO, TARJETA o TRANSFERENCIA.';
  END IF;
  INSERT INTO pago (id_venta, importe, metodo)
  VALUES (p_id_venta, p_importe, UPPER(TRIM(p_metodo)));
  SELECT * FROM v_ventas WHERE id_venta = p_id_venta;
END$$

DELIMITER ;

/* =====================================================================
   6. DATOS DE EJEMPLO (cargados por el administrador)
   ===================================================================== */
INSERT INTO categoria (nombre) VALUES ('Bebidas'), ('Botanas'), ('Despensa');

INSERT INTO producto (nombre, presentacion, marca, codigo_barras, id_categoria, precio_vigente, nivel_minimo) VALUES
 ('Refresco de cola', '600 ml', 'Cola Rica', '7501000000011', 1, 18.00, 12),
 ('Agua natural',     '1 L',    NULL,        NULL,            1, 12.00, 20),
 ('Papas fritas',     '45 g',   'Crujix',    '7501000000035', 2, 17.00, 10),
 ('Arroz',            '1 kg',   'Granito',   '7501000000042', 3, 28.00, 6),
 ('Frijol negro',     '900 g',  NULL,        NULL,            3, 35.00, 6);

-- Las recepciones aumentan la existencia mediante trigger
INSERT INTO recepcion (id_producto, cantidad, nota) VALUES
 (1, 48, 'Entrega inicial'), (2, 60, 'Entrega inicial'), (3, 30, 'Entrega inicial'),
 (4, 20, 'Entrega inicial'), (5, 5,  'Entrega inicial (queda bajo el mínimo)');

-- Venta 1: confirmada y pagada (3*18 + 2*17 = 88)
INSERT INTO venta () VALUES ();
SET @v1 = LAST_INSERT_ID();
CALL sp_agregar_producto_venta(@v1, 1, 3);
CALL sp_agregar_producto_venta(@v1, 3, 2);
CALL sp_confirmar_venta(@v1);
INSERT INTO pago (id_venta, importe, metodo) VALUES (@v1, 88.00, 'EFECTIVO');

-- Venta 2: confirmada, pendiente de cobro (2*28 + 4*12 = 104)
INSERT INTO venta () VALUES ();
SET @v2 = LAST_INSERT_ID();
CALL sp_agregar_producto_venta(@v2, 4, 2);
CALL sp_agregar_producto_venta(@v2, 2, 4);
CALL sp_confirmar_venta(@v2);

-- Venta 3: en captura (Frijol x1 = 35)
INSERT INTO venta () VALUES ();
SET @v3 = LAST_INSERT_ID();
CALL sp_agregar_producto_venta(@v3, 5, 1);
