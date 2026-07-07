# Informe — Análisis de Caso #1
## Plataforma Web Institucional Escalable con Contenedores

**Universidad Latina de Costa Rica**
**BISOF-18 Sistemas Operativos II**
**Estudiante:** Carlos [Apellidos] — Carné: [carné]
**Fecha:** Julio 2026
**Repositorio:** https://github.com/[tu-usuario]/caso1-plataforma-web

---

## 1. Introducción

Este informe documenta el diseño, la implementación y el análisis de una plataforma web institucional escalable basada en contenedores Docker, balanceo de carga con HAProxy y automatización CI/CD con GitHub Actions. El objetivo es demostrar, sobre un servicio web real, cómo los conceptos de sistemas operativos (procesos, aislamiento, memoria, redes) se integran en una arquitectura distribuida con alta disponibilidad, seguridad y capacidad de crecimiento horizontal, tal como lo requiere la infraestructura moderna que la Universidad Latina implementa para sitios en Python, NodeJS, Drupal y WordPress.

## 2. Arquitectura de la solución

La plataforma se compone de tres contenedores orquestados con Docker Compose sobre una red bridge interna:

- **web1 y web2:** dos instancias idénticas de una aplicación "Hola Mundo" en Python (Flask servido por Gunicorn con 2 workers cada una). Cada instancia expone el puerto interno 8080 únicamente dentro de la red de Docker y reporta su identidad (hostname e instancia) en la página y en el encabezado HTTP `X-Servidor`, lo que hace observable el balanceo. Incluyen un endpoint `/health` para los chequeos de salud.
- **haproxy (balanceador):** único punto de entrada. Publica los puertos 80 (solo redirección a HTTPS), 443 (TLS) y 8404 (página de estadísticas protegida con autenticación). Distribuye el tráfico con el algoritmo *round-robin* y vigila ambas instancias con health checks HTTP cada 2 segundos.

[CAPTURA: act5-arquitectura.png — diagrama de arquitectura]

Esta topología reproduce, a escala de laboratorio, el patrón estándar de las plataformas institucionales: un balanceador frontal que terminan TLS y N réplicas sin estado detrás.

## 3. Desarrollo y análisis por actividad

### 3.1 Servicio en contenedor (aislamiento del sistema operativo)

La aplicación se containerizó con un Dockerfile básico sobre `python:3.12-slim`, siguiendo buenas prácticas: instalación de dependencias en capa separada (aprovecha la caché de imágenes), usuario no privilegiado (`appuser`) y Gunicorn como servidor WSGI.

Las pruebas de aislamiento evidenciaron los mecanismos del kernel de Linux sobre los que se apoya Docker:

- **Namespaces (PID):** dentro del contenedor, Gunicorn se observa como PID 1 con `docker exec demo-web ps aux`; en el host, el mismo proceso tiene un PID distinto. El contenedor solo "ve" sus propios procesos: es un espacio de nombres de procesos independiente, no una máquina virtual. [CAPTURA: act1-namespaces-pid.png]
- **Cgroups (memoria):** al ejecutar una instancia con `-m 256m`, `docker stats` muestra el límite impuesto por el grupo de control, mientras la instancia sin límite puede usar la memoria del host. Los cgroups permiten al kernel repartir CPU y memoria entre contenedores de forma controlada. [CAPTURA: act1-cgroups-memoria.png]
- **Persistencia:** el sistema de archivos del contenedor es efímero: un archivo creado en `/tmp` desaparece al recrear el contenedor. Con un volumen (`-v datos_lab:/datos`) el dato sobrevive al ciclo de vida del contenedor, lo que fundamenta el uso de volúmenes (locales o NFS) y respaldos automáticos para datos reales. [CAPTURA: act1-persistencia.png]

### 3.2 Balanceo de carga

