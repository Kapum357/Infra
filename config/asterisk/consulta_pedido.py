#!/usr/bin/env python3
"""AGI: consulta de estado de pedido por NIT y numero de pedido (solo lectura)."""
import json
import os
import re
import sys
import time

SQL = "SELECT estado FROM v_estado_pedido WHERE nit = %s AND pedido_id = %s"
NIT_RE = re.compile(r"[0-9]{9,10}")
PEDIDO_RE = re.compile(r"[0-9]{1,10}")
LOG_PATH = "/var/log/asterisk/ivr.log"


def valid(nit, pedido):
    return bool(NIT_RE.fullmatch(nit) and PEDIDO_RE.fullmatch(pedido))


def lookup(nit, pedido, query):
    """Devuelve (resultado, estado). `query(sql, params)` entrega una fila o None."""
    if not valid(nit, pedido):
        return ("INVALID", "")
    try:
        row = query(SQL, (nit, int(pedido)))
    except Exception as exc:  # el llamante debe oir un mensaje, nunca un colgado
        sys.stderr.write("ivr: consulta fallida: %s\n" % type(exc).__name__)
        return ("ERROR", "")
    return ("OK", row[0]) if row else ("NOT_FOUND", "")


def pg_query(sql, params):
    import psycopg2

    conn = psycopg2.connect(
        host=os.environ["IVR_DSN_HOST"], dbname="ivr_db", user="ivr_ro",
        password=os.environ["IVR_RO_PASSWORD"], sslmode="require", connect_timeout=2)
    try:
        with conn.cursor() as cur:
            cur.execute(sql, params)
            return cur.fetchone()
    finally:
        conn.close()


def agi_set(name, value):
    sys.stdout.write('SET VARIABLE %s "%s"\n' % (name, value))
    sys.stdout.flush()
    sys.stdin.readline()


def main(argv):
    while sys.stdin.readline().strip():
        pass
    nit, pedido = (argv + ["", ""])[:2]
    start = time.monotonic()
    result, estado = lookup(nit, pedido, pg_query)
    elapsed = round((time.monotonic() - start) * 1000, 1)
    agi_set("IVR_RESULT", result)
    agi_set("IVR_ESTADO", estado)
    try:
        with open(LOG_PATH, "a", encoding="utf-8") as log:
            log.write(json.dumps({"result": result, "estado": estado, "ms": elapsed, "ts": time.time()}) + "\n")
    except OSError as exc:
        sys.stderr.write("ivr: log no disponible: %s\n" % exc)


if __name__ == "__main__":
    main(sys.argv[1:])
