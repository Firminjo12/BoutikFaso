import time
from uuid import UUID, uuid4

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_router
from app.core.config import get_settings
from app.core.observability import configure_logging

settings = get_settings()
logger = configure_logging()

app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="API de gestion interne de Boutik Faso.",
    docs_url=None if settings.app_env in {"production", "preproduction"} else "/docs",
    redoc_url=None if settings.app_env in {"production", "preproduction"} else "/redoc",
)

app.include_router(api_router, prefix=settings.api_v1_prefix)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_origin_regex=(
        r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$"
        if settings.app_env == "development"
        else None
    ),
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.middleware("http")
async def request_logging(request, call_next):
    raw_request_id = request.headers.get("X-Request-ID", "")
    try:
        request_id = str(UUID(raw_request_id))
    except ValueError:
        request_id = str(uuid4())

    request.state.request_id = request_id
    started_at = time.perf_counter()
    try:
        response = await call_next(request)
    except Exception:
        logger.error(
            "http_request_failed",
            extra={
                "request_id": request_id,
                "method": request.method,
                "path": request.url.path,
                "status_code": 500,
                "duration_ms": round((time.perf_counter() - started_at) * 1000, 2),
            },
        )
        raise

    response.headers["X-Request-ID"] = request_id
    logger.info(
        "http_request_completed",
        extra={
            "request_id": request_id,
            "method": request.method,
            "path": request.url.path,
            "status_code": response.status_code,
            "duration_ms": round((time.perf_counter() - started_at) * 1000, 2),
        },
    )
    return response
