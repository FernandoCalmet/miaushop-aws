"""Sondeo continuo del ALB publico para las pruebas de alta disponibilidad.

Uso: python sondeo.py http://ALB_DNS SEGUNDOS fichero.csv
Cada 0,5 s pide /instancia.json (frontend) y /api/health (backend + RDS) y guarda
la hora, el codigo HTTP y que instancia respondio. Al final imprime un resumen.
"""
import csv, json, sys, time, urllib.request
from collections import Counter

url, dur, out = sys.argv[1].rstrip("/"), float(sys.argv[2]), sys.argv[3]


def get(path):
    try:
        with urllib.request.urlopen(url + path, timeout=3) as r:
            return r.status, json.loads(r.read())
    except urllib.error.HTTPError as e:
        return e.code, {}
    except Exception as e:  # timeout, conexion rechazada...
        return 0, {"error": type(e).__name__}


rows, t0 = [], time.time()
while time.time() - t0 < dur:
    t = time.time()
    sf, f = get("/instancia.json")
    sb, b = get("/api/health")
    rows.append([time.strftime("%H:%M:%S", time.localtime(t)), sf, f.get("instancia", ""), f.get("az", ""),
                 sb, b.get("host", ""), b.get("az", ""), b.get("db_version", b.get("error", ""))])
    time.sleep(max(0, 0.5 - (time.time() - t)))

with open(out, "w", newline="", encoding="utf-8") as fh:
    w = csv.writer(fh)
    w.writerow(["hora", "http_front", "instancia_front", "az_front", "http_api", "host_back", "az_back", "bd"])
    w.writerows(rows)

ok_f = sum(r[1] == 200 for r in rows); ok_b = sum(r[4] == 200 for r in rows)
fail_b = [r[0] for r in rows if r[4] != 200]
print(f"Peticiones: {len(rows)} | frontend OK {ok_f} ({100*ok_f/len(rows):.1f} %) | API OK {ok_b} ({100*ok_b/len(rows):.1f} %)")
if fail_b:
    print(f"Fallos de la API entre {fail_b[0]} y {fail_b[-1]} ({len(fail_b)} peticiones, ~{len(fail_b)*0.5:.0f} s)")
print("Frontend:", dict(Counter(f"{r[2]} ({r[3]})" for r in rows if r[1] == 200)))
print("Backend: ", dict(Counter(f"{r[5]} ({r[6]})" for r in rows if r[4] == 200)))
