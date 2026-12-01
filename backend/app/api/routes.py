"""REST routes for the Trioload API."""

from __future__ import annotations

import time

from fastapi import APIRouter, Request

from app.models import (
    AdapterHealth,
    HealthResponse,
    InspectRequest,
    InspectionResponse,
    SaveRequest,
    SaveResponse,
    utcnow,
)

router = APIRouter(prefix="/api/v1", tags=["media"])


@router.post(
    "/detect",
    response_model=InspectionResponse,
    summary="Validate a link and classify its content",
    response_description="Platform, classification confidence, permitted metadata and saving capabilities.",
)
async def detect(payload: InspectRequest, request: Request) -> InspectionResponse:
    service = request.app.state.service
    return await service.inspect(payload.url, mode="detect", request_id=request.state.request_id)


@router.post(
    "/metadata",
    response_model=InspectionResponse,
    summary="Retrieve authorised metadata for a link",
    response_description="The same inspection envelope, with metadata when the platform permits it.",
)
async def metadata(payload: InspectRequest, request: Request) -> InspectionResponse:
    service = request.app.state.service
    return await service.inspect(payload.url, mode="metadata", request_id=request.state.request_id)


@router.post(
    "/save",
    response_model=SaveResponse,
    summary="Resolve a permitted saving action",
    response_description="Either an authorised direct download, an official open action, or an explanation.",
)
async def save(payload: SaveRequest, request: Request) -> SaveResponse:
    service = request.app.state.service
    return service.resolve_save(payload.url, request_id=request.state.request_id)


@router.get(
    "/health",
    response_model=HealthResponse,
    summary="Service and adapter health",
)
async def health(request: Request) -> HealthResponse:
    settings = request.app.state.settings
    registry = request.app.state.registry
    started_at = request.app.state.started_at
    adapters = registry.statuses()
    return HealthResponse(
        status="ok",
        service=settings.app_name,
        version=settings.version,
        environment=settings.environment,
        timestamp=utcnow(),
        uptime_seconds=round(time.monotonic() - started_at, 3),
        adapters=[
            AdapterHealth(
                platform=adapter.platform,
                display_name=adapter.display_name,
                configured=adapter.configured,
                integration=adapter.integration,
                notes=adapter.notes,
            )
            for adapter in adapters
        ],
    )
