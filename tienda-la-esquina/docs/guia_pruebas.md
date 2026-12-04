# Guía para ejecutar la matriz de pruebas (P01–P22)

## Antes de empezar

1. **Parte de una base limpia:** ejecuta de nuevo `01_tienda_la_esquina.sql` y `03_usuario_app.sql` (con tu contraseña local).
2. **No ejecutes `02_pruebas_tienda_la_esquina.sql`**: modifica datos y los números esperados de esta guía dejarían de coincidir.
3. **Haz las pruebas en orden.** Cada una deja datos que usa la siguiente. Los números de esta guía suponen una base recién creada.
4. Necesitas **dos conexiones en Workbench**: una como `root` (para verificar datos) y otra como `app_tienda`.
5. Las capturas **no deben mostrar contraseñas** (ni el `.env`).
6. El programa valida los datos antes de llamar a la base (por ejemplo, no deja escribir cantidad 0). Para demostrar que **la base también rechaza** esos casos, en esas pruebas se agrega una verificación en Workbench.

### Datos iniciales (después de ejecutar 01)

| ID | Producto | Precio | Existencia | Mínimo |
|---|---|---|---|---|
| 1 | Refresco de cola 600 ml | 18.00 | 45 | 12 |
| 2 | Agua natural 1 L | 12.00 | 56 | 20 |
| 3 | Papas fritas 45 g | 17.00 | 28 | 10 |
| 4 | Arroz 1 kg | 28.00 | 18 | 6 |
| 5 | Frijol negro 900 g | 35.00 | 5 | 6 |

Categorías: 1 Bebidas, 2 Botanas, 3 Despensa.
Ventas: #1 confirmada y pagada (88.00), #2 confirmada y pendiente (104.00), #3 en captura (35.00).

### Mapa de menús del programa

- **Principal:** 1 Categorías y productos · 2 Recepción · 3 Existencias · 4 Ventas · 5 Pagos · 6 Informes
- **1 Catálogo:** 1 Listar categorías · 2 Alta categoría · 3 Modificar categoría · 4 Listar/buscar productos · 5 Alta producto · 6 Modificar producto · 7 Desactivar · 8 Activar
- **2 Recepción:** 1 Registrar · 2 Historial
- **3 Existencias:** 1 Ver · 2 Buscar · 3 Reabastecimiento
- **4 Ventas:** 1 Nueva · 2 Continuar · 3 Consultar detalle · 4 Buscar. Dentro de una venta: 1 Agregar · 2 Cambiar cantidad · 3 Quitar · 4 Confirmar · 0 Salir
- **5 Pagos:** 1 Registrar pago · 2 Pendientes
- **6 Informes:** 1 Ventas del día · 2 Ingresos · 3 Más vendidos · 4 Total de una venta · 5 Existencias · 6 Reabastecimiento · 7 Pendientes

---

## P01 – Conexión con el usuario de aplicación
**Pasos:** ejecuta `python tienda.py`.
**Esperado:** muestra `Conectado como: app_tienda@localhost` y el menú principal.
**Evidencia:** captura de la consola (sin contraseña).

## P02 – Permisos limitados (obligatoria)
**Pasos:** en Workbench, abre una conexión nueva como `app_tienda` y ejecuta:
```sql
SHOW GRANTS FOR CURRENT_USER();      -- 9 filas: USAGE, 7 SELECT sobre vistas v_*, EXECUTE
USE tienda_la_esquina;
SELECT * FROM v_ventas;              -- funciona
SELECT * FROM producto;              -- command denied
DROP TABLE venta;                    -- command denied
CREATE USER 'x'@'localhost';         -- denegado (acción administrativa)
SHOW DATABASES;                      -- sólo information_schema y tienda_la_esquina
USE mysql;                           -- Access denied (otra base)
```
Además, en `.env` pon temporalmente `DB_USER=root` y ejecuta el programa. **Esperado:** se niega a conectarse como root. Restaura el `.env`.
**Evidencia:** capturas de cada resultado (funciona / denegado).

