import logging
import os
from contextlib import asynccontextmanager
from fastapi import FastAPI, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, JSONResponse, PlainTextResponse, Response
from fastapi.staticfiles import StaticFiles
from fastapi.exceptions import RequestValidationError
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.core.config import settings
from app.core.database import Base, engine
from app.core.logging_config import configure_logging
from app.core.metrics import metrics_registry
from app.core.middleware import RateLimitMiddleware, RequestContextAndSecurityMiddleware
import app.models  # Ensures all models are registered
from app.api.v1.api import api_router

configure_logging(level=settings.LOG_LEVEL, log_format=settings.LOG_FORMAT)
logger = logging.getLogger("robolens")


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Lifespan event handler: validate production config and initialize dev tables."""
    settings.validate_production_safety()
    if not settings.is_production:
        logger.info("Initializing ROBOLENS API tables...")
        try:
            Base.metadata.create_all(bind=engine)
            logger.info("Database schema initialized successfully.")
        except Exception as e:
            logger.warning(f"Could not connect to database on startup: {e}")
    yield
    logger.info("Shutting down ROBOLENS API...")


app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.VERSION,
    description="ROBOLENS Backend API — Mobile-first Robotics Training Data Infrastructure",
    openapi_url=f"{settings.API_V1_STR}/openapi.json",
    docs_url=f"{settings.API_V1_STR}/docs" if not settings.is_production else None,
    redoc_url=f"{settings.API_V1_STR}/redoc" if not settings.is_production else None,
    lifespan=lifespan
)

# Middlewares (outermost added last: RequestContext -> RateLimit -> CORS -> Routes)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_credentials=settings.cors_allow_credentials,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.add_middleware(RateLimitMiddleware)
app.add_middleware(RequestContextAndSecurityMiddleware)


def _get_req_id(request: Request) -> str:
    return getattr(request.state, "request_id", None) or request.headers.get("X-Request-ID", "req_unknown")


@app.exception_handler(StarletteHTTPException)
async def http_exception_handler(request: Request, exc: StarletteHTTPException):
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "success": False,
            "error": {
                "code": f"HTTP_{exc.status_code}",
                "message": exc.detail
            },
            "request_id": _get_req_id(request)
        }
    )


@app.exception_handler(RequestValidationError)
async def validation_exception_handler(request: Request, exc: RequestValidationError):
    return JSONResponse(
        status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
        content={
            "success": False,
            "error": {
                "code": "VALIDATION_ERROR",
                "message": "Invalid request parameters",
                "details": exc.errors()
            },
            "request_id": _get_req_id(request)
        }
    )


# Include API v1 Router
app.include_router(api_router, prefix=settings.API_V1_STR)

# Mount Static Assets for Web Console UI
_static_dir = os.path.join(os.path.dirname(__file__), "static")
os.makedirs(_static_dir, exist_ok=True)
app.mount("/static", StaticFiles(directory=_static_dir), name="static")


@app.get("/metrics", include_in_schema=False)
def prometheus_metrics():
    """Prometheus metrics exposition endpoint."""
    payload = metrics_registry.render_prometheus()
    return PlainTextResponse(content=payload, media_type="text/plain; version=0.0.4; charset=utf-8")


@app.get("/assets/{filename}", tags=["Assets"])
def get_asset(filename: str):
    """Serve static branding and logo assets."""
    safe_name = os.path.basename(filename)
    assets_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets"))
    file_path = os.path.join(assets_dir, safe_name)
    if os.path.exists(file_path):
        media_type = "image/png" if safe_name.endswith(".png") else "image/svg+xml"
        with open(file_path, "rb") as f:
            return Response(content=f.read(), media_type=media_type)
    return Response(status_code=404)


@app.get("/workbench", response_class=HTMLResponse, tags=["Workbench"])
def workbench():
    """ROBOLENS Physical AI Developer Console and Mobile Workbench UI."""
    template_path = os.path.join(os.path.dirname(__file__), "templates", "index.html")
    if os.path.exists(template_path):
        with open(template_path, "r", encoding="utf-8") as f:
            return HTMLResponse(content=f.read())
    return HTMLResponse("<h1>ROBOLENS — Every Action Teaches AI</h1>")


@app.get("/", tags=["Root"])
def root(request: Request):
    """
    ROBOLENS Gateway:
    Returns product metadata JSON for explicit API consumers,
    or renders the full UI for all browsers.
    """
    accept = request.headers.get("accept", "")
    if "text/html" in accept:
        template_path = os.path.join(os.path.dirname(__file__), "templates", "index.html")
        if os.path.exists(template_path):
            with open(template_path, "r", encoding="utf-8") as f:
                return HTMLResponse(content=f.read())

    return {
        "product": "ROBOLENS",
        "tagline": "Every Action Teaches AI.",
        "version": settings.VERSION,
        "docs": f"{settings.API_V1_STR}/docs",
        "workbench": "/workbench"
    }


if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)
