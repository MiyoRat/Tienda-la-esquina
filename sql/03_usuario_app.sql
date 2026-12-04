/* =====================================================================
   USUARIO DE LA APLICACIÓN - Tienda La Esquina
   Ejecutar con una cuenta administradora DESPUÉS de 01_tienda_la_esquina.sql

   ANTES DE EJECUTAR: reemplaza CAMBIAR_ESTA_CONTRASENA por una
   contraseña propia, SOLO en tu copia local. No subas la contraseña
   real a GitHub. El programa debe leerla de una variable de entorno
   o de un archivo local excluido del repositorio (.gitignore).

   QUÉ PUEDE HACER esta cuenta:
     - Leer (SELECT) únicamente las vistas del proyecto.
     - Ejecutar los procedimientos y funciones de tienda_la_esquina.
   QUÉ NO PUEDE HACER:
     - Acceder directamente a las tablas (ni SELECT, INSERT, UPDATE ni DELETE).
     - Crear, modificar o borrar objetos (CREATE, ALTER, DROP).
     - Ver otras bases de datos ni administrar el servidor.
     - Otorgar permisos a otras cuentas.
   Así, todas las reglas de negocio se aplican siempre, porque el único
   camino para escribir datos son los procedimientos.
   ===================================================================== */

DROP USER IF EXISTS 'app_tienda'@'localhost';
CREATE USER 'app_tienda'@'localhost' IDENTIFIED BY 'CAMBIAR_ESTA_CONTRASENA';

-- Lectura: sólo vistas
GRANT SELECT ON tienda_la_esquina.v_categorias        TO 'app_tienda'@'localhost';
GRANT SELECT ON tienda_la_esquina.v_existencias       TO 'app_tienda'@'localhost';
GRANT SELECT ON tienda_la_esquina.v_recepciones       TO 'app_tienda'@'localhost';
GRANT SELECT ON tienda_la_esquina.v_ventas            TO 'app_tienda'@'localhost';
GRANT SELECT ON tienda_la_esquina.v_detalle_venta     TO 'app_tienda'@'localhost';
GRANT SELECT ON tienda_la_esquina.v_ingresos_por_dia  TO 'app_tienda'@'localhost';
GRANT SELECT ON tienda_la_esquina.v_productos_vendidos TO 'app_tienda'@'localhost';

-- Escritura: sólo ejecutar procedimientos y funciones de esta base
GRANT EXECUTE ON tienda_la_esquina.* TO 'app_tienda'@'localhost';

SHOW GRANTS FOR 'app_tienda'@'localhost';

/* ---------------------------------------------------------------------
   EVIDENCIA (conectarse como app_tienda y ejecutar cada línea):

   -- Debe FUNCIONAR:
   USE tienda_la_esquina;
   SELECT * FROM v_ventas;
   SELECT fn_ingresos(CURDATE(), CURDATE());
   CALL sp_crear_venta();

   -- Debe FALLAR (command denied):
   SELECT * FROM producto;                      -- sin acceso a tablas
   UPDATE producto SET precio_vigente = 1;      -- sin UPDATE
   DELETE FROM pago;                            -- sin DELETE
   DROP TABLE venta;                            -- sin DROP
   SHOW DATABASES;                              -- sólo verá tienda_la_esquina
   SELECT * FROM mysql.user;                    -- sin acceso a otras bases
   --------------------------------------------------------------------- */
