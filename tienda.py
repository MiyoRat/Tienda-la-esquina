#!/usr/bin/env python3
"""
Tienda La Esquina - programa de consola (CRUD)

- Se conecta con la cuenta limitada de la aplicación (por defecto app_tienda).
- Lee datos SOLO de vistas y escribe SOLO mediante procedimientos almacenados.
- Todas las consultas usan parámetros (%s); nunca se arma SQL con texto del usuario.
- La configuración de conexión viene de variables de entorno o de un archivo .env local.
"""
import os
import sys
import warnings
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from getpass import getpass

try:
    import mysql.connector
    from mysql.connector import Error
except ImportError:
    sys.exit("Falta instalar la dependencia: pip install -r requirements.txt")

conn = None
METODOS = {1: "EFECTIVO", 2: "TARJETA", 3: "TRANSFERENCIA"}
COLUMNAS_SI_NO = ("activo", "activa", "reabastecer")


# ---------------------------------------------------------------------------
# Conexión y acceso a datos
# ---------------------------------------------------------------------------
def cargar_env():
    """Lee un archivo .env local (junto al programa) sin sobrescribir variables ya definidas."""
    ruta = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".env")
    if not os.path.exists(ruta):
        return
    with open(ruta, encoding="utf-8") as f:
        for linea in f:
            linea = linea.strip()
            if not linea or linea.startswith("#") or "=" not in linea:
                continue
            clave, valor = linea.split("=", 1)
            os.environ.setdefault(clave.strip(), valor.strip().strip('"').strip("'"))


def conectar():
    cargar_env()
    usuario = os.environ.get("DB_USER", "app_tienda")
    if usuario.lower() == "root":
        sys.exit("Por seguridad el programa no puede conectarse como root. Use la cuenta app_tienda.")
    password = os.environ.get("DB_PASSWORD") or getpass(f"Contraseña de {usuario}: ")
    try:
        return mysql.connector.connect(
            host=os.environ.get("DB_HOST", "localhost"),
            port=int(os.environ.get("DB_PORT", "3306")),
            user=usuario,
            password=password,
            database=os.environ.get("DB_NAME", "tienda_la_esquina"),
            charset="utf8mb4",
            autocommit=False,
        )
    except Error as e:
        sys.exit(f"No se pudo conectar a la base de datos: {e.msg}")


def consultar(sql, params=()):
    """SELECT parametrizado. Devuelve una lista de diccionarios."""
    cur = conn.cursor(dictionary=True)
    try:
        cur.execute(sql, params)
        filas = cur.fetchall()
        conn.commit()          # cierra la transacción de lectura
        return filas
    finally:
        cur.close()


def llamar(procedimiento, args=()):
    """
    Ejecuta un procedimiento almacenado dentro de una transacción.
    Si falla, se hace rollback y se relanza el error (el programa NO informa éxito).
    Devuelve los conjuntos de resultados como listas de diccionarios.
    """
    cur = conn.cursor()
    try:
        cur.callproc(procedimiento, args)
        resultados = []
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", DeprecationWarning)   # aviso de versiones recientes del conector
            for r in cur.stored_results():
                columnas = r.column_names
                resultados.append([dict(zip(columnas, fila)) for fila in r.fetchall()])
        conn.commit()
        return resultados
    except Error:
        conn.rollback()
        raise
    finally:
        cur.close()


def seguro(accion):
    """Ejecuta una acción del menú mostrando un mensaje claro si la base de datos la rechaza."""
    try:
        return accion()
    except Error as e:
        if e.errno == 1644:   # SIGNAL de nuestras reglas de negocio
            print(f"\n  ✗ No se pudo completar la operación: {e.msg}")
        elif e.errno in (1142, 1370, 1044):
            print("\n  ✗ La cuenta de la aplicación no tiene permiso para esa acción.")
        else:
            print(f"\n  ✗ Error de base de datos ({e.errno}): {e.msg}")
        return None


