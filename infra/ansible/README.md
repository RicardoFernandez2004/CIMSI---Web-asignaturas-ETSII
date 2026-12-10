# Despliegue Ansible del clúster CIMSI

Este directorio contiene el despliegue automatizado de los cinco nodos. **Ansible se ejecuta en el Nodo 1** (`192.168.120.54`), no desde una máquina externa.

## Ficheros

| Fichero | Función |
| :--- | :--- |
| `inventory.ini` | Nodo 1 local + Nodos 2–5 por SSH |
| `site.yml` | Playbook principal (common → database → backend → replica → gateway) |
| `group_vars/all.yml` | IPs, puertos y nombres de BBDD |
| `roles/` | Roles idempotentes de cada capa |
| `cloud-init/nodo1.yaml` | Bootstrap del gateway/controlador |
| `cloud-init/common.yaml` | Base común de los Nodos 2–5 |
| `bootstrap-nodo1.sh` | Instala Ansible, genera secretos y lanza `site.yml` |
| `requirements.yml` | Colecciones `ansible.posix` y `community.general` |

## 1. Claves SSH

```bash
ssh-keygen -t ed25519 -C "cimsi-deploy" -f ~/.ssh/cimsi-deploy -N ""
```

* `~/.ssh/cimsi-deploy.pub` se copia en `common.yaml` (Nodos 2–5) y, opcionalmente, en `nodo1.yaml`.
* `~/.ssh/cimsi-deploy` (privada) se copia **solo** en `nodo1.yaml`, dentro de `write_files`.
* La clave pública del administrador se copia en ambos cloud-init para acceso manual.

Al pegar la clave privada en YAML, todas las líneas deben llevar la misma indentación que el bloque `content: |` (6 espacios).

## 2. Cloud-init

Sustituye los marcadores de `cloud-init/nodo1.yaml` y `cloud-init/common.yaml`. Después:

1. Crea las cinco VM en Proxmox con cloud-init e IPs fijas.
2. Asigna `common.yaml` a los Nodos 2–5.
3. Asigna `nodo1.yaml` al Nodo 1.
4. Arranca primero los Nodos 2–5 y después el Nodo 1.

El Nodo 1 clona el repositorio y ejecuta `bootstrap-nodo1.sh` automáticamente.

> El cloud-init clona la rama `main`. Antes de desplegar, integra los cambios en `main` o ajusta `REPO_BRANCH` en `bootstrap-nodo1.sh`.

## 3. Secretos

El bootstrap genera:

* `/etc/cimsi/secrets.yml` — `secret_key` y `postgres_password`, cifrado con Ansible Vault.
* `/etc/cimsi/vault-pass` — contraseña del vault, modo `0600`.

No se guardan en el repositorio. Si hay que rotar un secreto:

```bash
sudo /opt/cimsi-ansible/bin/ansible-vault edit \
  --vault-password-file /etc/cimsi/vault-pass \
  /etc/cimsi/secrets.yml
```

Después, vuelve a ejecutar el playbook.

## 4. Ejecución

Automática (recomendada):

```bash
sudo /opt/cimsi/infra/ansible/bootstrap-nodo1.sh
```

Manual:

```bash
sudo /opt/cimsi-ansible/bin/ansible-playbook \
  -i /opt/cimsi/infra/ansible/inventory.ini \
  /opt/cimsi/infra/ansible/site.yml \
  -e @/etc/cimsi/secrets.yml \
  --vault-password-file /etc/cimsi/vault-pass
```

Comprobar sintaxis antes de ejecutar:

```bash
sudo /opt/cimsi-ansible/bin/ansible-playbook \
  -i /opt/cimsi/infra/ansible/inventory.ini \
  /opt/cimsi/infra/ansible/site.yml \
  --syntax-check
```

## 5. Verificación

```bash
curl -I http://192.168.120.54/
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/auth/login
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/academic/subjects
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/feedback/reviews
```

Los endpoints de API deben devolver `200`, `401`, `403`, `405` o `422`; un `404` o `502` indica un fallo de enrutado.

## 6. Notas