HAProxy se configuró con `balance roundrobin` y `option http-server-close`, de modo que cada petición HTTP se balancea de forma independiente. La prueba con 10 peticiones `curl` mostró una distribución exacta 5/5 entre `web1` y `web2`, y en el navegador la página alterna de color e identidad en cada refresco. [CAPTURAS: act2-balanceo-curl.png, act2-navegador-web1.png, act2-navegador-web2.png, act2-haproxy-stats.png]

Análisis de los principales algoritmos de balanceo disponibles y cuándo conviene cada uno:

| Algoritmo | Funcionamiento | Uso típico |
|---|---|---|
| `roundrobin` | Turnos secuenciales, respeta pesos | Instancias homogéneas sin estado (nuestro caso) |
| `leastconn` | Envía al servidor con menos conexiones activas | Sesiones largas o de duración variable (APIs, WebSocket) |
| `source` | Hash de la IP de origen | "Afinidad" de sesión sin cookies (apps con estado) |
| `uri` | Hash de la URI solicitada | Mejorar aciertos de caché por contenido |
| `static-rr` | Round-robin sin ajuste dinámico de pesos | Escenarios totalmente estáticos |

Para una aplicación sin estado como la del caso, *round-robin* maximiza la uniformidad de la carga; si la plataforma alojara sesiones en memoria (por ejemplo, un WordPress sin sesiones compartidas), se requeriría `source` o *sticky sessions* con cookies.

### 3.3 Alta disponibilidad

Se simuló la falla de una instancia con `docker stop web1`. Los health checks (`inter 2s fall 2 rise 2`) marcaron el servidor como DOWN en ~4 segundos y HAProxy continuó atendiendo el 100 % de las peticiones con `web2`, sin errores visibles para el usuario. Al reiniciar `web1`, dos chequeos exitosos bastaron para reintegrarlo automáticamente al balanceo. [CAPTURAS: act3-failover.png, act3-logs-haproxy.png, act3-stats-down.png]

Elementos de la configuración que sostienen la disponibilidad:

- `option httpchk GET /health`: la salud se mide a nivel de aplicación (no solo de TCP), por lo que un proceso "colgado" también se detecta.
- `option redispatch` y `retries 3`: una conexión que falla a mitad de camino se reintenta contra otro servidor sano.
- **Descubrimiento por DNS** (`resolvers` apuntando al DNS embebido de Docker, `127.0.0.11`): HAProxy re-resuelve `web1`/`web2` en tiempo de ejecución, de modo que si un contenedor se recrea con otra IP se reintegra automáticamente, y el balanceador puede arrancar aunque una instancia aún no exista (`init-addr libc,none`).
- `restart: unless-stopped` en Compose: el propio Docker relanza contenedores caídos.

**Punto único de falla restante:** el balanceador. En producción se elimina con una pareja de HAProxy en activo-pasivo compartiendo una IP virtual mediante Keepalived (VRRP), o delegando la entrada a un balanceador administrado. De manera opcional se desplegó la variante con **Docker Swarm** (`docker-stack.yml` + `haproxy-swarm.cfg`), donde el descubrimiento de réplicas es automático vía el DNS interno de Docker (`server-template` + resolver `127.0.0.11`) y el orquestador recrea por sí mismo las réplicas que mueran (`restart_policy: on-failure`). [CAPTURA: act3-swarm-servicios.png]

### 3.4 Seguridad

Medidas implementadas y su justificación:

