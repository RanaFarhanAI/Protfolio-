FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    FLASK_ENV=production \
    PORT=8000

WORKDIR /app

# Copy the whole repo, then use the app folder whether it is at the repo root
# or inside a "portfolio/" subfolder (as in the zip).
COPY . /src
RUN if [ -f /src/requirements.txt ]; then cp -a /src/. /app/; \
    elif [ -f /src/portfolio/requirements.txt ]; then cp -a /src/portfolio/. /app/; \
    else echo "ERROR: requirements.txt not found in repo root or portfolio/" && ls -la /src && exit 1; fi \
    && rm -rf /src /app/.env /app/tests /app/__pycache__

RUN pip install -r requirements.txt gunicorn

# Non-root user; instance/ (SQLite DB) and upload folders must be writable
RUN useradd --create-home --uid 1000 appuser \
    && mkdir -p instance app/static/videos app/static/images/projects app/static/images/gallery \
    && chown -R appuser:appuser /app
USER appuser

EXPOSE 8000

# 1 worker + threads: the app auto-seeds SQLite on startup, so multiple workers could race on it.
CMD ["sh", "-c", "exec gunicorn 'run:app' --bind 0.0.0.0:${PORT:-8000} --workers 1 --threads 4 --timeout 60 --access-logfile -"]
