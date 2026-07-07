# Plataforma Web Institucional Escalable con Contenedores

**Universidad Latina de Costa Rica — BISOF-18 Sistemas Operativos II — Análisis de Caso #1**

**Estudiante:** Carlos [Apellidos] · **Carné:** [carné] · **Fecha:** Julio 2026

Plataforma web de alta disponibilidad basada en **Docker**, **HAProxy** y **CI/CD con GitHub Actions**: dos instancias de una aplicación web (Flask + Gunicorn) balanceadas con round-robin, tráfico forzado a **HTTPS**, health checks automáticos y failover comprobado.

---

## Arquitectura

```mermaid
flowchart LR
    U[Usuario / Navegador / curl] -->|"HTTP :80 (301 → HTTPS)"| H
    U -->|HTTPS :443 TLS| H[HAProxy<br/>round-robin + health checks]
    H --> W1[web1<br/>Flask + Gunicorn :8080]
    H --> W2[web2<br/>Flask + Gunicorn :8080]
    U -.->|":8404 /stats (auth)"| H
    subgraph red_interna [Red bridge interna de Docker]
        W1
        W2
    end
```

Solo HAProxy expone puertos al host; las instancias web viven en una red interna aislada.

## Requisitos

- Docker Engine + Docker Compose v2 (probado en WSL2 / Ubuntu)
- `openssl` (para el certificado autofirmado)
- Opcional: `apache2-utils` (comando `ab`) y/o Apache JMeter para pruebas de carga

## Puesta en marcha rápida

```bash
git clone https://github.com/[tu-usuario]/caso1-plataforma-web.git
cd caso1-plataforma-web

# 1. Generar el certificado TLS autofirmado (requisito para HAProxy)
bash certs/generar-certificados.sh

# 2. Construir y levantar toda la plataforma
docker compose up -d --build

# 3. Verificar
docker compose ps
curl -k https://localhost/          # Página Hola Mundo
curl -I http://localhost/           # 301 → https
```

Accesos desde el navegador:

| URL | Descripción |
|---|---|
| `https://localhost` | Página Hola Mundo (aceptar la advertencia del certificado autofirmado). Se refresca cada 5 s y **cambia de color según la instancia** que la atiende. |
| `http://localhost` | Redirige automáticamente a HTTPS (301). |
| `http://localhost:8404/stats` | Estadísticas de HAProxy — usuario `admin`, clave `ulatina2026`. Estado UP/DOWN de cada instancia en vivo. |

## Pruebas incluidas

```bash
bash scripts/prueba-balanceo.sh      # Actividad 2: distribución round-robin
bash scripts/prueba-failover.sh      # Actividad 3: alta disponibilidad
bash scripts/prueba-rendimiento.sh   # Rendimiento con ab (2 vs 1 instancias)
```

## Estructura del repositorio

```
caso1-plataforma-web/
├── app/                        # Aplicación "Hola Mundo" (Actividad 1)
│   ├── app.py                  #   Flask: muestra hostname/instancia + /health
│   ├── Dockerfile              #   Dockerfile básico (usuario no root, Gunicorn)
│   └── requirements.txt
├── haproxy/
│   ├── haproxy.cfg             # Balanceo, health checks, TLS, ACL (Act. 2, 3, 4)
│   └── haproxy-swarm.cfg       # Variante con DNS discovery para Swarm (opcional)
├── certs/
│   └── generar-certificados.sh # Certificado autofirmado (Actividad 4)
├── scripts/                    # Pruebas de balanceo, failover y rendimiento
├── docker-compose.yml          # Orquestación local (Actividad 5)
├── docker-stack.yml            # Despliegue en Docker Swarm (opcional)
├── .github/workflows/ci.yml    # Pipeline CI/CD con pruebas automáticas
└── docs/
    ├── INFORME.md              # Informe de análisis (entregable)
    ├── EVIDENCIAS.md           # Guía paso a paso de capturas
    └── (las capturas están en /Evidencias)
```

## Mapeo con las actividades del caso

| Actividad | Dónde está la implementación | Evidencia |
|---|---|---|
| 1. Servicio en contenedor | `app/Dockerfile`, `app/app.py` | `docs/EVIDENCIAS.md` §1 |
| 2. Balanceo de carga | `haproxy/haproxy.cfg`, `scripts/prueba-balanceo.sh` | §2 |
| 3. Alta disponibilidad | health checks + `scripts/prueba-failover.sh`, Swarm opcional | §3 |
| 4. Seguridad | TLS + redirección 301 + HSTS + ACL + red interna | §4 |
| 5. Escalabilidad y mantenimiento | `docker-compose.yml`, `docker-stack.yml`, informe | §5 |
| CI/CD | `.github/workflows/ci.yml` (pestaña **Actions**) | §6 |

## Docker Swarm (opcional)

```bash
docker swarm init
docker build -t caso1-web:latest ./app
docker stack deploy -c docker-stack.yml caso1
docker service ls
docker service scale caso1_web=6     # escalamiento horizontal en caliente
docker stack rm caso1
```

La configuración `haproxy/haproxy-swarm.cfg` usa `server-template` + el DNS interno de Docker (`127.0.0.11`) para descubrir réplicas automáticamente, siguiendo la referencia sugerida en el caso: [HAProxy on Docker Swarm](https://www.haproxy.com/blog/haproxy-on-docker-swarm-load-balancing-and-dns-service-discovery).

## Documentación

- 📄 [Informe de análisis](docs/INFORME.md) — rendimiento, escalabilidad, seguridad y alta disponibilidad.
- 📸 [Guía de evidencias](docs/EVIDENCIAS.md) — comandos exactos y qué capturar en cada actividad.
