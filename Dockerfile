# Image backend POS Cloud untuk deploy (Aiven Runtime, dll).
# Dibangun dari root repository; kode backend ada di folder pos-backend/.
FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8080 \
    FLASK_ENV=production

WORKDIR /app
COPY pos-backend/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY pos-backend/ .

EXPOSE 8080
CMD gunicorn run:app --bind 0.0.0.0:${PORT} --workers 2 --timeout 60 --access-logfile -
