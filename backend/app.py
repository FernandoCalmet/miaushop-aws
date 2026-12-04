import os, socket
import pymysql
from flask import Flask, jsonify, request

app = Flask(__name__)

DB = dict(
    host=os.environ["DB_HOST"],
    user=os.environ["DB_USER"],
    password=os.environ["DB_PASS"],
    database=os.environ.get("DB_NAME", "miaushop"),
    charset="utf8mb4",
    connect_timeout=5,
    cursorclass=pymysql.cursors.DictCursor,
    autocommit=True,
)
AZ = os.environ.get("AZ", "?")


def conn():
    return pymysql.connect(**DB)


@app.get("/api/ping")
def ping():
    # Comprobacion de salud del balanceador: no depende de la base de datos
    return jsonify(status="ok", host=socket.gethostname(), az=AZ)


@app.get("/api/health")
def health():
    with conn() as c, c.cursor() as cur:
        cur.execute("SELECT VERSION() AS v")
        v = cur.fetchone()["v"]
    return jsonify(status="ok", host=socket.gethostname(), az=AZ, db_version=v)


@app.get("/api/productos")
def productos():
    with conn() as c, c.cursor() as cur:
        cur.execute("SELECT id, nombre, descripcion, precio, icono FROM productos ORDER BY id")
        rows = cur.fetchall()
    for r in rows:
        r["precio"] = float(r["precio"])
    return jsonify(rows)


@app.post("/api/contacto")
def contacto():
    d = request.get_json(force=True)
    with conn() as c, c.cursor() as cur:
        cur.execute(
            "INSERT INTO contactos (nombre, email, mensaje) VALUES (%s,%s,%s)",
            (d.get("nombre", "")[:100], d.get("email", "")[:150], d.get("mensaje", "")),
        )
    return jsonify(ok=True), 201


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
