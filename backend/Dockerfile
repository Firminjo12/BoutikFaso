FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DEFAULT_TIMEOUT=600 \
    PIP_RETRIES=10

WORKDIR /app

RUN useradd --create-home --shell /usr/sbin/nologin appuser
RUN mkdir -p /app/storage/product-images

COPY pyproject.toml README.md ./

RUN pip install --no-cache-dir --retries 10 --timeout 600 \
    "psycopg[binary]>=3.2,<4.0"

COPY app ./app
COPY migrations ./migrations
COPY alembic.ini ./

RUN pip install --no-cache-dir --retries 10 --timeout 600 . \
    && chown -R appuser:appuser /app

USER appuser

EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log"]
