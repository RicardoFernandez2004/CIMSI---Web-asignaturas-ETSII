# Configuración del API Gateway (Nginx)

La configuración completa y canónica está en `infra/nginx/nginx.conf`. Ansible la genera en el Nodo 1 desde `infra/ansible/roles/gateway/templates/nginx.conf.j2`.

## Enrutado

| Ruta pública | Destino | Notas |
| :--- | :--- | :--- |
| `/` | `/var/www/html` | SPA React; rutas internas resueltas con `index.html` |
| `/api/auth/` | `192.168.120.58:8001` | Se conserva el prefijo `/api/auth/` |
| `/api/academic/` | `192.168.120.58:8002` | Se conserva el prefijo `/api/academic/` |
| `/api/feedback/` | `192.168.120.58:8003` y `192.168.120.66:8003` | Balanceo con reintento al Nodo 4 |

## Bloques relevantes

> El upstream se genera desde el grupo `feedback_nodes` del inventario de
> Ansible. El siguiente ejemplo muestra los dos nodos actuales; al añadir otro
> host a `[replica]`, la plantilla lo incluye automáticamente.

```nginx
# Balanceo de Feedback entre los nodos del grupo feedback_nodes
upstream feedback_backend {
    server 192.168.120.58:8003 max_fails=3 fail_timeout=10s;
    server 192.168.120.66:8003 max_fails=3 fail_timeout=10s;
}

server {
    listen 80 default_server;
    server_name _;

    root /var/www/html;
    index index.html;

    # SPA React
    location / {
        try_files $uri $uri/ /index.html;
    }

    # Auth: sin barra final en proxy_pass para conservar /api/auth/
    location /api/auth/ {
        proxy_pass http://192.168.120.58:8001;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Academic
    location /api/academic/ {
        proxy_pass http://192.168.120.58:8002;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Feedback con alta disponibilidad
    location /api/feedback/ {
        proxy_pass http://feedback_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        proxy_connect_timeout 3s;
        proxy_read_timeout 10s;
        proxy_next_upstream error timeout http_500 http_502 http_503 http_504;
    }
}
```

> **Importante:** no añadir una barra final a `proxy_pass` en las rutas `/api/...`. Si se añade, Nginx elimina el prefijo y los microservicios FastAPI responden 404 porque exponen `/api/auth/...`, `/api/academic/...` y `/api/feedback/...`.

## Validación

```bash
sudo nginx -t
sudo systemctl reload nginx
curl -o /dev/null -s -w '%{http_code}\n' http://192.168.120.54/api/auth/login
```

El endpoint de login solo admite `POST`, por lo que un `405` confirma que Nginx ha enrutado la petición hasta FastAPI. Un `404` o `502` indica un problema de `proxy_pass` o del backend.