## P03 – Categoría
**Pasos:** `1 → 2` alta de categoría "Limpieza". Luego `1 → 1` para listar. Intenta crear "Limpieza" otra vez.
**Esperado:** aparece una sola vez (ID 4). El duplicado se rechaza: *"Ya existe una categoría con ese nombre."*
**Evidencia:** captura de la lista y del rechazo.

## P04 – Producto y cambio de precio
**Pasos:** `1 → 5`: nombre Cloro, presentación 1 L, marca Limpiex, código vacío, categoría 4, precio 22, nivel mínimo 5. Luego `1 → 6`, ID 6, cambia el precio a 24 (Enter en lo demás). Busca con `1 → 4` el texto "cloro".
**Esperado:** una sola fila, precio 24.00, existencia 0.
**Evidencia:** captura de la búsqueda.

## P05 – Datos inválidos en producto
**Pasos en el programa:** `1 → 5`: deja el nombre vacío; luego precio -5; luego crea "Arroz / 1 kg" (ya existe).
**Esperado:** el programa pide el nombre otra vez ("Este dato es obligatorio"), rechaza el precio negativo, y el duplicado lo rechaza la base: *"Ya existe un producto con ese nombre y presentación..."*.
**En Workbench (como `app_tienda`)**, para demostrar la regla en la base:
```sql
CALL sp_alta_producto('', '1 pza', NULL, NULL, 1, 10, 0);       -- debe tener nombre y presentación
CALL sp_alta_producto('Prueba', '1 pza', NULL, NULL, 1, -1, 0); -- precio negativo
```
**Verifica:** `SELECT COUNT(*) FROM v_existencias;` sigue en 6 productos.

## P06 – Recepción válida (trigger) (obligatoria)
**Pasos:** `3 → 1`: anota la existencia del Frijol (5). Luego `2 → 1`: producto 5, cantidad 10, nota "Prueba P06". Después `2 → 2` (historial).
**Esperado:** el programa muestra existencia 15 (5 + 10). El historial incluye la recepción.
**Evidencia:** captura antes y después, y del historial.

## P07 – Recepción inválida (obligatoria)
**Pasos:** `1 → 7`: desactiva Papas fritas (ID 3). Luego `2 → 1`: producto 3, cantidad 5. Intenta también cantidad 0 en otro producto.
**Esperado:** Papas: *"El producto está desactivado; no se puede recibir mercancía."* La cantidad 0 la rechaza el programa. En Workbench:
```sql
CALL sp_registrar_recepcion(1, 0, NULL, NULL);    -- La cantidad recibida debe ser mayor que cero
CALL sp_registrar_recepcion(1, -5, NULL, NULL);   -- idem
```
**Verifica:** `3 → 1`: Papas sigue en 28 y Cola en 45. **Deja Papas desactivada** (se usa en P13 y P19).

## P08 – Existencias tras las recepciones (obligatoria)
**Pasos:** `3 → 1`.
**Esperado:** Cola 45, Agua 56, Arroz 18, Frijol 15 y Cloro 0 (Papas ya no aparece porque está desactivada). Coincide con: existencia inicial + recepciones − ventas confirmadas.
**Evidencia:** captura y tu cálculo manual.

