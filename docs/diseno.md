# Diseño de la base de datos – Tienda La Esquina

## 1. Descripción general

La base de datos `tienda_la_esquina` registra el catálogo (categorías y productos), la mercancía recibida, las existencias, las ventas de mostrador y un pago por venta. El programa de consola sólo lee **vistas** y escribe mediante **procedimientos almacenados**; las reglas del negocio se aplican en la base (restricciones, triggers y procedimientos), no sólo en el programa.

## 2. Diagrama entidad-relación

![Diagrama entidad-relación](diagrama_er.png)

Versión equivalente en texto (se muestra directamente en GitHub):

```mermaid
erDiagram
    CATEGORIA ||--o{ PRODUCTO : "clasifica"
    PRODUCTO ||--o{ RECEPCION : "se recibe en"
    PRODUCTO ||--o{ DETALLE_VENTA : "se vende en"
    VENTA ||--o{ DETALLE_VENTA : "contiene"
    VENTA ||--o| PAGO : "se paga con"

    CATEGORIA {
        int id_categoria PK
        varchar nombre UK
        int activa
    }
    PRODUCTO {
        int id_producto PK
        varchar nombre
        varchar presentacion
        varchar marca
        varchar codigo_barras UK
        int id_categoria FK
        decimal precio_vigente
        int existencia
        int nivel_minimo
        int activo
    }
    RECEPCION {
        int id_recepcion PK
        datetime fecha
        int id_producto FK
        int cantidad
        varchar nota
    }
    VENTA {
        int id_venta PK
        datetime fecha
        enum estado
        enum estado_cobro
    }
    DETALLE_VENTA {
        int id_detalle PK
        int id_venta FK
        int id_producto FK
        varchar nombre_producto
        varchar presentacion
        int cantidad
        decimal precio_unitario
    }
    PAGO {
        int id_pago PK
        int id_venta FK
        datetime fecha
        decimal importe
        enum metodo
    }
```

## 3. Entidades, atributos y restricciones

**categoria**: `id_categoria` (PK, autoincremental), `nombre` (obligatorio, único, no vacío), `activa` (0 o 1).

**producto**: `id_producto` (PK), `nombre` y `presentacion` (obligatorios, no vacíos; la pareja es única), `marca` y `codigo_barras` (opcionales; el código es único cuando existe), `id_categoria` (FK), `precio_vigente` (≥ 0), `existencia` (≥ 0, inicia en 0), `nivel_minimo` (≥ 0, por defecto 0), `activo` (0 o 1).

**recepcion**: `id_recepcion` (PK), `fecha` (por defecto la actual), `id_producto` (FK), `cantidad` (> 0), `nota` (opcional).

**venta**: `id_venta` (PK), `fecha`, `estado` (`EN_CAPTURA` o `CONFIRMADA`), `estado_cobro` (`PENDIENTE` o `PAGADA`). No guarda datos del cliente (venta de mostrador) ni el total.

**detalle_venta**: `id_detalle` (PK), `id_venta` (FK), `id_producto` (FK), `nombre_producto` y `presentacion` (copia histórica), `cantidad` (> 0), `precio_unitario` (≥ 0, precio acordado). Un producto aparece una sola vez por venta (única `id_venta + id_producto`).

**pago**: `id_pago` (PK), `id_venta` (FK, **única**: un pago por venta), `fecha`, `importe` (≥ 0), `metodo` (`EFECTIVO`, `TARJETA` o `TRANSFERENCIA`).

Todas las llaves foráneas usan `ON UPDATE CASCADE ON DELETE RESTRICT`: no puede quedar un detalle sin venta, una recepción sin producto ni un pago sin venta, y no se puede borrar nada que tenga historial.

## 4. Relaciones y cardinalidades

