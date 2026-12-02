import logging
import time

from fastapi import FastAPI, Request
from prometheus_fastapi_instrumentator import Instrumentator
from app import logs
from app.config import settings
from app.router import router

logger = logs.configurar()

app = FastAPI(title="Cart Service")


@app.middleware("http")
async def log_pedidos(request: Request, call_next):
    """Una línea JSON por pedido, con nivel según el código (5xx error, 4xx warn)."""
    inicio = time.perf_counter()
    status = 500
    try:
        response = await call_next(request)
        status = response.status_code
        return response
    finally:
        if request.url.path != "/health":
            nivel = logging.INFO
            if status >= 500:
                nivel = logging.ERROR
            elif status >= 400:
                nivel = logging.WARNING
            logger.log(nivel, "request", extra={"campos": {
                "method": request.method,
                "path": request.url.path,
                "status": status,
                "duration_ms": round((time.perf_counter() - inicio) * 1000),
            }})


@app.on_event("startup")
def startup():
    if settings.cart_persistence_provider == "postgres":
        from app.postgres_service import PostgresCartService
        app.state.cart_service = PostgresCartService()
    else:
        from app.service import InMemoryCartService
        app.state.cart_service = InMemoryCartService()


@app.get("/topology")
def topology():
    return {"provider": settings.cart_persistence_provider}


@app.get("/health")
def health():
    return {"status": "UP"}


app.include_router(router)
Instrumentator().instrument(app).expose(app, endpoint="/metrics")
