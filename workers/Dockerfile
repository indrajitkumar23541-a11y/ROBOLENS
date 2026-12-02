FROM python:3.10-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

RUN apt-get update && apt-get install -y --no-install-recommends \
    libgl1 libglib2.0-0 ffmpeg \
    && rm -rf /var/lib/apt/lists/*

COPY backend/requirements.txt /app/backend/requirements.txt
COPY workers/requirements.txt /app/workers/requirements.txt
RUN pip install --upgrade pip \
    && pip install -r /app/backend/requirements.txt \
    && pip install -r /app/workers/requirements.txt

COPY backend /app/backend
COPY workers /app/workers

RUN useradd --create-home --shell /bin/bash robolens \
    && mkdir -p /app/scratch/worker_media \
    && chown -R robolens:robolens /app

USER robolens

CMD ["python", "workers/worker.py"]
