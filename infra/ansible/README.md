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