# ---------------------------------------------------------------------------
# Entradas validadas
# ---------------------------------------------------------------------------
def pedir_texto(mensaje, obligatorio=True, maximo=None, actual=None):
    while True:
        sufijo = f" [{actual}]" if actual is not None else ""
        valor = input(f"{mensaje}{sufijo}: ").strip()
        if valor == "" and actual is not None:
            return actual
        if valor == "" and obligatorio:
            print("  Este dato es obligatorio.")
            continue
        if maximo and len(valor) > maximo:
            print(f"  Máximo {maximo} caracteres.")
            continue
        return valor


def pedir_opcional_mod(mensaje, maximo, actual):
    """Para modificar datos opcionales: Enter mantiene, '-' deja vacío."""
    while True:
        valor = input(f"{mensaje} [{actual or 'vacío'}] (Enter = mantener, - = vaciar): ").strip()
        if valor == "":
            return actual
        if valor == "-":
            return None
        if len(valor) > maximo:
            print(f"  Máximo {maximo} caracteres.")
            continue
        return valor


def pedir_entero(mensaje, minimo=None, maximo=2_000_000_000, actual=None):
    while True:
        sufijo = f" [{actual}]" if actual is not None else ""
        valor = input(f"{mensaje}{sufijo}: ").strip()
        if valor == "" and actual is not None:
            return actual
        try:
            n = int(valor)
        except ValueError:
            print("  Escribe un número entero.")
            continue
        if minimo is not None and n < minimo:
            print(f"  El valor debe ser mayor o igual a {minimo}.")
            continue
        if n > maximo:
            print("  El valor es demasiado grande.")
            continue
        return n


def pedir_decimal(mensaje, minimo=Decimal("0"), maximo=Decimal("99999999.99"), actual=None):
    while True:
        sufijo = f" [{actual:.2f}]" if actual is not None else ""
        valor = input(f"{mensaje}{sufijo}: ").strip().replace(",", ".")
        if valor == "" and actual is not None:
            return actual
        try:
            d = Decimal(valor)
        except InvalidOperation:
            print("  Escribe un número válido (ejemplo: 18.50).")
            continue
        if not d.is_finite() or d < minimo or d > maximo:
            print(f"  El valor debe estar entre {minimo} y {maximo}.")
            continue
        if d != d.quantize(Decimal("0.01")):
            print("  Máximo 2 decimales.")
            continue
        return d


def pedir_fecha(mensaje, por_defecto=None):
    while True:
        valor = input(mensaje + ": ").strip()
        if valor == "":
            return por_defecto
        try:
            return datetime.strptime(valor, "%Y-%m-%d").date()
        except ValueError:
            print("  Fecha inválida. Use el formato AAAA-MM-DD (ejemplo: 2026-12-01).")


def pedir_periodo():
    hoy = date.today()
    ini = pedir_fecha("Fecha inicial AAAA-MM-DD (Enter = hoy)", hoy)
    fin = pedir_fecha("Fecha final AAAA-MM-DD (Enter = hoy)", hoy)
    if ini > fin:
        print("  La fecha inicial no puede ser posterior a la final.")
        return None
    return ini, fin


def confirmar(mensaje):
    return input(f"{mensaje} (s/n): ").strip().lower() in ("s", "si", "sí")


# ---------------------------------------------------------------------------
# Presentación
# ---------------------------------------------------------------------------
def formato(valor, columna=""):
    if valor is None:
        return "-"
    if columna in COLUMNAS_SI_NO:
        return "Sí" if valor else "No"
    if isinstance(valor, Decimal):
        return f"{valor:.2f}"
    if isinstance(valor, datetime):
        return valor.strftime("%Y-%m-%d %H:%M")
    if isinstance(valor, date):
        return valor.isoformat()
    return str(valor)