* El rol `common` sincroniza el repositorio desde el Nodo 1 a los Nodos 2–5 con `ansible.posix.synchronize`; por eso `rsync` debe estar instalado (lo hace el propio rol).
* El rol `database` valida que existan las tablas `users`, `subjects` y `reviews` antes de continuar.
* El rol `backend` espera a que `/docs` responda en los tres puertos del Nodo 2 (el backend de esta rama no expone `/health`).
* El rol `gateway` compila el frontend con Node 22 en un contenedor y publica `dist/` en `/var/www/html`.
* El Nodo 5 recibe el rol `common`; la suite de capturas con Firefox/Playwright se integrará desde su rama correspondiente.
* Si cambias los scripts SQL de `backend/init-scripts/`, los volúmenes existentes no se reinicializan. Usa `docker compose ... down -v` en el Nodo 3 antes de volver a desplegar.

## 7. Escalado horizontal del servicio Feedback (M10)

El upstream de Nginx no está escrito a mano: se genera desde el grupo
`feedback_nodes` del inventario. Ese grupo agrupa `backend` y `replica`, de modo
que cualquier nodo que se añada a `[replica]` entra automáticamente en:

* el upstream `feedback_backend` de `nginx.conf`;
* las reglas UFW de la MV3 para acceder a PostgreSQL;
* el despliegue del contenedor `feedback-service` mediante el rol `replica`.

Procedimiento para añadir un nodo nuevo (por ejemplo, `192.168.120.74`):

1. Crear la VM con el cloud-init `cloud-init/common.yaml` y la clave pública de
   despliegue. Comprobar que responde por SSH desde el Nodo 1.
2. Añadir el host a `[replica]` en `inventory.ini`:

   ```ini
   [replica]
   mv4 ansible_host=192.168.120.66
   mv6 ansible_host=192.168.120.74
   ```

3. Ejecutar el playbook desde el Nodo 1:

   ```bash
   sudo /opt/cimsi-ansible/bin/ansible-playbook \
     -i /opt/cimsi/infra/ansible/inventory.ini \
     /opt/cimsi/infra/ansible/site.yml \
     -e @/etc/cimsi/secrets.yml \
     --vault-password-file /etc/cimsi/vault-pass
   ```

4. Verificar en el nodo nuevo:

   ```bash
   docker compose --env-file /opt/cimsi/infra/.env \
     -f /opt/cimsi/infra/docker-compose.yml ps
   curl -I http://127.0.0.1:8003/docs
   ```

5. Verificar en el Nodo 1 que el upstream contiene el nodo nuevo y que el
   gateway sigue respondiendo:

   ```bash
   sudo nginx -T | sed -n '/upstream feedback_backend/,/}/p'
   curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/feedback/reviews
   ```

6. Añadir el nodo a la monitorización (responsable de M9): desplegar
   `infra/monitoring/agents-compose.yml` en la VM nueva y añadir sus targets de
   node-exporter (9100), cAdvisor (8080) y sonda `/docs` a
   `infra/monitoring/prometheus/prometheus.yml`. El escalado de Nginx y UFW no
   depende de este paso, pero sin él el nodo no aparece en Prometheus.

Para retirar un nodo, elimínalo de `[replica]`, vuelve a ejecutar `site.yml` y
detén sus contenedores. El gateway regenera la configuración sin el nodo.

> Alcance actual: el escalado automático cubre el Feedback Service. Auth y
> Academic siguen siendo instancias únicas en el Nodo 2; para replicarlos haría
> falta añadir sus propios bloques `upstream` y roles de despliegue.

## 8. Pruebas de carga y caída (M11)

Los scripts están en `infra/tests/`:

```bash
# Carga con Apache Bench (1000 peticiones, 50 concurrentes)
./infra/tests/loadtest.sh

# Simulacro de caída de la MV2 (pide confirmación)
./infra/tests/failover-test.sh
./infra/tests/failover-test.sh --yes
```

El resultado de Apache Bench se guarda en `./resultados/` y el simulacro de
caída restaura el contenedor automáticamente al terminar. Las métricas de CPU,
RAM y sondas se consultan en Prometheus; `infra/monitoring/graficas.py` genera
las gráficas para la memoria.
