# Tienda La Esquina

Sistema para una tienda de conveniencia de barrio: catálogo de productos, recepción de mercancía, existencias, ventas y pagos. Proyecto académico de bases de datos.

- **Base de datos:** MySQL 8.0.16 o superior
- **Programa:** Python 3.8 o superior, de consola (menú), con el conector `mysql-connector-python`
- **Autor:** Ramiro Cortez Zambrano · **Materia / grupo:** 3er Semestre - Base de Datos
## Contenido del repositorio

```
tienda-la-esquina/
├── README.md                    Este archivo (instalación, ejecución y uso)
├── tienda.py                    Programa de consola (menú y CRUD)
├── requirements.txt             Dependencias de Python
├── .env.example                 Plantilla de configuración de conexión (sin contraseña)
├── .gitignore
├── sql/
│   ├── 01_tienda_la_esquina.sql        Crea la base: tablas, funciones, triggers, vistas, procedimientos y datos de ejemplo
│   ├── 02_pruebas_tienda_la_esquina.sql Demostración y pruebas con resultados esperados
│   └── 03_usuario_app.sql              Crea la cuenta limitada que usa el programa
└── docs/
    ├── diseno.md                Diseño, diagrama ER, decisiones, supuestos, triggers y permisos
    ├── diagrama_er.png          Diagrama entidad-relación (imagen)
    ├── matriz_pruebas.md        Matriz de pruebas P01–P22 con resultados y evidencias
    ├── guia_pruebas.md          Pasos detallados para ejecutar cada prueba
    ├── demostracion.md          Guion de la demostración del flujo completo
    └── evidencias/              Capturas de las pruebas (P01.png, P02.png, ...)
```

## Requisitos

- MySQL Server 8.0.16 o superior y MySQL Workbench (o cualquier cliente SQL)
- Python 3.8 o superior
- Una cuenta administradora de MySQL (por ejemplo `root`) **sólo para preparar la base**

## Preparar la base de datos

Con la cuenta administradora, en MySQL Workbench:

1. Abre y ejecuta completo `sql/01_tienda_la_esquina.sql` (sin texto seleccionado). Crea la base `tienda_la_esquina`, todos sus objetos y los datos de ejemplo. Puede ejecutarse varias veces: recrea la base desde cero.
2. Abre `sql/03_usuario_app.sql` y **cambia `CAMBIAR_ESTA_CONTRASENA` por una contraseña propia** (sólo en tu copia local; no la subas a GitHub). Ejecútalo para crear el usuario `app_tienda`.
3. Opcional: `sql/02_pruebas_tienda_la_esquina.sql` contiene pruebas con resultados esperados en comentarios. Hazlo sólo para demostración, porque modifica datos (ver `docs/guia_pruebas.md`).

## Instalar y ejecutar el programa

```
pip install -r requirements.txt
```

Crea tu archivo de configuración local a partir de la plantilla y escribe la contraseña que definiste en el paso 2:

```
cp .env.example .env        # en Windows: copy .env.example .env
```

Contenido de `.env` (este archivo está en `.gitignore` y **no se sube** al repositorio):

```
DB_HOST=localhost
DB_PORT=3306
DB_NAME=tienda_la_esquina
DB_USER=app_tienda
DB_PASSWORD=tu_contraseña_local
```

Si `DB_PASSWORD` queda vacío, el programa la pide al iniciar. También pueden usarse variables de entorno en lugar del archivo. Después:

```
python tienda.py
```

Al iniciar muestra `Conectado como: app_tienda@localhost` y el menú principal. El programa **no acepta conectarse como `root`**.

## Cómo usar el programa

| Menú | Qué permite |
|---|---|
| 1. Categorías y productos | Listar, dar de alta y modificar categorías y productos; activar y desactivar; buscar por nombre, categoría, marca o código de barras |
| 2. Recepción de mercancía | Registrar la mercancía recibida (aumenta la existencia) y consultar el historial |
| 3. Existencias | Ver existencias actuales, buscar producto y ver los que requieren reabastecimiento |
| 4. Ventas | Crear una venta, agregar/corregir/quitar productos mientras está en captura, confirmarla, consultar su detalle y buscar ventas por fecha, estado o número |
| 5. Pagos | Registrar el pago de una venta confirmada y ver las ventas pendientes de cobro |
| 6. Consultas e informes | Ventas del día, ingresos por día y por periodo, productos más vendidos, total de una venta, existencias y reabastecimiento |
| 0. Salir | Cierra la conexión |

En cada menú, `0` regresa al menú anterior. Si una operación no puede completarse, el programa muestra la causa (por ejemplo, "Existencia insuficiente: ...") y no guarda nada a medias.

**Flujo típico:** revisar el catálogo → registrar mercancía recibida → consultar existencias → crear una venta con varios productos → confirmarla → registrar el pago → consultar ingresos. El guion completo está en `docs/demostracion.md`.

## Seguridad

- La cuenta `app_tienda` sólo puede **leer las vistas** y **ejecutar procedimientos y funciones** de la base. No puede leer ni modificar las tablas directamente, ni acceder a otras bases, ni realizar acciones administrativas.
- Todas las consultas del programa usan parámetros (`%s`); nunca se arma SQL concatenando texto del usuario.
- La contraseña no está en el código ni en el repositorio: se lee de `.env` o de una variable de entorno.
- Cada operación se confirma (`commit`) sólo si terminó bien; si falla, se hace `rollback`.

## Documentación

- [`docs/diseno.md`](docs/diseno.md): diagrama ER, entidades, decisiones de diseño, reglas, objetos de base de datos, permisos y **supuestos**.
- [`docs/matriz_pruebas.md`](docs/matriz_pruebas.md): matriz de pruebas P01–P22 con resultados y evidencias.
- [`docs/guia_pruebas.md`](docs/guia_pruebas.md): cómo ejecutar cada prueba paso a paso.
- [`docs/demostracion.md`](docs/demostracion.md): guion de la demostración.
