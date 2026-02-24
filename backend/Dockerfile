# backend/Dockerfile

FROM python:3.11-slim

WORKDIR /app

# Install dependencies first (Docker layer caching — rebuilds are fast)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

ENV PYTHONPATH=/app

# Gunicorn — 4 workers handles ~50-100 concurrent HTTP requests comfortably.
# Each worker is a separate process, so no GIL contention.
# The actual heavy lifting (AI analysis) happens in Celery workers, not here —
# so Django workers stay free and responsive.
CMD ["gunicorn", "docanalyser.wsgi:application", \
     "--bind", "0.0.0.0:8000", \
     "--workers", "4", \
     "--timeout", "30", \
     "--access-logfile", "-"]