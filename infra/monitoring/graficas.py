import sys, time, os
from datetime import datetime, timedelta
import requests
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.dates as mdates

URL = "http://localhost:9090/api/v1/query_range"
MIN = int(sys.argv[1]) if len(sys.argv) > 1 else 30
OUT = "out"
os.makedirs(OUT, exist_ok=True)

NOMBRES = {"192.168.120.54": "MV1", "192.168.120.58": "MV2",
           "192.168.120.62": "MV3", "192.168.120.66": "MV4"}
ESTILOS = [("-", 3.5), ("--", 2.2), (":", 1.6), ("-.", 1.2)]

end = time.time()
start = end - MIN * 60


def etiqueta(m):
    mv = m.get("mv")
    if not mv:
        inst = m.get("instance", "")
        ip = inst.replace("http://", "").replace("https://", "").split(":")[0].split("/")[0]
        mv = NOMBRES.get(ip, ip)
    partes = [mv]
    if m.get("servicio"):
        partes.append(m["servicio"])
    if m.get("alertname"):
        partes.append(m["alertname"])
    if m.get("alertstate"):
        partes.append(m["alertstate"])
    return " ".join(partes)


def grafica(expr, titulo, fichero, ylabel, ymax=None, ymin=0,
            escalon=False, solapadas=False, step=15, zoom=False, marcas=False):
    r = requests.get(URL, params={"query": expr, "start": start,
                                  "end": end, "step": step}).json()
    series = r["data"]["result"]
    if not series:
        print(f"AVISO: sin datos para {fichero}")
        return
    plt.figure(figsize=(10, 4))
    todos = []
    for i, s in enumerate(sorted(series, key=lambda x: etiqueta(x["metric"]))):
        xs = [datetime.fromtimestamp(float(t)) for t, _ in s["values"]]
        ys = [float(v) for _, v in s["values"]]
        todos += xs
        kw = {}
        if solapadas:
            ls, lw = ESTILOS[i % len(ESTILOS)]
            kw = {"linestyle": ls, "linewidth": lw}
        if marcas:
            kw.update(marker="o", markersize=4)
        if escalon:
            plt.step(xs, ys, where="post", label=etiqueta(s["metric"]), **kw)
        else:
            plt.plot(xs, ys, label=etiqueta(s["metric"]), **kw)
    if zoom and todos:
        plt.xlim(min(todos) - timedelta(seconds=30),
                 max(todos) + timedelta(seconds=30))
        plt.gca().xaxis.set_major_formatter(mdates.DateFormatter("%H:%M:%S"))
    plt.title(f"{titulo} (ultimos {MIN} min, {datetime.now():%Y-%m-%d %H:%M})")
    plt.ylabel(ylabel)
    if ymax is not None:
        plt.ylim(ymin, ymax)
    plt.grid(alpha=0.3)
    plt.legend()
    plt.tight_layout()
    plt.savefig(f"{OUT}/{fichero}", dpi=120)
    plt.close()


grafica('100 - avg by(instance)(rate(node_cpu_seconds_total{mode="idle"}[1m]))*100',
        "CPU por nodo", "cpu.png", "% CPU", 100)

grafica('(1 - node_memory_MemAvailable_bytes/node_memory_MemTotal_bytes)*100',
        "RAM por nodo", "ram.png", "% RAM", 100)

grafica('up{job="nodes"}', "Estado de los nodos (1=UP, 0=DOWN)",
        "nodos_up.png", "up", 1.2, ymin=-0.1, escalon=True, solapadas=True)

grafica('sum by(instance, mv)(rate(container_cpu_usage_seconds_total{name!=""}[1m]))*100',
        "CPU de contenedores por nodo", "contenedores_cpu.png", "% CPU")

grafica('probe_success{job="health"}',
        "Estado de las sondas (1=OK, 0=caida)",
        "probe.png", "probe_success", 1.2, ymin=-0.1,
        escalon=True, solapadas=True, step=5)

grafica('ALERTS{alertname=~"NodoCaido|HealthcheckFalla|CPUAlta|RAMAlta"}',
        "Alertas activas (pending/firing)", "alertas.png", "activa",
        1.5, ymin=0, escalon=True, step=5, zoom=True, marcas=True)

print("ok")