import sys, time, os
from datetime import datetime
import requests
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

URL = "http://localhost:9090/api/v1/query_range"
MIN = int(sys.argv[1]) if len(sys.argv) > 1 else 30
OUT = "out"
os.makedirs(OUT, exist_ok=True)
NOMBRES = {"192.168.120.54": "MV1", "192.168.120.58": "MV2",
           "192.168.120.62": "MV3", "192.168.120.66": "MV4"}
end = time.time()
start = end - MIN * 60

def grafica(expr, titulo, fichero, ylabel, ymax=None):
    r = requests.get(URL, params={"query": expr, "start": start,
                                  "end": end, "step": 15}).json()
    plt.figure(figsize=(10, 4))
    for s in r["data"]["result"]:
        ip = s["metric"].get("instance", "").split(":")[0]
        xs = [datetime.fromtimestamp(float(t)) for t, _ in s["values"]]
        ys = [float(v) for _, v in s["values"]]
        plt.plot(xs, ys, label=s["metric"].get("mv") or NOMBRES.get(ip, ip))
    plt.title(f"{titulo} (ultimos {MIN} min, {datetime.now():%Y-%m-%d %H:%M})")
    plt.ylabel(ylabel)
    if ymax:
        plt.ylim(0, ymax)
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
        "nodos_up.png", "up", 1.2)
grafica('sum by(instance)(rate(container_cpu_usage_seconds_total{name!=""}[1m]))*100',
        "CPU de contenedores por nodo", "contenedores_cpu.png", "% CPU")
grafica('probe_success{job="health"}', "Estado de las sondas (1=OK, 0=caída)",
        "probe.png", "probe_success", 1.2)
print("ok")