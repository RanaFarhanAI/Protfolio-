# syntax=docker/dockerfile:1
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    FLASK_ENV=production \
    PORT=8000

WORKDIR /app

# Dependencies first (better layer caching). gunicorn is the production server.
COPY requirements.txt .
RUN pip install -r requirements.txt gunicorn

# App code
COPY . .

# Non-root user; instance/ (SQLite DB) and static upload folders must be writable
RUN useradd --create-home --uid 1000 appuser \
    && mkdir -p instance app/static/videos app/static/images/projects app/static/images/gallery \
    && chown -R appuser:appuser /app
USER appuser

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD python -c "import os,urllib.request; urllib.request.urlopen('http://127.0.0.1:'+os.environ.get('PORT','8000')+'/', timeout=4)" || exit 1

# 1 worker + threads: the app auto-seeds SQLite on startup, so multiple workers could race on it.
CMD ["sh", "-c", "exec gunicorn 'run:app' --bind 0.0.0.0:${PORT:-8000} --workers 1 --threads 4 --timeout 60 --access-logfile -"]