def mostrar_tabla(filas):
    if not filas:
        print("  (sin resultados)")
        return
    columnas = list(filas[0].keys())
    datos = [[formato(f[c], c) for c in columnas] for f in filas]
    anchos = [max(len(c), *(len(r[i]) for r in datos)) for i, c in enumerate(columnas)]
    print("  " + " | ".join(c.ljust(anchos[i]) for i, c in enumerate(columnas)))
    print("  " + "-+-".join("-" * a for a in anchos))
    for r in datos:
        print("  " + " | ".join(r[i].ljust(anchos[i]) for i in range(len(columnas))))


def menu(titulo, opciones, salida="Volver"):
    """opciones: lista de (texto, función). Se repite hasta elegir 0."""
    while True:
        print(f"\n=== {titulo} ===")
        for i, (texto, _) in enumerate(opciones, 1):
            print(f"  {i}. {texto}")
        print(f"  0. {salida}")
        eleccion = input("Opción: ").strip()
        if eleccion == "0":
            return
        if eleccion.isdigit() and 1 <= int(eleccion) <= len(opciones):
            seguro(opciones[int(eleccion) - 1][1])
        else:
            print("  Opción no válida.")


# ---------------------------------------------------------------------------
# 1. Categorías y productos
# ---------------------------------------------------------------------------
def listar_categorias():
    mostrar_tabla(consultar("SELECT id_categoria, nombre, activa FROM v_categorias ORDER BY nombre"))


def alta_categoria():
    nombre = pedir_texto("Nombre de la categoría", maximo=60)
    res = llamar("sp_alta_categoria", (nombre,))
    print(f"  ✓ Categoría creada con ID {res[0][0]['id_categoria']}.")


def modificar_categoria():
    listar_categorias()
    id_cat = pedir_entero("ID de la categoría", minimo=1)
    filas = consultar("SELECT * FROM v_categorias WHERE id_categoria = %s", (id_cat,))
    if not filas:
        print("  La categoría no existe.")
        return
    c = filas[0]
    nombre = pedir_texto("Nombre", maximo=60, actual=c["nombre"])
    activa = pedir_entero("¿Activa? 1 = sí, 0 = no (desactivar)", minimo=0, maximo=1, actual=c["activa"])
    llamar("sp_modificar_categoria", (id_cat, nombre, activa))
    print("  ✓ Categoría actualizada.")


def buscar_productos(solo_activos=False):
    texto = input("Buscar por nombre, categoría, marca o código de barras (Enter = todos): ").strip()
    sql = """SELECT id_producto, nombre, presentacion, marca, codigo_barras, categoria,
                    precio_vigente, existencia, nivel_minimo, activo
               FROM v_existencias
              WHERE (nombre LIKE %s OR categoria LIKE %s OR marca LIKE %s OR codigo_barras = %s)"""
    if solo_activos:
        sql += " AND activo = 1"
    sql += " ORDER BY nombre, presentacion"
    patron = f"%{texto}%"
    mostrar_tabla(consultar(sql, (patron, patron, patron, texto)))


def listar_productos_activos():
    mostrar_tabla(consultar(
        """SELECT id_producto, nombre, presentacion, categoria, precio_vigente, existencia
             FROM v_existencias WHERE activo = 1 ORDER BY nombre, presentacion"""))


def listar_categorias_activas():
    mostrar_tabla(consultar("SELECT id_categoria, nombre FROM v_categorias WHERE activa = 1 ORDER BY nombre"))


def alta_producto():
    listar_categorias_activas()
    nombre = pedir_texto("Nombre del producto", maximo=100)
    presentacion = pedir_texto("Presentación (ej. 600 ml)", maximo=60)
    marca = pedir_texto("Marca (opcional, Enter si no aplica)", obligatorio=False, maximo=60) or None
    codigo = pedir_texto("Código de barras (opcional, Enter si no aplica)", obligatorio=False, maximo=20) or None
    id_cat = pedir_entero("ID de la categoría", minimo=1)
    precio = pedir_decimal("Precio de venta")
    nivel = pedir_entero("Nivel mínimo de existencias (0 si no aplica)", minimo=0, maximo=1_000_000)
    res = llamar("sp_alta_producto", (nombre, presentacion, marca, codigo, id_cat, precio, nivel))
    print(f"  ✓ Producto creado con ID {res[0][0]['id_producto']} (existencia inicial 0; use una recepción para surtirlo).")


