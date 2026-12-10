# Infraestructura Base, Red y API Gateway (Pareja 1)

## 1. Inventario de Máquinas Virtuales (Subred `192.168.120.0/24`)

| Nodo | Hostname | IP privada | Rol / Servicios | Puertos de entrada (`ufw`) |
| :--- | :--- | :--- | :--- | :--- |
| **Nodo 1** | `nodo1` | `192.168.120.54` | API Gateway Nginx, frontend React y **controlador Ansible** | `22` (solo subred), `80`, `443` |
| **Nodo 2** | `nodo2` | `192.168.120.58` | Backend principal FastAPI: Auth (8001), Academic (8002), Feedback (8003) | `22` (solo Nodo 1), `8001:8003` (solo Nodo 1) |
| **Nodo 3** | `nodo3` | `192.168.120.62` | Persistencia PostgreSQL: `auth-db` (5432), `academic-db` (5433), `feedback-db` (5434) | `22` (solo Nodo 1), `5432:5434` (solo Nodos 2 y 4) |
| **Nodo 4** | `nodo4` | `192.168.120.66` | Réplica de Feedback / alta disponibilidad (M11) | `22` (solo Nodo 1), `8003` (solo Nodo 1) |
| **Nodo 5** | `nodo5` | `192.168.120.70` | Reservado para QA con Firefox/Playwright; la suite se integra desde la rama de QA | `22` (solo Nodo 1) |

> El Nodo 5 no ejecuta monitorización. El stack de monitorización existente en `infra/monitoring/` se mantiene separado.

---

## 2. Aprovisionamiento base con cloud-init

Los ficheros de cloud-init están en `infra/ansible/cloud-init/`:

* `nodo1.yaml`: crea el usuario `cimsi`, instala dependencias, escribe la clave privada de despliegue en `/etc/cimsi/deploy_key`, clona el repositorio y ejecuta `bootstrap-nodo1.sh`.
* `common.yaml`: crea el usuario `cimsi` en los Nodos 2–5 y autoriza la clave pública de despliegue.

Antes de adjuntarlos en Proxmox hay que sustituir los marcadores `<CLAVE_PUBLICA_ADMIN>`, `<CLAVE_PUBLICA_DEPLOY>` y `<CLAVE_PRIVADA_DEPLOY_ED25519>`.

### Claves SSH

```bash
ssh-keygen -t ed25519 -C "cimsi-deploy" -f ~/.ssh/cimsi-deploy -N ""
```

* Clave pública de despliegue → `common.yaml` (Nodos 2–5) y `nodo1.yaml` (por comodidad, para el administrador).
* Clave privada de despliegue → solo en `nodo1.yaml`; Ansible la usa desde `/etc/cimsi/deploy_key`.
* Clave pública del administrador → ambos cloud-init, para acceso manual de soporte.

El usuario `cimsi` tiene `sudo` sin contraseña y `ssh_pwauth: false`.

### Orden de arranque

1. Nodos 2, 3, 4 y 5.
2. Nodo 1 cuando los anteriores respondan por SSH.

El bootstrap del Nodo 1 espera a `192.168.120.58`, `.62`, `.66` y `.70` antes de ejecutar Ansible.

---

## 3. Ansible: controlador en el Nodo 1

El playbook **no se ejecuta desde una máquina externa**. El Nodo 1 se gestiona con `ansible_connection=local` y accede por SSH a los demás nodos con `/etc/cimsi/deploy_key`.

```text
Nodo 1 (ansible-playbook)
   ├── localhost  → gateway + frontend
   ├── .58        → backend
   ├── .62        → PostgreSQL
   ├── .66        → réplica Feedback
   └── .70        → preparación base para QA (rol common)
```

### Bootstrap automático

`bootstrap-nodo1.sh` realiza estas tareas:

1. Instala `ansible-core` 2.17–2.18 en `/opt/cimsi-ansible`.
2. Clona o actualiza el repositorio en `/opt/cimsi`.
3. Genera `/etc/cimsi/secrets.yml` cifrado con Ansible Vault.
4. Genera `/etc/cimsi/vault-pass` (modo `0600`).
5. Instala las colecciones `ansible.posix` y `community.general`.
6. Espera a los Nodos 2–5 y ejecuta `site.yml` con hasta 3 intentos.

Log: `/var/log/cimsi-bootstrap.log`.

Ejecución manual:

```bash
sudo /opt/cimsi/infra/ansible/bootstrap-nodo1.sh
```

O directamente:

```bash
sudo /opt/cimsi-ansible/bin/ansible-playbook \
  -i /opt/cimsi/infra/ansible/inventory.ini \
  /opt/cimsi/infra/ansible/site.yml \
  -e @/etc/cimsi/secrets.yml \
  --vault-password-file /etc/cimsi/vault-pass
```

### Roles de `site.yml`