## P09 – Venta con dos productos (obligatoria)
**Pasos:** `4 → 1` (anota el número de venta; debe ser la **#4**). Agrega Cola ×2 y Arroz ×1. Sin confirmar, sal con `0` y revisa `3 → 1`.
**Esperado:** el detalle muestra Cola 18.00 × 2 = 36.00, Arroz 28.00 × 1 = 28.00, total **64.00**, estado EN_CAPTURA. Las existencias siguen en Cola 45 y Arroz 18.
**Evidencia:** captura del detalle y de las existencias sin cambio.

## P10 – Confirmar venta con inventario suficiente (obligatoria)
**Pasos:** `4 → 2`, venta 4, opción `4` (confirmar), responde `s`. Responde `n` a "¿Registrar el pago ahora?". Luego `3 → 1`.
**Esperado:** venta CONFIRMADA; Cola **43** y Arroz **17**.
**Evidencia:** captura antes y después.

## P11 – Existencia insuficiente (obligatoria)
**Pasos:** `4 → 1` (será la #5). Agrega Cola ×1 y Frijol ×99. Intenta confirmar. Luego revisa `3 → 1` y el detalle de la venta 5.
**Esperado:** *"Existencia insuficiente: Frijol negro 900 g (pide 99, hay 15)"*. Cola sigue en 43 y Frijol en 15 (nada descontado a medias). La venta 5 sigue EN_CAPTURA.
**Evidencia:** captura del mensaje y de las existencias.

## P12 – Precio histórico (obligatoria)
**Pasos:** `1 → 6`, producto 1: cambia el precio a 25. Revisa `1 → 4` (cola) y el detalle de la venta 4 (`4 → 3`). Después restaura el precio a 18.
**Esperado:** el catálogo muestra 25.00; la venta 4 sigue con 18.00 por unidad y total 64.00.
**Evidencia:** captura de ambas pantallas.

## P13 – Operaciones inválidas en ventas (obligatoria)
**Pasos:**
- `4 → 2`, venta 5, opción `1`: agrega el producto 3 (Papas, desactivada).
- Cantidad 0 en el programa (lo rechaza antes de llamar a la base).
- `4 → 1` (será la #6) y confirma sin agregar nada.

**Esperado:** *"El producto está desactivado y no puede venderse."* y *"No se puede confirmar una venta sin productos."* Inventario sin cambios. En Workbench (como `app_tienda`):
```sql
CALL sp_agregar_producto_venta(5, 1, 0);   -- La cantidad debe ser mayor que cero
```
**Verifica:** `3 → 1` igual que antes (Cola 43, Arroz 17, Frijol 15).

## P14 – Consultas mediante vistas (obligatoria)
**Pasos:** `4 → 3` con la venta 4, y `3 → 1`. En Workbench como `app_tienda`: `SELECT * FROM v_detalle_venta WHERE id_venta = 4;`
**Esperado:** productos, presentaciones, cantidades, precios, estado, total y existencias correctos.
**Evidencia:** capturas, y señala en `tienda.py` las funciones `mostrar_detalle` y `ver_existencias`, que consultan `v_ventas`, `v_detalle_venta` y `v_existencias`.

## P15 – Pago exacto (trigger) (obligatoria)
**Pasos:** `5 → 1`, venta 4, Enter para aceptar el total (64.00), método 1. Luego `4 → 3` con la venta 4 y `5 → 2`.
**Esperado:** *"Pago registrado. La venta quedó PAGADA."* El detalle muestra Cobro: PAGADA y la venta 4 ya no aparece en pendientes. En Workbench como root: `SELECT * FROM pago WHERE id_venta = 4;` devuelve **una** fila.
**Evidencia:** capturas.

## P16 – Pagos inválidos (obligatoria)
**Pasos:** `5 → 1`: (a) venta 99999; (b) venta 2 con importe 50; (c) venta 1 (ya pagada). En Workbench como `app_tienda`:
```sql
CALL sp_registrar_pago(99999, 10, 'EFECTIVO');  -- No se puede pagar una venta que no existe
CALL sp_registrar_pago(2, 50, 'TARJETA');       -- El importe debe ser igual al total: 104.00
CALL sp_registrar_pago(1, 88, 'EFECTIVO');      -- La venta ya tiene un pago registrado
```
**Esperado:** los tres casos se rechazan. **No pagues la venta 2 todavía.**
**Verifica (root):** `SELECT COUNT(*) FROM pago WHERE id_venta = 1;` → 1, y `SELECT * FROM v_ventas WHERE id_venta = 2;` → PENDIENTE.

## P17 – Funciones con cálculo manual (obligatoria)
**Cálculo manual:** venta 1 = 3×18 + 2×17 = **88**; venta 2 = 2×28 + 4×12 = **104**; venta 4 = 2×18 + 1×28 = **64**; ingresos de hoy = 88 + 64 = **152**.
**Pasos:** programa: `6 → 4` (ventas 1, 2 y 4) y `6 → 2` (hoy, y otro periodo sin pagos, como 2020-01-01 a 2020-01-31). Como `app_tienda`:
```sql
SELECT fn_total_venta(1), fn_total_venta(2), fn_total_venta(4);   -- 88.00, 104.00, 64.00
SELECT fn_ingresos(CURDATE(), CURDATE());                          -- 152.00
SELECT fn_ingresos('2020-01-01', '2020-01-31');                    -- 0.00
```
**Evidencia:** capturas junto a tu cálculo.

## P18 – Informes desde el menú (obligatoria)
**Pasos:** `6 → 1` (hoy), `6 → 2` (hoy), `6 → 3` (hoy), `6 → 6`.
**Esperado:**
- Ventas del día: confirmadas 3 (ventas 1, 2 y 4), total vendido **256.00**.
- Ingresos: hoy, 2 ventas cobradas, **152.00**.
- Más vendidos: Cola 5, Agua 4, Arroz 3, Papas 2.
- Reabastecimiento: solo **Cloro** (existencia 0 ≤ mínimo 5); Papas no aparece porque está desactivada.

**Evidencia:** captura de cada informe.

## P19 – Desactivar con historial
**Pasos:** Papas ya está desactivada (P07). Verifica: `1 → 4` buscando "papas" (activo = No), `2 → 2` (su recepción inicial sigue), `4 → 3` con la venta 1 (sigue mostrando Papas) y `6 → 3` (Papas aparece en más vendidos). Luego reactívala con `1 → 8`.
**Esperado:** deja de ofrecerse (P07 y P13 lo comprobaron) pero su historial sigue consultable.
**Opcional (categoría):** `1 → 3`, desactiva Despensa (ID 3) y trata de crear un producto en ella: *"La categoría está desactivada."* Después reactívala. Los productos ya existentes de la categoría siguen activos (decisión de diseño).
**Evidencia:** capturas.

## P20 – Error durante la confirmación
Se simula un fallo real en la base para comprobar que se deshace todo. **Como root:**
```sql
ALTER TABLE producto ADD CONSTRAINT ck_prueba_p20 CHECK (existencia <> 16);
```
**En el programa:** `4 → 1` (será la #7), agrega Cola ×1 y Arroz ×1, e intenta confirmar (Arroz quedaría en 16).
**Esperado:** el programa muestra un error de base de datos (no informa éxito). Verifica: venta 7 sigue EN_CAPTURA, Cola 43 y Arroz 17.
**Limpieza (root):**
```sql
ALTER TABLE producto DROP CHECK ck_prueba_p20;
```
**Evidencia:** captura del error, de las existencias intactas y del estado de la venta. Además, P11 y P16 también muestran que ningún caso fallido deja datos a medias.

## P21 – Caracteres especiales
**Pasos:** `3 → 2` y `1 → 4` buscando, uno por uno: `'; DROP TABLE producto; --`, `" OR 1=1 --` y `O'Brien`. Luego `2 → 1` para el producto 2, cantidad 1, con la nota `x'); DROP TABLE recepcion; --`.
**Esperado:** las búsquedas devuelven "(sin resultados)" sin error; la nota se guarda como texto literal; las tablas siguen existiendo (`3 → 1` y `2 → 2` funcionan). La existencia del Agua pasa de 56 a 57.
**Evidencia:** captura de las búsquedas y del historial con la nota. Para explicarlo, señala que `tienda.py` solo usa parámetros `%s`.

## P22 – Persistencia
**Pasos:** sal con `0` (Salir), cierra la consola, vuelve a ejecutar `python tienda.py` y consulta: `1 → 4` (Cloro con 24.00), `2 → 2` (recepciones), `4 → 4` (ventas de hoy) y `6 → 2` (ingresos).
**Esperado:** todos los datos creados en las pruebas siguen ahí.
**Evidencia:** capturas.

---

## Cómo documentar cada prueba

Para cada ID anota: **resultado obtenido** (qué mostró realmente), **evidencia** (nombre de la captura) y **estado** (Aprobada / No aprobada). Si una prueba no sale como se esperaba, no la maquilles: escribe qué pasó y una propuesta de corrección, y avísame para corregir el código.

**Obligatorias para aprobar:** P01, P02 y P06 a P18.