def obtener_producto():
    id_prod = pedir_entero("ID del producto", minimo=1)
    filas = consultar("SELECT * FROM v_existencias WHERE id_producto = %s", (id_prod,))
    if not filas:
        print("  El producto no existe.")
        return None
    return filas[0]


def modificar_producto():
    buscar_productos()
    p = obtener_producto()
    if p is None:
        return
    listar_categorias_activas()
    nombre = pedir_texto("Nombre", maximo=100, actual=p["nombre"])
    presentacion = pedir_texto("Presentación", maximo=60, actual=p["presentacion"])
    marca = pedir_opcional_mod("Marca", 60, p["marca"])
    codigo = pedir_opcional_mod("Código de barras", 20, p["codigo_barras"])
    id_cat = pedir_entero("ID de la categoría", minimo=1, actual=p["id_categoria"])
    precio = pedir_decimal("Precio de venta", actual=p["precio_vigente"])
    nivel = pedir_entero("Nivel mínimo", minimo=0, maximo=1_000_000, actual=p["nivel_minimo"])
    llamar("sp_modificar_producto",
           (p["id_producto"], nombre, presentacion, marca, codigo, id_cat, precio, nivel, p["activo"]))
    print("  ✓ Producto actualizado.")


def cambiar_estado_producto(activo):
    p = obtener_producto()
    if p is None:
        return
    accion = "activar" if activo else "desactivar"
    if not confirmar(f"¿Seguro que desea {accion} '{p['nombre']} {p['presentacion']}'?"):
        return
    llamar("sp_modificar_producto",
           (p["id_producto"], p["nombre"], p["presentacion"], p["marca"], p["codigo_barras"],
            p["id_categoria"], p["precio_vigente"], p["nivel_minimo"], activo))
    print("  ✓ Producto activado." if activo else "  ✓ Producto desactivado (su historial se conserva).")


def menu_catalogo():
    menu("CATEGORÍAS Y PRODUCTOS", [
        ("Listar categorías", listar_categorias),
        ("Alta de categoría", alta_categoria),
        ("Modificar / activar / desactivar categoría", modificar_categoria),
        ("Listar / buscar productos", buscar_productos),
        ("Alta de producto", alta_producto),
        ("Modificar producto", modificar_producto),
        ("Desactivar producto", lambda: cambiar_estado_producto(0)),
        ("Activar producto", lambda: cambiar_estado_producto(1)),
    ])


# ---------------------------------------------------------------------------
# 2. Recepción de mercancía
# ---------------------------------------------------------------------------
def registrar_recepcion():
    listar_productos_activos()
    id_prod = pedir_entero("ID del producto recibido", minimo=1)
    cantidad = pedir_entero("Cantidad recibida", minimo=1, maximo=1_000_000)
    nota = pedir_texto("Nota o referencia (opcional)", obligatorio=False, maximo=200) or None
    fecha = pedir_fecha("Fecha de recepción AAAA-MM-DD (Enter = ahora)")
    fecha_hora = datetime.combine(fecha, datetime.now().time()) if fecha else None
    res = llamar("sp_registrar_recepcion", (id_prod, cantidad, nota, fecha_hora))
    print(f"  ✓ Recepción registrada (folio {res[0][0]['id_recepcion']}).")
    mostrar_tabla(consultar(
        "SELECT id_producto, nombre, presentacion, existencia FROM v_existencias WHERE id_producto = %s",
        (id_prod,)))


