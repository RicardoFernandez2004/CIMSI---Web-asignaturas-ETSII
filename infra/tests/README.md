# Pruebas de carga y resiliencia (M11)

Scripts de apoyo para las pruebas de la memoria. Se ejecutan desde el Nodo 1,
que es el único con acceso HTTP al gateway y con clave SSH hacia la MV2.

## 1. Prueba de carga con Apache Bench

```bash
./infra/tests/loadtest.sh
```

Por defecto lanza 1000 peticiones con concurrencia 50 contra
`http://192.168.120.54/api/feedback/reviews`. El resultado se guarda en
`./resultados/ab_AAAAAMMDD_HHMMSS.txt`.

Parámetros habituales:

```bash
REQUESTS=2000 CONCURRENCY=100 ./infra/tests/loadtest.sh
AUTH_TOKEN="$TOKEN" ./infra/tests/loadtest.sh
BASE_URL=http://192.168.120.54 ENDPOINT=/api/academic/subjects ./infra/tests/loadtest.sh
```

Sin token, un endpoint protegido devuelve `401`, lo que sigue demostrando que
Nginx y FastAPI están disponibles. Para medir el flujo autenticado completo hay
que pasar un JWT válido en `AUTH_TOKEN`.

## 2. Simulacro de caída de la MV2

```bash
./infra/tests/failover-test.sh
```

El script muestra primero qué va a hacer y no detiene nada hasta que se ejecuta
con `--yes`:

```bash
./infra/tests/failover-test.sh --yes
```

Durante la parada del contenedor `feedback-service` de la MV2 lanza peticiones
al gateway y comprueba que no aparecen `502` ni `504`. Al terminar, o si el
script falla, vuelve a arrancar el contenedor mediante un `trap`.

Variables útiles:

```bash
REQUESTS=200 INTERVAL=0.1 ./infra/tests/failover-test.sh --yes
GATEWAY_URL=http://192.168.120.54 MV2_HOST=192.168.120.58 ./infra/tests/failover-test.sh --yes
```

## 3. Evidencias para la memoria

Mientras se ejecutan los scripts, Prometheus debe estar recogiendo métricas de
los cuatro nodos. Las gráficas se generan con:

```bash
python3 infra/monitoring/graficas.py 30
```

Las capturas resultantes (`cpu.png`, `ram.png`, `nodos.png`, etc.) se adjuntan
junto al fichero de Apache Bench y a la salida del simulacro de caída.
