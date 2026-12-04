# matriz_pruebas

## 7. Matriz de pruebas obligatoria

| ID | Escenario y pasos | Resultado esperado | Resultado obtenido / evidencia | Estado |
| --- | --- | --- | --- | --- |
| P01 | Iniciar el programa con la configuración de base de datos entregada. | El programa conecta usando el usuario de aplicación y muestra el menú inicial. | *Inicio de programa correto*

`evidencias/P01.png` | X Aprobada ☐ No aprobada |
| P02 | Revisar los permisos del usuario de aplicación e intentar conectarse con él a otra base no autorizada o ejecutar una acción administrativa. | El acceso al proyecto funciona; el acceso ajeno o la acción administrativa es denegado. No se usa `root` desde el programa. | Conexión creada para app_tienda y conexión independiente correctamente creadas
`evidencias/P02.1.png`, `evidencias/P02.2.png` | x Aprobada ☐ No aprobada |
| P03 | Registrar una categoría y consultarla. | La categoría se guarda una sola vez y puede localizarse con sus datos. | Creación de catergoria y correcta visualización

`evidencias/P03.png` | x Aprobada ☐ No aprobada |
| P04 | Registrar un producto con nombre, presentación y precio válidos; después modificar su precio. | El producto se guarda y el catálogo muestra el precio actualizado sin duplicar el registro. | No se duplica el producto y precio actualizado

`evidencias/P04.png` | x Aprobada ☐ No aprobada |
| P05 | Intentar guardar un producto sin un dato obligatorio o con precio negativo. | La operación se rechaza con un mensaje comprensible y no se guarda información inválida. | Mensaje de error impreso

`evidencias/P05.png` | x Aprobada ☐ No aprobada |
| P06 | Registrar una recepción válida de un producto disponible. | La recepción queda registrada y el trigger aumenta las existencias exactamente por la cantidad recibida. | Funcionamiento de trigger

`evidencias/P06.png` | x Aprobada ☐ No aprobada |
| P07 | Intentar registrar una recepción con cantidad cero/negativa o para un producto desactivado. | La operación se rechaza y las existencias no cambian. | Mensaje de error y no cambios

`evidencias/P07.png` | x Aprobada ☐ No aprobada |
| P08 | Consultar las existencias después de registrar una o más recepciones. | La vista de existencias muestra la cantidad correcta para cada producto. | Consulta a tabla con existencias actualizadas

`evidencias/P08.png` | x Aprobada ☐ No aprobada |
| P09 | Crear una venta con dos productos disponibles y cantidades positivas. | La venta guarda sus productos, cantidades y precios aplicados; todavía no descuenta existencias hasta confirmarse. | El código se mantiene antes de confirmar las existencias 

`evidencias/P09.png` | x Aprobada ☐ No aprobada |
| P10 | Confirmar una venta cuyas cantidades están cubiertas por el inventario. | La venta se confirma y las existencias de cada producto disminuyen correctamente. | Venta exitosa

`evidencias/P10.png` | x Aprobada ☐ No aprobada |
| P11 | Intentar confirmar una venta con cantidad mayor que la existencia de uno de sus productos. | La venta no se confirma, ningún producto queda descontado parcialmente y el programa informa qué producto no alcanza. | Venta congelada sin confirmar

`evidencias/P11.png` | x Aprobada ☐ No aprobada |
| P12 | Cambiar el precio de un producto después de confirmar una venta anterior. | El catálogo muestra el nuevo precio y la venta anterior conserva el precio y total originalmente acordados. | Modificación de precio en producto y venta almacena precio antiguo 

`evidencias/P12.1.png`, `evidencias/P12.2.png` | x Aprobada ☐ No aprobada |
| P13 | Intentar agregar a una venta un producto desactivado, una cantidad cero/negativa o confirmar una venta sin productos. | La operación inválida se rechaza con un mensaje claro y no cambia el inventario. | Mensaje de error por cantidad inválida

`evidencias/P13.png` | x Aprobada ☐ No aprobada |
| P14 | Consultar desde el programa el detalle de una venta y las existencias. | Los datos se obtienen mediante las vistas correspondientes y presentan productos, cantidades, precios, estado, total y existencias correctamente. | Consulta correctamente realizada y existencias actualizadas

`evidencias/P14.1.png`. `evidencias/P14.2.png` | x Aprobada ☐ No aprobada |
| P15 | Registrar el pago exacto de una venta confirmada. | El pago se guarda una sola vez y el trigger marca la venta como pagada. | Selección de metodo de pago a la hora de confirmar una venta

`evidencias/P15.png` | x Aprobada ☐ No aprobada |
| P16 | Intentar pagar una venta inexistente, pagar un importe distinto o registrar un segundo pago para la misma venta. | Cada caso inválido es rechazado; no aparecen pagos duplicados ni una venta falsamente pagada. | Rechazo del programa por Venta no en captura
 `evidencias/P16.png` | x Aprobada ☐ No aprobada |
| P17 | Comparar el total de una venta y los ingresos de un día con cálculos manuales a partir de los datos de prueba. | Las funciones almacenadas devuelven exactamente los totales esperados, incluso si no hay pagos en el periodo. | Detalles de venta para la sumatoria y suma de valores correctos

`evidencias/P17.1.png`, `evidencias/P17.2.png` | x Aprobada ☐ No aprobada |
| P18 | Consultar desde el menú las ventas del periodo, los ingresos, los productos más vendidos y los productos por reabastecer. | Los resultados corresponden a los datos registrados y se obtienen mediante las vistas definidas para esos informes. | Ventana de consultas para productos mas vendidos por periodo

`evidencias/P18.png` | x Aprobada ☐ No aprobada |
| P19 | Desactivar un producto o categoría que tenga recepciones o ventas históricas. | El producto deja de ofrecerse para operaciones nuevas, pero su historial de mercancía y ventas permanece consultable. | Producto no activo en operaciones nuevas pero disponible en registros

`evidencias/P19.png` | x Aprobada ☐ No aprobada |
| P20 | Forzar o simular un error durante la confirmación de una venta con varios productos o durante el registro de un pago. | No quedan descuentos parciales, pagos huérfanos ni datos inconsistentes; el programa informa que la operación falló. | Ingreso de cantidad absurda con mensaje de error correctamente impresos

`evidencias/P20.png` | x Aprobada ☐ No aprobada |
| P21 | Introducir texto con comillas o caracteres inesperados en un campo de búsqueda o captura. | El dato se maneja de forma segura: no altera la consulta ni permite ejecutar instrucciones SQL no solicitadas. | Mensaje de error impreso por opción no válida

`evidencias/P21.png` | x Aprobada ☐ No aprobada |
| P22 | Salir del programa y volver a iniciarlo; consultar los productos, recepciones y ventas creados. | Los datos persisten y pueden consultarse nuevamente. | Los datos permanecen en el programa aún despues de terminarlo

`evidencias/P22.png` | x Aprobada ☐ No aprobada |