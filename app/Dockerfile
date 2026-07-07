# Actividad 1: Dockerfile basico para containerizar el servidor "Hola Mundo".
# Imagen liviana oficial de Python.
FROM python:3.12-slim

# Directorio de trabajo dentro del contenedor.
WORKDIR /app

# Instalar dependencias primero (aprovecha la cache de capas de Docker).
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copiar el codigo de la aplicacion.
COPY app.py .

# Buena practica de seguridad: no ejecutar como root dentro del contenedor.
RUN useradd --create-home appuser
USER appuser

# Puerto interno donde escucha Gunicorn (no privilegiado, coherente con USER appuser).
EXPOSE 8080

# Gunicorn como servidor WSGI de produccion, con 2 workers por instancia:
# la concurrencia total = workers x numero de instancias balanceadas.
CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--workers", "2", "--access-logfile", "-", "app:app"]