def historial_recepciones():
    valor = input("ID del producto (Enter = todos): ").strip()
    id_prod = int(valor) if valor.isdigit() else None
    mostrar_tabla(consultar(
        """SELECT id_recepcion, fecha, nombre, presentacion, cantidad, nota
             FROM v_recepciones
            WHERE (%s IS NULL OR id_producto = %s)
            ORDER BY fecha DESC, id_recepcion DESC LIMIT 100""", (id_prod, id_prod)))


def menu_recepcion():
    menu("RECEPCIÓN DE MERCANCÍA", [
        ("Registrar recepción", registrar_recepcion),
        ("Historial de recepciones", historial_recepciones),
    ])


# ---------------------------------------------------------------------------
# 3. Existencias
# ---------------------------------------------------------------------------
def ver_existencias():
    mostrar_tabla(consultar(
        """SELECT id_producto, nombre, presentacion, categoria, existencia, nivel_minimo, reabastecer
             FROM v_existencias WHERE activo = 1 ORDER BY categoria, nombre, presentacion"""))


def ver_reabastecimiento():
    mostrar_tabla(consultar(
        """SELECT id_producto, nombre, presentacion, categoria, existencia, nivel_minimo
             FROM v_existencias WHERE activo = 1 AND reabastecer = 1 ORDER BY existencia, nombre"""))


def menu_existencias():
    menu("EXISTENCIAS", [
        ("Ver existencias actuales", ver_existencias),
        ("Buscar producto", lambda: buscar_productos(solo_activos=True)),
        ("Productos que requieren reabastecimiento", ver_reabastecimiento),
    ])


# ---------------------------------------------------------------------------
# 4. Ventas
# ---------------------------------------------------------------------------
def mostrar_detalle(id_venta):
    enc = consultar("SELECT * FROM v_ventas WHERE id_venta = %s", (id_venta,))
    if not enc:
        print("  La venta no existe.")
        return None
    v = enc[0]
    print(f"\n  Venta #{v['id_venta']} | Fecha: {formato(v['fecha'])} | "
          f"Estado: {v['estado']} | Cobro: {v['estado_cobro']}")
    mostrar_tabla(consultar(
        """SELECT nombre_producto, presentacion, cantidad, precio_unitario, subtotal
             FROM v_detalle_venta WHERE id_venta = %s ORDER BY nombre_producto, presentacion""", (id_venta,)))
    print(f"  TOTAL: ${v['total']:.2f}")
    if v["fecha_pago"]:
        print(f"  Pagada el {formato(v['fecha_pago'])} con {v['metodo']}")
    return v


def agregar_producto_venta(id_venta):
    listar_productos_activos()
    id_prod = pedir_entero("ID del producto", minimo=1)
    cantidad = pedir_entero("Cantidad", minimo=1, maximo=1_000_000)
    llamar("sp_agregar_producto_venta", (id_venta, id_prod, cantidad))
    print("  ✓ Producto agregado.")


def cambiar_cantidad_venta(id_venta):
    id_prod = pedir_entero("ID del producto a corregir", minimo=1)
    cantidad = pedir_entero("Nueva cantidad", minimo=1, maximo=1_000_000)
    llamar("sp_modificar_cantidad_venta", (id_venta, id_prod, cantidad))
    print("  ✓ Cantidad actualizada.")


def quitar_producto_venta(id_venta):
    id_prod = pedir_entero("ID del producto a quitar", minimo=1)
    llamar("sp_quitar_producto_venta", (id_venta, id_prod))
    print("  ✓ Producto quitado.")


def confirmar_venta(id_venta):
    if not confirmar("¿Confirmar la venta? Después no podrá modificarse"):
        return False
    llamar("sp_confirmar_venta", (id_venta,))
    print("  ✓ Venta confirmada y existencias descontadas.")
    mostrar_detalle(id_venta)
    if confirmar("¿Registrar el pago ahora?"):
        seguro(lambda: registrar_pago(id_venta))
    return True