| Relación | Cardinalidad | Explicación |
|---|---|---|
| categoria – producto | 1 a N | Una categoría tiene muchos productos; cada producto pertenece a una categoría |
| producto – recepcion | 1 a N | Un producto se recibe muchas veces; cada recepción es de un producto |
| venta – detalle_venta | 1 a N | Una venta confirmada tiene al menos un renglón (lo exige `sp_confirmar_venta`); en captura puede estar vacía |
| producto – detalle_venta | 1 a N | Un producto aparece en muchos renglones de venta |
| venta – pago | 1 a 0..1 | Una venta tiene como máximo un pago (única en `pago.id_venta`) |

## 5. Decisiones de diseño y control de redundancia

- **Categoría en su propia tabla.** El nombre de la categoría se guarda una sola vez y los productos la referencian por su id; renombrarla no obliga a modificar productos.
- **Detalle de venta separado de la venta.** Evita repetir los datos de la venta en cada renglón y permite varios productos por venta.
- **Copia de nombre, presentación y precio en `detalle_venta` (redundancia intencional).** Es necesaria para que una venta confirmada conserve lo acordado aunque cambie el catálogo (regla del cliente). Al confirmar, el procedimiento toma el precio **vigente** y lo congela; desde ese momento el detalle queda bloqueado por triggers.
- **El total de la venta no se guarda.** Se calcula con `fn_total_venta` a partir del detalle, que es inmutable tras confirmar. Así no puede existir un total que contradiga los renglones.
- **`existencia` guardada en `producto`.** Es un dato derivado (recepciones − ventas confirmadas), pero se guarda para consultarlo rápido. Se mantiene consistente porque sólo cambia por el trigger de recepción y por `sp_confirmar_venta`, y existe una consulta de coherencia (sección 7 de `sql/02_pruebas_tienda_la_esquina.sql`) que debe devolver cero filas.
- **`estado_cobro` guardado en `venta`.** Es un indicador de cobro que el trigger `trg_pago_ai` actualiza al registrarse el único pago (requisito 6.5). El pago real vive en `pago`.
- **Baja lógica (`activo` / `activa`).** Los productos y categorías no se borran; se desactivan. Los registros históricos se conservan y siguen consultables.
- **Claves sustitutas con identidad natural protegida.** Cada tabla usa un id autoincremental, y la identidad de negocio del producto (nombre + presentación) se protege con una restricción única.
- **Marca y código de barras opcionales.** Cuando no se conocen o no aplican se guardan como `NULL` (el procedimiento convierte el texto vacío en `NULL`). Varios `NULL` no chocan en la restricción única del código de barras.
- **Dos formas de validar.** Las restricciones `CHECK`, `UNIQUE` y las llaves foráneas son la red de seguridad; los triggers y procedimientos agregan mensajes comprensibles en español.

## 6. Reglas del negocio y dónde se aplican

| Regla | Mecanismo |
|---|---|
| Recepción de un producto válido y activo, cantidad positiva | `trg_recepcion_bi`, `CHECK (cantidad > 0)`, FK |
| La recepción aumenta las existencias | `trg_recepcion_ai` |
| Precios e importes no negativos | `CHECK` en `producto`, `detalle_venta` y `pago`; validaciones en procedimientos |
| No vender productos desactivados | `sp_agregar_producto_venta`, `trg_detalle_bi`, `sp_confirmar_venta` |
| Venta confirmada con al menos un producto y cantidades positivas | `sp_confirmar_venta`, `CHECK (cantidad > 0)` |
| No confirmar con existencia insuficiente (sin descuentos parciales); inventario nunca negativo | `sp_confirmar_venta` (transacción, bloqueo de filas y `ROLLBACK`), `CHECK (existencia >= 0)` |
| Precio vigente al confirmar y conservarlo después | `sp_confirmar_venta` copia nombre, presentación y precio al detalle |
| Detalle de venta confirmada bloqueado | `trg_detalle_bu`, `trg_detalle_bd`, `trg_detalle_bi` |
| Un solo pago, venta existente y confirmada, importe igual al total | `trg_pago_bi`, restricción `UNIQUE (id_venta)` |
| Venta pagada identificada como pagada; sin pago, pendiente de cobro | `trg_pago_ai` actualiza `venta.estado_cobro` |
| Historial conservado | FK con `RESTRICT` y baja lógica |
| Mensajes comprensibles | `SIGNAL` en triggers y procedimientos; el programa los muestra |

