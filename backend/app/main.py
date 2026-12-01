"""FastAPI application factory for Trioload."""

from __future__ import annotations

import logging
import time
import uuid
from contextlib import asynccontextmanager
from typing import AsyncIterator

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.adapters.registry import AdapterRegistry
from app.api.routes import router
from app.config import Settings
from app.http_client import Fetcher, HttpxFetcher
from app.services.detection import DetectionService

logger = logging.getLogger("trioload")


def configure_logging(level: str = "INFO") -> None:
    logging.basicConfig(
        level=getattr(logging, level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)-7s %(name)s :: %(message)s",
    )


def create_app(settings: Settings | None = None, fetcher: Fetcher | None = None) -> FastAPI:
    settings = settings or Settings.from_env()
    configure_logging(settings.log_level)

    @asynccontextmanager
    async def lifespan(application: FastAPI) -> AsyncIterator[None]:
        active_fetcher = fetcher or HttpxFetcher(settings)
        registry = AdapterRegistry(settings, active_fetcher)
        application.state.settings = settings
        application.state.fetcher = active_fetcher
        application.state.registry = registry
        application.state.service = DetectionService(settings, registry)
        application.state.started_at = time.monotonic()
        logger.info(
            "Trioload API %s starting (env=%s, adapters=%s)",
            settings.version,
            settings.environment,
            ", ".join(status.platform.value for status in registry.statuses()),
        )
        try:
            yield
        finally:
            if fetcher is None and isinstance(active_fetcher, HttpxFetcher):
                await active_fetcher.aclose()
            logger.info("Trioload API stopped")

    app = FastAPI(
        title="Trioload API",
        version=settings.version,
        description=(
            "Smart media link detection for Instagram, YouTube and TikTok.\n\n"
            "Trioload only retrieves metadata through official platform endpoints. "
            "It does not extract streams, bypass DRM, scrape private content, or "
            "circumvent platform restrictions. When a platform does not expose a "
            "reliable content type or an authorised download, the API says so."
        ),
        lifespan=lifespan,
        contact={"name": "Trioload", "url": "https://trioload.app"},
        license_info={"name": "Proprietary"},
    )

    origins = list(settings.cors_origins)
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=origins != ["*"],
        allow_methods=["GET", "POST", "OPTIONS"],
        allow_headers=["*"],
        expose_headers=["X-Request-ID"],
    )

    @app.middleware("http")
    async def request_context(request: Request, call_next):
        request_id = request.headers.get("X-Request-ID")
        if not request_id or len(request_id) > 64 or not request_id.isascii():
            request_id = uuid.uuid4().hex
        request.state.request_id = request_id
        started = time.perf_counter()
        try:
            response = await call_next(request)
        except Exception:
            logger.exception("unhandled error %s %s [%s]", request.method, request.url.path, request_id)
            raise
        elapsed_ms = (time.perf_counter() - started) * 1000
        response.headers["X-Request-ID"] = request_id
        logger.info(
            "%s %s -> %s %.1fms [%s]",
            request.method,
            request.url.path,
            response.status_code,
            elapsed_ms,
            request_id,
        )
        return response

    @app.exception_handler(RequestValidationError)
    async def validation_error(request: Request, exc: RequestValidationError) -> JSONResponse:
        errors = [
            {"loc": list(error.get("loc", [])), "msg": error.get("msg", "Invalid value"), "type": error.get("type")}
            for error in exc.errors()
        ]
        message = errors[0]["msg"] if errors else "The request body is invalid."
        return JSONResponse(
            status_code=422,
            content={
                "error": {
                    "code": "validation_error",
                    "message": message,
                    "request_id": getattr(request.state, "request_id", None),
                    "details": {"errors": errors},
                }
            },
        )

    @app.exception_handler(StarletteHTTPException)
    async def http_error(request: Request, exc: StarletteHTTPException) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content={
                "error": {
                    "code": "http_error",
                    "message": str(exc.detail),
                    "request_id": getattr(request.state, "request_id", None),
                }
            },
            headers=getattr(exc, "headers", None),
        )

    @app.exception_handler(Exception)
    async def unhandled_error(request: Request, exc: Exception) -> JSONResponse:
        logger.exception("unhandled exception [%s]", getattr(request.state, "request_id", "?"))
        return JSONResponse(
            status_code=500,
            content={
                "error": {
                    "code": "internal_error",
                    "message": "An unexpected error occurred. Try again shortly.",
                    "request_id": getattr(request.state, "request_id", None),
                }
            },
        )

    app.include_router(router)

    @app.get("/", include_in_schema=False)
    async def root() -> dict:
        return {
            "service": settings.app_name,
            "version": settings.version,
            "tagline": "One Link. Smart Detection. Easy Saving.",
            "docs": "/docs",
            "health": "/api/v1/health",
        }

    return app


app = create_app()
