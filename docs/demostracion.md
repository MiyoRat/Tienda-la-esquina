# Guion de demostración – flujo completo

Muestra el flujo que pide el proyecto: revisar el catálogo, registrar mercancía recibida, consultar existencias, crear y confirmar una venta con varios productos, registrar el pago y consultar los ingresos.

## Preparación (antes de presentar)

1. Con la cuenta administradora, ejecuta de nuevo `sql/01_tienda_la_esquina.sql` y `sql/03_usuario_app.sql` (con tu contraseña local) para partir de datos conocidos. **No ejecutes** `sql/02_pruebas_tienda_la_esquina.sql`.
2. Verifica que `.env` tenga la configuración local (sin subirlo a GitHub).
3. Abre una terminal en la carpeta del proyecto y ten listo Workbench con una conexión como `app_tienda` para mostrar los permisos si te lo piden.

Valores esperados partiendo de la base recién creada: Cola 45, Agua 56, Papas 28, Arroz 18 y Frijol 5 unidades; ventas 1 (pagada, 88.00), 2 (pendiente, 104.00) y 3 (en captura).

## Pasos

| # | Qué hacer en el programa | Qué mostrar / explicar |
|---|---|---|
| 0 | `python tienda.py` | Se conecta como `app_tienda@localhost` (no root) y muestra el menú principal. La cuenta sólo lee vistas y ejecuta procedimientos. |
| 1 | `1` → `1` (categorías) y `1` → `4` (Enter para ver todos) | Catálogo: 5 productos con categoría, precio y existencia. |
| 2 | `3` → `3` (productos por reabastecer) | Aparece **Frijol negro** (existencia 5, mínimo 6). |
| 3 | `2` → `1`: producto **5**, cantidad **10**, nota "Entrega proveedor", fecha Enter | Recepción registrada; el **trigger** sube la existencia de Frijol de 5 a **15**. |
| 4 | `2` → `2` (historial) y `3` → `1` (existencias) | La recepción aparece en el historial y las existencias están actualizadas. Frijol ya no requiere reabastecimiento. |
| 5 | `4` → `1` (nueva venta; será la #4). Agregar (`1`): Cola ×2, Agua ×3, Frijol ×1 | Detalle con precios aplicados: 36.00 + 36.00 + 35.00 = **107.00**. Todavía no se descuenta inventario (`3` → `1` lo confirma). |
| 6 | Opción `2` (cambiar cantidad): Agua a ×4 y luego otra vez a ×3 (opcional) | Se puede corregir una venta mientras está en captura. |
| 7 | Opción `4` (confirmar), responder `s` | Venta CONFIRMADA. Las existencias bajan: Cola 43, Agua 53, Frijol 14. Se aplica el precio vigente y el detalle queda bloqueado. |
| 8 | Responder `s` a "¿Registrar el pago ahora?", Enter para aceptar 107.00, método `1` (efectivo) | El **trigger** marca la venta como **PAGADA**. |
| 9 | `4` → `3` (venta 4) | Detalle completo: productos, cantidades, precios, total 107.00, Cobro: PAGADA, fecha y método de pago. |
| 10 | `6` → `2` (ingresos de hoy) | Ingresos del día. Si la base se creó hoy: 2 ventas cobradas, **195.00** (88.00 de la venta 1 + 107.00). Si se creó otro día, sólo 107.00. |
| 11 | `6` → `3` (más vendidos) y `6` → `4` (total de la venta 4) | Productos más vendidos del periodo y el total calculado por `fn_total_venta` (107.00). |

## Demostraciones opcionales (para mostrar las reglas)

- **Existencia insuficiente:** nueva venta con Frijol ×99 → al confirmar muestra "Existencia insuficiente: ..." y no descuenta nada.
- **Pago inválido:** intentar pagar la venta 2 con un importe distinto de 104.00 → se rechaza con el total correcto; venta ya pagada → no permite un segundo pago.
- **Precio histórico:** cambiar el precio de un producto vendido (`1` → `6`) y consultar la venta 4: conserva el precio original.
- **Seguridad:** en Workbench, conectado como `app_tienda`, `SELECT * FROM producto;` da *command denied* y `SELECT * FROM v_existencias;` funciona.

## Cierre

Sal con `0`, vuelve a ejecutar `python tienda.py` y consulta la venta 4 para mostrar que **los datos persisten**.