## 7. Objetos de base de datos

### Vistas (las consulta el programa)

| Vista | Para qué |
|---|---|
| `v_categorias` | Lista de categorías |
| `v_existencias` | Catálogo con existencia, nivel mínimo y alerta de reabastecimiento |
| `v_recepciones` | Historial de recepciones |
| `v_ventas` | Encabezado de ventas con total (`fn_total_venta`), estado y estado de cobro |
| `v_detalle_venta` | Detalle legible: productos, presentaciones, cantidades, precios, subtotales, estado y total |
| `v_ingresos_por_dia` | Ingresos cobrados por día |
| `v_productos_vendidos` | Unidades e importe vendido por producto y día (ventas confirmadas) |

### Funciones

| Función | Devuelve |
|---|---|
| `fn_total_venta(id_venta)` | Total de una venta (suma de cantidad × precio de su detalle; 0 si no tiene renglones) |
| `fn_ingresos(fecha_inicial, fecha_final)` | Total cobrado en un día o periodo (0 si no hay pagos) |

### Procedimientos almacenados

`sp_alta_categoria`, `sp_modificar_categoria` (también activa/desactiva), `sp_alta_producto`, `sp_modificar_producto` (precio, nivel mínimo, activo, etc.), `sp_registrar_recepcion`, `sp_crear_venta`, `sp_agregar_producto_venta`, `sp_modificar_cantidad_venta`, `sp_quitar_producto_venta`, `sp_confirmar_venta`, `sp_registrar_pago`.

Cada uno recibe los datos necesarios, valida las reglas y, si algo falla, lanza un error con un mensaje claro; el programa hace `rollback` y **no informa éxito**. `sp_confirmar_venta` usa una transacción: verifica existencias de **todos** los productos, congela precios, descuenta el inventario y confirma la venta; ante cualquier error deshace todo. Demostración de una inserción y una actualización por procedimientos: sección 1 de `sql/02_pruebas_tienda_la_esquina.sql` y pruebas P03–P04.

### Triggers

| Trigger | Evento | Qué modifica o valida | Cómo se probó |
|---|---|---|---|
| `trg_recepcion_bi` | BEFORE INSERT en `recepcion` | No modifica datos; rechaza la recepción si el producto no existe o está desactivado, o si la cantidad no es positiva | P07 |
| `trg_recepcion_ai` | AFTER INSERT en `recepcion` | `producto.existencia = existencia + cantidad` | P06, P08 |
| `trg_detalle_bi` | BEFORE INSERT en `detalle_venta` | Rechaza si la venta no está en captura, el producto está desactivado o la cantidad no es positiva | P09, P13 |
| `trg_detalle_bu` | BEFORE UPDATE en `detalle_venta` | Bloquea cambios si la venta está confirmada; cantidad positiva | `sql/02` sección 5 (corregir cantidad en captura) y sección 8 (intento sobre venta confirmada) |
| `trg_detalle_bd` | BEFORE DELETE en `detalle_venta` | Bloquea quitar renglones de una venta confirmada | `sql/02` sección 5 (quitar en captura) y sección 8 (intento sobre venta confirmada) |
| `trg_pago_bi` | BEFORE INSERT en `pago` | Rechaza pagos de ventas inexistentes o sin confirmar, pagos duplicados e importes distintos del total | P16 |
| `trg_pago_ai` | AFTER INSERT en `pago` | `venta.estado_cobro` pasa de `PENDIENTE` a `PAGADA` | P15 |

