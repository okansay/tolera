FROM python:3.12-slim AS base

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    POETRY_VIRTUALENVS_CREATE=false \
    POETRY_VERSION=1.8.4

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential libpq-dev curl \
    fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

# DejaVu Sans is required for ReportLab to embed Turkish characters in the
# doctor-report PDFs. /usr/share/fonts/truetype/dejavu/DejaVuSans.ttf is
# what app/services/pdf_report.py looks for first.

RUN pip install "poetry==${POETRY_VERSION}"

WORKDIR /app

COPY pyproject.toml poetry.lock* ./
RUN poetry install --no-root --no-interaction --no-ansi --without dev

COPY app ./app
COPY alembic ./alembic
COPY alembic.ini ./
RUN mkdir -p /app/uploads
ENV UPLOAD_DIR=/app/uploads

EXPOSE 8000