1. **TLS en el borde:** HAProxy termina HTTPS en el puerto 443 con un certificado autofirmado generado con OpenSSL (en producción se usaría Let's Encrypt con renovación automática). [CAPTURA: act4-certificado.png]
2. **Redirección forzada 301 + HSTS:** todo el tráfico del puerto 80 se redirige a HTTPS y el encabezado `Strict-Transport-Security` indica al navegador no volver a usar HTTP. [CAPTURA: act4-redireccion-hsts.png]
3. **Control de acceso (ACL):** la ruta `/interno` se bloquea con `http-request deny` (403), demostrando filtrado a nivel de aplicación; la página de estadísticas exige autenticación básica. [CAPTURA: act4-acl-403.png]
4. **Reducción de superficie de ataque:** las instancias web no publican puertos al host; solo son alcanzables a través del balanceador dentro de la red bridge interna. Además, el proceso de la aplicación corre como usuario no root.

**Riesgos del HTTP plano:** sin cifrado, cualquier intermediario en la red (Wi-Fi compartida, un ISP, un atacante en la LAN con un sniffer como Wireshark) puede leer credenciales, cookies de sesión y datos personales, o modificar las respuestas (ataques *man-in-the-middle*, inyección de contenido). Para una plataforma institucional que gestiona información de estudiantes, HTTPS no es opcional: es requisito de confidencialidad e integridad.

**Firewalls:** en el host, un firewall como `ufw` debería permitir únicamente 80/443 (y 22 restringido para administración), bloqueando el 8404 hacia el exterior. Cabe una advertencia práctica importante: Docker manipula directamente `iptables`, por lo que los puertos publicados con `-p` pueden eludir reglas de `ufw`; la publicación de puertos debe limitarse a interfaces específicas (por ejemplo `127.0.0.1:8404:8404`) o gestionarse con la cadena `DOCKER-USER`.

### 3.5 Escalabilidad y mantenimiento

La aplicación del laboratorio es *sin estado*, por lo que escala horizontalmente con solo añadir réplicas: en Swarm, `docker service scale caso1_web=6` incorpora nuevas instancias que HAProxy descubre vía DNS sin editar configuración. [CAPTURA: act5-scale.png]

**Comparación con sitios reales en Drupal/WordPress:** un CMS es *con estado*: base de datos, archivos subidos (`wp-content/uploads`), sesiones y cachés. Escalarlo horizontalmente exige externalizar ese estado: base de datos en un servicio dedicado o clúster con réplicas, archivos compartidos en volúmenes NFS u object storage, caché centralizada (Redis/Memcached) y, con frecuencia, un CDN al frente. La lección del caso es directa: cuanto más estado se saca de la aplicación, más barato y seguro es escalarla. Por eso las plataformas institucionales modernas separan capa web (réplicas efímeras en contenedores) de capa de datos (servicios persistentes con respaldos automáticos).

**Mantenimiento:** la definición declarativa en `docker-compose.yml`/`docker-stack.yml` hace la infraestructura reproducible y versionada en Git. Las actualizaciones pueden aplicarse de forma continua (*rolling updates*: `update_config: parallelism 1, delay 5s` en Swarm) sin ventana de corte, porque siempre queda al menos una réplica sirviendo tráfico.

### 3.6 Automatización CI/CD

El repositorio incluye un pipeline de GitHub Actions que, en cada `push`, genera los certificados, construye las imágenes, levanta la plataforma completa y ejecuta cinco pruebas automáticas: redirección HTTP→HTTPS, respuesta "Hola Mundo", balanceo efectivo entre ≥2 instancias, supervivencia del servicio ante la caída de `web1` (failover) y bloqueo 403 de la ACL. Un fallo en cualquiera de ellas detiene el pipeline y adjunta los logs de HAProxy para diagnóstico. Esto convierte los criterios del caso en verificaciones ejecutables: la ejecución verde en la pestaña Actions es evidencia reproducible de que la plataforma cumple sus garantías. [CAPTURAS: act6-actions-verde.png, act6-actions-detalle.png]

## 4. Análisis de rendimiento

Metodología: pruebas de carga con Apache Bench (500 peticiones, concurrencia 25) contra `https://localhost/`, comparando la plataforma con ambas instancias activas frente a una sola instancia (complementable con JMeter usando 50 hilos × 20 iteraciones, según la sugerencia del caso).

| Métrica | 2 instancias | 1 instancia | Observación |
|---|---|---|---|
| Peticiones/segundo | [completar] | [completar] | |
| Tiempo medio por petición (ms) | [completar] | [completar] | |
| Peticiones fallidas | [completar] | [completar] | |
| Transferencia (KB/s) | [completar] | [completar] | |

[CAPTURAS: act7-ab.png y/o act7-jmeter-summary.png]

Interpretación esperada: con dos instancias, el throughput agregado aumenta y la latencia bajo concurrencia se reduce, porque las 25 conexiones simultáneas se reparten entre 4 workers de Gunicorn (2 por instancia) en lugar de 2. En cargas ligeras la diferencia puede ser pequeña (el costo del TLS y del salto por el proxy domina); el beneficio del balanceo se manifiesta al crecer la concurrencia y, sobre todo, en la disponibilidad. Para observabilidad continua en producción, las métricas de HAProxy y de la aplicación se exportarían vía OpenTelemetry (OTLP) hacia un backend de monitoreo.

## 5. Objetivos de aprendizaje alcanzados

| Categoría | Antes | Ahora (evidencia en este caso) |
|---|---|---|
| Sockets/HTTP | Conceptual | Servicio HTTP real en contenedor, expuesto y consumido con curl/navegador |
| Puertos | Teoría | Mapeos reales (`-p 8080:8080`, `80:80`, `443:443`) y puertos internos no publicados |
| Concurrencia | Threads | Workers de Gunicorn × múltiples instancias tras un balanceador |
| SO y procesos | Local | Namespaces PID, cgroups de memoria y PID 1 dentro del contenedor |
| Seguridad | Conceptual | TLS, redirección 301, HSTS, ACL 403, autenticación en /stats, usuario no root, CI |
| Disponibilidad | Un solo punto de fallo | Failover real con health checks y redispatch; Keepalived analizado |
| Escalabilidad | No aplicable | Réplicas horizontales y `docker service scale` en Swarm |
| Persistencia | Inexistente | Contraste efímero vs. volúmenes; NFS/backups discutidos |

## 6. Conclusiones

1. Los contenedores no son máquinas virtuales: son procesos aislados con namespaces y cgroups del kernel, lo que explica su bajo costo y su arranque casi inmediato, y por qué una plataforma puede multiplicar instancias en segundos.
2. La alta disponibilidad es una propiedad de la arquitectura, no de un servidor: health checks agresivos, más de una réplica y un balanceador que redistribuye convierten la falla de una instancia en un evento invisible para el usuario.
3. La seguridad debe aplicarse por capas: cifrado en tránsito, redirección forzada, ACLs, mínima exposición de puertos y mínimo privilegio dentro del contenedor; el HTTP plano es inaceptable para servicios institucionales.
4. El estado es el verdadero límite de la escalabilidad: la aplicación sin estado escaló sin fricción, mientras que un CMS real exige externalizar datos, archivos y caché antes de crecer horizontalmente.
5. El CI/CD transforma los requisitos del caso en pruebas ejecutables y repetibles: cada cambio futuro queda validado automáticamente, que es exactamente la práctica que una plataforma institucional necesita para mantenerse confiable.

## 7. Referencias

- HAProxy Technologies. *HAProxy on Docker Swarm: Load Balancing and DNS Service Discovery.* https://www.haproxy.com/blog/haproxy-on-docker-swarm-load-balancing-and-dns-service-discovery
- HAProxy. *Configuration Manual (v2.9).* https://docs.haproxy.org/2.9/configuration.html
- Docker Inc. *Docker Docs: Networking, Storage volumes y Swarm mode.* https://docs.docker.com/
- The Linux Kernel documentation. *Namespaces y Control Groups (cgroups).* https://docs.kernel.org/
- Pallets Projects. *Flask Documentation.* https://flask.palletsprojects.com/ · Gunicorn. https://gunicorn.org/
- Apache Software Foundation. *Apache JMeter User's Manual.* https://jmeter.apache.org/usermanual/
- OWASP. *Transport Layer Security Cheat Sheet.* https://cheatsheetseries.owasp.org/