El comportamiento es seguro ante recepciones inválidas, pagos duplicados o pagos inválidos: la validación ocurre antes de insertar, de modo que no queda inventario ni cobro inconsistente.

## 8. Usuario de aplicación y permisos

Script: `sql/03_usuario_app.sql`. Cuenta `app_tienda@localhost`, separada de la cuenta administradora que crea la base.

**Puede:** leer (`SELECT`) las siete vistas y ejecutar (`EXECUTE`) los procedimientos y funciones de `tienda_la_esquina`.

**No puede:** leer ni modificar directamente las tablas, crear/alterar/borrar objetos, ver otras bases de datos, administrar el servidor ni otorgar permisos. Por eso ninguna regla puede saltarse: el único camino para escribir datos son los procedimientos.

La contraseña no se incluye en el repositorio (el script trae un marcador `CAMBIAR_ESTA_CONTRASENA`; el programa la lee de `.env` o de una variable de entorno). El programa se niega a conectarse como `root`. Evidencia: prueba P02.

## 9. Supuestos

1. Un producto se identifica por nombre + presentación (únicos en conjunto).
2. Marca y código de barras son opcionales: si no se conocen o no aplican se guardan como `NULL`. El código de barras, si existe, no se repite.
3. Desactivar es poner `activo = 0` (o `activa = 0`); nada con historial se borra. Desactivar una categoría impide crear productos nuevos en ella, pero no desactiva automáticamente los productos existentes.
4. Una venta tiene dos estados: `EN_CAPTURA` y `CONFIRMADA`. No se maneja la cancelación; una venta en captura puede retomarse más tarde.
5. En captura, cada renglón guarda un precio provisional (el del catálogo). Al confirmar se aplica el precio vigente y se congelan nombre, presentación y precio.
6. Si se agrega varias veces el mismo producto a una venta, se suma la cantidad en un solo renglón.
7. El nivel mínimo por defecto es 0; un producto activo requiere reabastecimiento si `existencia <= nivel_minimo`.
8. Las ventas se buscan por su fecha de creación; los ingresos se calculan por la fecha del pago; los productos más vendidos consideran sólo ventas confirmadas.
9. Sólo se paga una venta confirmada, una sola vez y por su total exacto. Al pagar, la venta queda `PAGADA`.
10. Un producto nuevo inicia con existencia 0; la existencia sube únicamente con recepciones.
11. Los números de identificación pueden tener huecos (comportamiento normal de `AUTO_INCREMENT` cuando una inserción es rechazada).
12. Moneda: pesos; precios con dos decimales (`DECIMAL(10,2)`) e importes de venta/pago (`DECIMAL(12,2)`).
13. El programa es de consola (CLI) y se usa en un solo equipo; los accesos simultáneos se protegen con bloqueo de filas al confirmar una venta.

## 10. Cumplimiento de los requisitos técnicos obligatorios

| Requisito | Dónde se cumple | Prueba |
|---|---|---|
| 6.1 Usuario de aplicación y permisos limitados | `sql/03_usuario_app.sql`, sección 8 de este documento | P01, P02 |
| 6.2 Vistas usadas por el programa | Sección 7; `tienda.py` consulta únicamente vistas | P14, P18 |
| 6.3 Procedimientos para altas y modificaciones, confirmación consistente | Sección 7; `tienda.py` sólo escribe con `CALL` | P03–P05, P09–P13, P20 |
| 6.4 Funciones almacenadas | `fn_total_venta`, `fn_ingresos` (usadas en vistas, triggers y el programa) | P17 |
| 6.5 Triggers documentados y demostrados | Sección 7 | P06, P07, P15, P16 |
| 6.6 Validación, consultas parametrizadas, transacciones, separación de cuentas | `tienda.py` (parámetros `%s`, `commit`/`rollback`), `sp_confirmar_venta`, `sql/01` vs `sql/03` | P20, P21 |