| Orden | Play | Rol | Función |
| :--- | :--- | :--- | :--- |
| 1 | `cluster_nodes` | `common` | Docker, usuario, repositorio, UFW y sincronización del código |
| 2 | `persistencia` | `database` | Despliega las tres bases PostgreSQL y valida los esquemas |
| 3 | `backend` | `backend` | Construye y arranca Auth, Academic y Feedback |
| 4 | `replica` | `replica` | Arranca la réplica de Feedback en el Nodo 4 |
| 5 | `gateway` | `gateway` | Compila React, publica estáticos y configura Nginx |

El Nodo 5 recibe el rol `common` (Docker, usuario, SSH y UFW). La suite de capturas con Firefox/Playwright se integrará desde su rama correspondiente.

El playbook es idempotente en lo esencial: los contenedores se recrean solo cuando cambia su configuración o su imagen, y las tareas de verificación (`/docs`, esquemas SQL y enrutado del gateway) fallan si el despliegue no está sano.

---

## 4. Cortafuegos (`ufw`)

Las reglas las aplica el rol `common`. Equivalentes manuales:

### Nodo 1 (gateway)

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 192.168.120.0/24 to any port 22 proto tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw --force enable
```

### Nodos 2 y 4 (backend y réplica)

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 192.168.120.54 to any port 22 proto tcp
sudo ufw allow from 192.168.120.54 to any port 8001:8003 proto tcp
sudo ufw --force enable
```

### Nodo 3 (PostgreSQL)

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 192.168.120.54 to any port 22 proto tcp
sudo ufw allow from 192.168.120.58 to any port 5432:5434 proto tcp
sudo ufw allow from 192.168.120.66 to any port 5432:5434 proto tcp
sudo ufw --force enable
```

> El rol `common` recorre el grupo `feedback_nodes` del inventario, por lo que
> cualquier réplica nueva recibe automáticamente su regla de acceso a PostgreSQL.

### Nodo 5 (QA)

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow from 192.168.120.54 to any port 22 proto tcp
sudo ufw --force enable
```

---

## 5. API Gateway (Nginx en Nodo 1)

* **Instalación:** la realiza el rol `gateway` (`apt install nginx`).
* **Configuración completa:** `/etc/nginx/nginx.conf`, generada desde `infra/ansible/roles/gateway/templates/nginx.conf.j2`. La copia de referencia está en `infra/nginx/nginx.conf`.
* **Frontend:** `/var/www/html` (build de Vite publicado por Ansible).
* **Rutas API:** se conserva el prefijo `/api/...` al reenviar; por eso `proxy_pass` no lleva barra final.
* **Feedback:** `upstream feedback_backend` generado desde el grupo `feedback_nodes` (Nodo 2 y Nodo 4 en la actualidad); `proxy_next_upstream` reintenta ante error o timeout. Al añadir un host a `[replica]`, la plantilla lo incluye sin editar Nginx a mano.

Validación:

```bash
sudo nginx -t
sudo systemctl reload nginx
curl -I http://192.168.120.54/
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/auth/login
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/academic/subjects
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/feedback/reviews
```

Los endpoints de API deben devolver `200`, `401`, `403`, `405` o `422`. Un `404` o `502` indica que Nginx no está enrutando correctamente.

---

## 6. Verificación del despliegue

En el Nodo 1:

```bash
docker compose --env-file /opt/cimsi/infra/.env -f /opt/cimsi/infra/docker-compose.yml ps
```

En el Nodo 3:

```bash
docker exec auth-db psql -U cimsi_user -d auth_db -tAc "SELECT email, role FROM users ORDER BY email"
docker exec academic-db psql -U cimsi_user -d academic_db -tAc "SELECT count(*) FROM subjects"
docker exec feedback-db psql -U cimsi_user -d feedback_db -tAc "SELECT count(*) FROM reviews"
```

El Nodo 5 queda preparado con Docker y las reglas de red. Las capturas con Firefox/Playwright se añadirán cuando se integre la suite de QA.

---

## 7. Resolución de problemas habituales

| Síntoma | Causa probable | Solución |
| :--- | :--- | :--- |
| `Missing POSTGRES_PASSWORD` o `SECRET_KEY` en Compose | No existe `infra/.env` o faltan variables | Copiar `infra/.env.example` y rellenar los secretos |
| Los usuarios demo no existen | El volumen de PostgreSQL ya estaba creado | `docker compose ... down -v` y volver a desplegar |
| Nginx devuelve 404 en `/api/...` | `proxy_pass` con barra final elimina el prefijo | Mantener `proxy_pass http://host:puerto;` sin barra final |
| El bootstrap no conecta por SSH | Clave privada incorrecta o peers aún arrancando | Revisar `/etc/cimsi/deploy_key`, claves públicas de `common.yaml` y el log |
| `ansible-playbook` no encuentra colecciones | No se ejecutó `ansible-galaxy collection install` | Ejecutar el bootstrap o instalar `requirements.yml` |