def capturar_venta(id_venta):
    acciones = {
        "1": agregar_producto_venta,
        "2": cambiar_cantidad_venta,
        "3": quitar_producto_venta,
    }
    while True:
        v = mostrar_detalle(id_venta)
        if v is None or v["estado"] != "EN_CAPTURA":
            print("  La venta ya no está en captura.")
            return
        print("\n  1. Agregar producto\n  2. Cambiar cantidad\n  3. Quitar producto"
              "\n  4. Confirmar venta\n  0. Salir (la venta queda en captura)")
        op = input("Opción: ").strip()
        if op == "0":
            return
        if op == "4":
            if seguro(lambda: confirmar_venta(id_venta)):
                return
        elif op in acciones:
            seguro(lambda: acciones[op](id_venta))
        else:
            print("  Opción no válida.")


def nueva_venta():
    res = llamar("sp_crear_venta")
    id_venta = res[0][0]["id_venta"]
    print(f"  ✓ Venta #{id_venta} creada (en captura).")
    capturar_venta(id_venta)


def continuar_venta():
    id_venta = pedir_entero("Número de venta en captura", minimo=1)
    capturar_venta(id_venta)


def consultar_venta():
    mostrar_detalle(pedir_entero("Número de venta", minimo=1))


def buscar_ventas():
    fecha = pedir_fecha("Fecha de la venta AAAA-MM-DD (Enter = cualquiera)")
    print("  Estado: 1. En captura  2. Confirmada  3. Pagada  4. Pendiente de cobro  (Enter = cualquiera)")
    eleccion = input("Estado: ").strip()
    campos = {"1": ("estado", "EN_CAPTURA"), "2": ("estado", "CONFIRMADA"),
              "3": ("estado_cobro", "PAGADA"), "4": ("estado_cobro", "PENDIENTE")}
    valor_num = input("Número de venta (Enter = cualquiera): ").strip()

    condiciones, params = [], []
    if fecha:
        condiciones.append("DATE(fecha) = %s")
        params.append(fecha)
    if eleccion in campos:
        campo, valor = campos[eleccion]       # el nombre de columna sale de un diccionario fijo
        condiciones.append(f"{campo} = %s")
        params.append(valor)
    if valor_num.isdigit():
        condiciones.append("id_venta = %s")
        params.append(int(valor_num))
    sql = "SELECT id_venta, fecha, estado, estado_cobro, total FROM v_ventas"
    if condiciones:
        sql += " WHERE " + " AND ".join(condiciones)
    sql += " ORDER BY id_venta DESC"
    mostrar_tabla(consultar(sql, tuple(params)))


def menu_ventas():
    menu("VENTAS", [
        ("Nueva venta", nueva_venta),
        ("Continuar una venta en captura", continuar_venta),
        ("Consultar detalle de una venta", consultar_venta),
        ("Buscar ventas (fecha, estado o número)", buscar_ventas),
    ])


# ---------------------------------------------------------------------------
# 5. Pagos
# ---------------------------------------------------------------------------
def registrar_pago(id_venta=None):
    if id_venta is None:
        id_venta = pedir_entero("Número de venta a cobrar", minimo=1)
    v = mostrar_detalle(id_venta)
    if v is None:
        return
    if v["estado"] != "CONFIRMADA":
        print("  Sólo se pueden cobrar ventas confirmadas.")
        return
    if v["estado_cobro"] == "PAGADA":
        print("  Esta venta ya está pagada.")
        return
    importe = pedir_decimal("Importe recibido", actual=v["total"])
    print("  Métodos: 1. Efectivo  2. Tarjeta  3. Transferencia")
    metodo = METODOS[pedir_entero("Método de pago", minimo=1, maximo=3)]
    llamar("sp_registrar_pago", (id_venta, importe, metodo))
    print("  ✓ Pago registrado. La venta quedó PAGADA.")


def ventas_pendientes():
    mostrar_tabla(consultar(
        """SELECT id_venta, fecha, total FROM v_ventas
            WHERE estado = 'CONFIRMADA' AND estado_cobro = 'PENDIENTE' ORDER BY fecha"""))


