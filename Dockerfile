FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    FLASK_ENV=production \
    PORT=8000

WORKDIR /app

# Copy the whole repo. It may contain the app files directly, inside a "portfolio/"
# folder, or only as a .zip file; all three cases are handled below.
COPY . /src
RUN python - <<'PY'
import glob, os, shutil, zipfile
src, dst = "/src", "/app"
# If the repo holds a .zip, extract it (Python's zipfile, no unzip tool needed)
for z in glob.glob(os.path.join(src, "*.zip")):
    zipfile.ZipFile(z).extractall(os.path.join(src, "_unzipped"))
# Find the folder that contains requirements.txt
hits = [r for r, d, f in os.walk(src) if "requirements.txt" in f and "node_modules" not in r]
if not hits:
    raise SystemExit("ERROR: requirements.txt not found anywhere in the repo:\n" + "\n".join(
        os.path.join(r, n) for r, d, f in os.walk(src) for n in f))
root = min(hits, key=len)
print("App root found at:", root)
shutil.copytree(root, dst, dirs_exist_ok=True)
for p in (".env", "tests"):
    q = os.path.join(dst, p)
    shutil.rmtree(q) if os.path.isdir(q) else (os.path.exists(q) and os.remove(q))
shutil.rmtree(src)
PY

RUN pip install -r requirements.txt gunicorn

# Non-root user; instance/ (SQLite DB) and upload folders must be writable
RUN useradd --create-home --uid 1000 appuser \
    && mkdir -p instance app/static/videos app/static/images/projects app/static/images/gallery \
    && chown -R appuser:appuser /app
USER appuser

EXPOSE 8000

# 1 worker + threads: the app auto-seeds SQLite on startup, so multiple workers could race on it.
CMD ["sh", "-c", "exec gunicorn 'run:app' --bind 0.0.0.0:${PORT:-8000} --workers 1 --threads 4 --timeout 60 --access-logfile -"]
