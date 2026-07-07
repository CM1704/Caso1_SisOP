# Guía de evidencias — Análisis de Caso #1

Esta guía indica **exactamente qué comandos ejecutar y qué capturar** para demostrar el desarrollo de cada actividad. Guarde las capturas en `Evidencias/` con el nombre sugerido y confírmelas en Git para que queden en el historial del repositorio.

> Preparación (una sola vez):
> ```bash
> bash certs/generar-certificados.sh
> docker compose up -d --build
> docker compose ps
> ```
> 📸 `act0-plataforma-arriba.png` — salida de `docker compose ps` con los 3 contenedores `Up`.

---

## 1. Simulación de un servicio en contenedor

```bash
# Construir la imagen y ejecutar UNA instancia local (como pide la actividad)
docker build -t caso1-web:latest ./app
docker run -d --name demo-web -p 8080:8080 caso1-web:latest
curl http://localhost:8080/
```
📸 `act1-build.png` — salida del `docker build` (capas del Dockerfile).
📸 `act1-curl-local.png` — respuesta HTML del `curl` y/o el navegador en `http://localhost:8080`.

**Aislamiento de procesos (namespaces PID):**
```bash
docker exec demo-web ps aux        # Gunicorn corre como PID 1 dentro del contenedor
ps aux | grep gunicorn             # ...pero en el host tiene otro PID
```
📸 `act1-namespaces-pid.png` — ambas salidas juntas: mismo proceso, distinto PID.

**Aislamiento de memoria (cgroups):**
```bash
docker run -d --name demo-limitada -m 256m caso1-web:latest
docker stats --no-stream demo-web demo-limitada
```
📸 `act1-cgroups-memoria.png` — columna `MEM LIMIT`: una sin límite y otra con 256 MiB impuestos por cgroups.

**Persistencia (el sistema de archivos del contenedor es efímero):**
```bash
docker exec demo-web sh -c 'echo "dato importante" > /tmp/prueba.txt && cat /tmp/prueba.txt'
docker rm -f demo-web
docker run -d --name demo-web -p 8080:8080 caso1-web:latest
docker exec demo-web cat /tmp/prueba.txt      # <- FALLA: el archivo ya no existe
```
```bash
# Con un volumen, el dato SÍ sobrevive al ciclo de vida del contenedor:
docker run -d --name demo-vol -v datos_lab:/datos caso1-web:latest
docker exec demo-vol sh -c 'echo "persistente" > /datos/prueba.txt'
docker rm -f demo-vol
docker run --rm -v datos_lab:/datos caso1-web:latest cat /datos/prueba.txt   # <- "persistente"
```
📸 `act1-persistencia.png` — contraste entre el archivo perdido y el archivo en volumen.

Limpieza: `docker rm -f demo-web demo-limitada 2>/dev/null; docker volume rm datos_lab`

---

## 2. Balanceo de carga

```bash
bash scripts/prueba-balanceo.sh
```
📸 `act2-balanceo-curl.png` — las 10 peticiones alternando `web1`/`web2` y el resumen 5/5.

**En el navegador:** abrir `https://localhost` y dejarla abierta ~20 s (se refresca sola cada 5 s).
📸 `act2-navegador-web1.png` y `act2-navegador-web2.png` — la página con **colores distintos** y la insignia "Atendido por: web1 / web2".

**Página de estadísticas de HAProxy:** `http://localhost:8404/stats` (admin / ulatina2026).
📸 `act2-haproxy-stats.png` — backend `be_web` con `web1` y `web2` en verde y contadores de sesiones repartidos.

---

## 3. Alta disponibilidad

```bash
bash scripts/prueba-failover.sh
```
📸 `act3-failover.png` — salida completa: balanceo normal → web1 caído pero el servicio responde → web1 reintegrado.

```bash
docker compose logs haproxy | grep -Ei "down|up"
```
📸 `act3-logs-haproxy.png` — líneas `Server be_web/web1 is DOWN` y luego `is UP` (health checks en acción).

📸 `act3-stats-down.png` — captura de `:8404/stats` con `web1` en rojo (DOWN) mientras está detenido.

**Opcional (Swarm):** ejecutar los pasos de la sección Swarm del README.
📸 `act3-swarm-servicios.png` — `docker service ls` con `caso1_web 4/4` y luego `6/6` tras el `scale`.

---

## 4. Seguridad

```bash
curl -I http://localhost/                 # 301 Location: https://...
curl -k -I https://localhost/             # 200 + Strict-Transport-Security
curl -sk -o /dev/null -w "%{http_code}\n" https://localhost/interno   # 403 (ACL)
openssl s_client -connect localhost:443 -servername localhost </dev/null 2>/dev/null | openssl x509 -noout -subject -dates
```
📸 `act4-redireccion-hsts.png` — el 301 y el encabezado HSTS.
📸 `act4-acl-403.png` — el 403 de la ruta bloqueada.
📸 `act4-certificado.png` — datos del certificado (subject CN=localhost, vigencia) y/o el candado/advertencia del navegador con el detalle del certificado autofirmado.

---

## 5. Escalabilidad y mantenimiento

📸 `act5-compose.png` — `docker-compose.yml` abierto (orquestación declarativa).
📸 `act5-arquitectura.png` — el diagrama Mermaid renderizado en el README de GitHub.
Opcional Swarm: 📸 `act5-scale.png` — `docker service scale caso1_web=6` y `docker service ls`.

---

## 6. CI/CD (GitHub Actions)

Tras hacer push a `main`, abrir la pestaña **Actions** del repositorio.
📸 `act6-actions-verde.png` — ejecución del workflow "CI - Plataforma Web Escalable" en verde.
📸 `act6-actions-detalle.png` — detalle del job con las 5 pruebas (redirección, Hola Mundo, balanceo, failover, ACL) en check.
📸 `act6-historial-commits.png` — historial de commits del repositorio (muestra el proceso de desarrollo).

---

## 7. Rendimiento (ab y/o JMeter)

**Opción rápida (ab):**
```bash
sudo apt install -y apache2-utils
bash scripts/prueba-rendimiento.sh
```
📸 `act7-ab.png` — comparación Requests/segundo con 2 instancias vs 1 instancia. Copiar los números a la tabla del informe.

**Opción JMeter (sugerida en el caso):**
1. Abrir JMeter → Test Plan → clic derecho → *Add → Threads → Thread Group*: 50 usuarios, ramp-up 10 s, loop 20.
2. *Add → Sampler → HTTP Request*: Protocol `https`, Server `localhost`, Port `443`, Path `/`.
3. *Add → Listener → Summary Report* y *Graph Results*.
4. Ejecutar (▶) y capturar.

📸 `act7-jmeter-summary.png` — Summary Report (throughput, promedio, errores %).

> Nota sobre OTLP/observabilidad: los logs de HAProxy a stdout y la página `/stats` cubren la observabilidad básica del laboratorio; en un entorno real se exportarían métricas y trazas vía OpenTelemetry (OTLP) hacia un backend como Grafana/Jaeger.

---

## Checklist final antes de entregar

- [ ] Todas las capturas en `Evidencias/` y referenciadas en `docs/INFORME.md`
- [ ] Workflow de Actions en verde (badge/captura)
- [ ] Nombre y carné completados en `README.md` y `docs/INFORME.md`
- [ ] Repositorio público **o** profesor agregado como colaborador
- [ ] Tabla de rendimiento del informe completada con sus números reales
