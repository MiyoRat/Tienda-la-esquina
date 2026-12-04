# Matriz de pruebas – Tienda La Esquina

**Alumno:** Ramiro Cortez Zambrano 
Cómo llenarla: ejecuta cada prueba siguiendo `guia_pruebas.md`, escribe en la cuarta columna lo que **realmente** ocurrió y el nombre de la captura que lo demuestra (carpeta `evidencias/`, sin contraseñas), y marca el estado. Si una prueba no se aprueba, explica el motivo y propón la corrección. Las pruebas **P01–P02 y P06–P18 son obligatorias** y deben aprobarse.

Los datos de referencia (existencias, precios y números de venta) parten de la base recién creada con `sql/01_tienda_la_esquina.sql`. Los IDs que genera MySQL pueden tener huecos; anota el que muestre el programa.

| ID | Escenario y pasos | Resultado esperado | Resultado obtenido / evidencia | Estado |
|---|---|---|---|---|
| P01 | Iniciar el programa con la configuración de base de datos entregada (`python tienda.py`). | Conecta con el usuario de aplicación (`Conectado como: app_tienda@localhost`) y muestra el menú inicial. | _(completar)_ · `evidencias/P01.png` | ☐ Aprobada ☐ No aprobada |
| P02 | Con una conexión como `app_tienda`: `SHOW GRANTS`, `SELECT` a una vista, `SELECT * FROM producto`, `DROP TABLE`, `CREATE USER`, `SHOW DATABASES`, `USE mysql`. Además, probar el programa con `DB_USER=root`. | El acceso a las vistas funciona; leer tablas, acciones administrativas y otras bases son denegados. Los permisos son 1 `USAGE`, 7 `SELECT` sobre vistas y 1 `EXECUTE`. El programa se niega a conectar como root. | _(completar)_ · `evidencias/P02.png` | ☐ Aprobada ☐ No aprobada |
| P03 | Registrar la categoría "Limpieza" y consultarla; intentar registrarla otra vez. | Se guarda una sola vez (ID 4) y aparece en el listado. El duplicado se rechaza con mensaje claro. | _(completar)_ · `evidencias/P03.png` | ☐ Aprobada ☐ No aprobada |
| P04 | Registrar el producto Cloro, 1 L, precio 22; después modificar su precio a 24 y buscarlo. | Se guarda y el catálogo muestra una sola fila con precio 24.00 y existencia 0. | _(completar)_ · `evidencias/P04.png` | ☐ Aprobada ☐ No aprobada |
| P05 | Intentar guardar un producto sin nombre, con precio negativo y duplicado (Arroz / 1 kg); repetir las dos primeras con `CALL sp_alta_producto` en Workbench. | Todas se rechazan con un mensaje comprensible y no se guarda información inválida (el conteo de productos no cambia). | _(completar)_ · `evidencias/P05.png` | ☐ Aprobada ☐ No aprobada |
| P06 | Registrar una recepción de 10 unidades de Frijol negro (existencia inicial 5). | La recepción queda en el historial y el trigger aumenta la existencia exactamente en 10 (5 → 15). | _(completar)_ · `evidencias/P06.png` | ☐ Aprobada ☐ No aprobada |
| P07 | Desactivar Papas fritas e intentar una recepción; probar cantidad 0 y negativa (`CALL sp_registrar_recepcion`). | Todas se rechazan con mensaje claro y las existencias no cambian (Papas 28, Cola 45). | _(completar)_ · `evidencias/P07.png` | ☐ Aprobada ☐ No aprobada |
| P08 | Consultar las existencias después de las recepciones. | La vista muestra: Cola 45, Agua 56, Arroz 18, Frijol 15, Cloro 0 (Papas desactivada), coincidiendo con recibido − vendido. | _(completar)_ · `evidencias/P08.png` | ☐ Aprobada ☐ No aprobada |
| P09 | Crear una venta con Cola ×2 y Arroz ×1 y consultarla sin confirmar. | Guarda productos, cantidades y precios (36.00 + 28.00 = 64.00), estado EN_CAPTURA, y no descuenta existencias todavía. | _(completar)_ · `evidencias/P09.png` | ☐ Aprobada ☐ No aprobada |
| P10 | Confirmar esa venta. | Queda CONFIRMADA y las existencias bajan: Cola 45 → 43, Arroz 18 → 17. | _(completar)_ · `evidencias/P10.png` | ☐ Aprobada ☐ No aprobada |
| P11 | Crear una venta con Cola ×1 y Frijol ×99 e intentar confirmarla. | No se confirma; el programa indica "Existencia insuficiente: Frijol negro..."; Cola y Frijol no se descuentan; la venta sigue EN_CAPTURA. | _(completar)_ · `evidencias/P11.png` | ☐ Aprobada ☐ No aprobada |
| P12 | Cambiar el precio de la Cola a 25 después de confirmar la venta anterior; consultar el catálogo y esa venta; restaurar el precio a 18. | El catálogo muestra 25.00; la venta confirmada conserva 18.00 por unidad y su total de 64.00. | _(completar)_ · `evidencias/P12.png` | ☐ Aprobada ☐ No aprobada |
| P13 | Agregar a una venta un producto desactivado; cantidad 0 (`CALL sp_agregar_producto_venta`); confirmar una venta sin productos. | Cada caso se rechaza con mensaje claro y el inventario no cambia. | _(completar)_ · `evidencias/P13.png` | ☐ Aprobada ☐ No aprobada |
| P14 | Consultar desde el programa el detalle de una venta y las existencias; verificar con las vistas en Workbench. | Los datos salen de `v_ventas`, `v_detalle_venta` y `v_existencias` y muestran productos, cantidades, precios, estado, total y existencias correctos. | _(completar)_ · `evidencias/P14.png` | ☐ Aprobada ☐ No aprobada |
| P15 | Registrar el pago exacto (64.00, efectivo) de la venta confirmada. | Se guarda un solo pago y el trigger marca la venta como PAGADA; ya no aparece en pendientes. | _(completar)_ · `evidencias/P15.png` | ☐ Aprobada ☐ No aprobada |
| P16 | Pagar una venta inexistente (99999), pagar la venta 2 con 50 en lugar de 104, y registrar un segundo pago a la venta 1. | Los tres casos se rechazan; no hay pagos duplicados y la venta 2 sigue PENDIENTE. | _(completar)_ · `evidencias/P16.png` | ☐ Aprobada ☐ No aprobada |
| P17 | Comparar con cálculos manuales: `fn_total_venta(1)`, `(2)`, `(4)` y `fn_ingresos` de hoy y de un periodo sin pagos. | 88.00, 104.00 y 64.00; ingresos de hoy 152.00 (88 + 64); periodo sin pagos 0.00. | _(completar)_ · `evidencias/P17.png` | ☐ Aprobada ☐ No aprobada |
| P18 | Consultar desde el menú: ventas del día, ingresos, más vendidos y reabastecimiento. | Ventas confirmadas 3 por 256.00; ingresos 2 ventas cobradas por 152.00; más vendidos Cola 5, Agua 4, Arroz 3, Papas 2; reabastecimiento: Cloro. | _(completar)_ · `evidencias/P18.png` | ☐ Aprobada ☐ No aprobada |
| P19 | Con Papas (tiene recepciones y ventas) desactivada: consultar su historial. Opcional: desactivar la categoría Despensa. | Deja de ofrecerse en operaciones nuevas, pero su historial de recepciones y ventas sigue consultable. | _(completar)_ · `evidencias/P19.png` | ☐ Aprobada ☐ No aprobada |
| P20 | Agregar temporalmente `CHECK (existencia <> 16)` y confirmar una venta que deje el Arroz en 16; después quitar la restricción. | La confirmación falla, el programa informa el error, la venta sigue EN_CAPTURA y no hay descuentos parciales (Cola 43, Arroz 17). | _(completar)_ · `evidencias/P20.png` | ☐ Aprobada ☐ No aprobada |
| P21 | Buscar `'; DROP TABLE producto; --`, `" OR 1=1 --` y `O'Brien`; guardar la nota `x'); DROP TABLE recepcion; --` en una recepción. | Las búsquedas no alteran la consulta ni dan error; la nota se guarda como texto; las tablas siguen intactas. | _(completar)_ · `evidencias/P21.png` | ☐ Aprobada ☐ No aprobada |
| P22 | Salir del programa y volver a iniciarlo; consultar productos, recepciones, ventas e ingresos. | Todos los datos creados en las pruebas persisten. | _(completar)_ · `evidencias/P22.png` | ☐ Aprobada ☐ No aprobada |

## Resumen

| Obligatorias (P01–P02, P06–P18) | Aprobadas | No aprobadas | Otras (P03–P05, P19–P22) | Aprobadas | No aprobadas |
|---|---|---|---|---|---|
| 15 | _(n)_ | _(n)_ | 7 | _(n)_ | _(n)_ |

## Pruebas no aprobadas (si las hay)

| ID | Qué ocurrió | Causa | Propuesta de corrección |
|---|---|---|---|
| _(ID)_ | _(describir)_ | _(causa)_ | _(corrección)_ |

## Notas

- Las pruebas P05, P07, P13 y P16 se repiten en Workbench con `CALL ...` porque el programa valida varios datos **antes** de llamar a la base; así se demuestra que la base de datos también aplica la regla (equivalente de cada caso).
- Los números de venta y de producto de esta matriz suponen una base recién creada. Si tu programa muestra otros IDs, usa los que aparezcan.