def menu_pagos():
    menu("PAGOS", [
        ("Registrar pago de una venta", registrar_pago),
        ("Ventas pendientes de cobro", ventas_pendientes),
    ])


# ---------------------------------------------------------------------------
# 6. Consultas e informes
# ---------------------------------------------------------------------------
def informe_ventas_del_dia():
    dia = pedir_fecha("Fecha AAAA-MM-DD (Enter = hoy)", date.today())
    mostrar_tabla(consultar(
        "SELECT id_venta, fecha, estado, estado_cobro, total FROM v_ventas WHERE DATE(fecha) = %s ORDER BY id_venta",
        (dia,)))
    r = consultar(
        """SELECT COUNT(*) AS ventas_confirmadas, IFNULL(SUM(total), 0) AS total_vendido
             FROM v_ventas WHERE DATE(fecha) = %s AND estado = 'CONFIRMADA'""", (dia,))[0]
    print(f"  Ventas confirmadas: {r['ventas_confirmadas']} | Total vendido: ${r['total_vendido']:.2f}")


def informe_ingresos():
    periodo = pedir_periodo()
    if periodo is None:
        return
    ini, fin = periodo
    print("\n  Ingresos por día:")
    mostrar_tabla(consultar(
        "SELECT dia, ventas_cobradas, ingresos FROM v_ingresos_por_dia WHERE dia BETWEEN %s AND %s ORDER BY dia",
        (ini, fin)))
    total = consultar("SELECT fn_ingresos(%s, %s) AS total", (ini, fin))[0]["total"]
    print(f"  Total de ingresos del periodo: ${total:.2f}")


def informe_mas_vendidos():
    periodo = pedir_periodo()
    if periodo is None:
        return
    ini, fin = periodo
    limite = pedir_entero("¿Cuántos productos mostrar?", minimo=1, maximo=100, actual=10)
    mostrar_tabla(consultar(
        """SELECT nombre_producto, presentacion,
                  CAST(SUM(unidades_vendidas) AS UNSIGNED) AS unidades,
                  SUM(importe_vendido) AS importe
             FROM v_productos_vendidos
            WHERE dia BETWEEN %s AND %s
            GROUP BY id_producto, nombre_producto, presentacion
            ORDER BY unidades DESC, importe DESC LIMIT %s""", (ini, fin, limite)))


def informe_total_venta():
    id_venta = pedir_entero("Número de venta", minimo=1)
    total = consultar("SELECT fn_total_venta(%s) AS total", (id_venta,))[0]["total"]
    print(f"  Total de la venta #{id_venta}: ${total:.2f}")


def menu_informes():
    menu("CONSULTAS E INFORMES", [
        ("Ventas del día", informe_ventas_del_dia),
        ("Ingresos por día y por periodo", informe_ingresos),
        ("Productos más vendidos en un periodo", informe_mas_vendidos),
        ("Total de una venta", informe_total_venta),
        ("Existencias actuales", ver_existencias),
        ("Productos que requieren reabastecimiento", ver_reabastecimiento),
        ("Ventas pendientes de cobro", ventas_pendientes),
    ])


# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------
def main():
    global conn
    print("=== TIENDA LA ESQUINA ===")
    conn = conectar()
    usuario = consultar("SELECT CURRENT_USER() AS usuario")[0]["usuario"]
    print(f"Conectado como: {usuario}")
    try:
        menu("MENÚ PRINCIPAL", [
            ("Categorías y productos", menu_catalogo),
            ("Recepción de mercancía", menu_recepcion),
            ("Existencias", menu_existencias),
            ("Ventas", menu_ventas),
            ("Pagos", menu_pagos),
            ("Consultas e informes", menu_informes),
        ], salida="Salir")
    except (KeyboardInterrupt, EOFError):
        print()
    finally:
        conn.close()
        print("Hasta luego.")


if __name__ == "__main__":
    main()
