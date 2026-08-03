from collections import defaultdict, deque
from time import monotonic
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.exceptions import RequestValidationError
from app.api.routes import router
from app.core.config import get_settings
from app.core.errors import AppError, app_error_handler

settings = get_settings()
app = FastAPI(title=settings.app_name, version="1.0.0", docs_url="/api/docs", redoc_url="/api/redoc")
app.add_exception_handler(AppError, app_error_handler)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(_: Request, __: RequestValidationError):
    return JSONResponse(
        status_code=422,
        content={"success": False, "error": "Invalid request.", "message": "Check the submitted fields and try again."},
    )
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.origins,
    allow_credentials=False,
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)
requests_by_ip: dict[str, deque[float]] = defaultdict(deque)


@app.middleware("http")
async def security_and_rate_limit(request: Request, call_next):
    client = request.client.host if request.client else "unknown"
    now = monotonic()
    recent = requests_by_ip[client]
    while recent and recent[0] < now - 60:
        recent.popleft()
    if len(recent) >= settings.rate_limit_per_minute:
        return JSONResponse(status_code=429, content={"success": False, "error": "Rate limit exceeded.", "message": "Wait briefly and try again."})
    recent.append(now)
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Referrer-Policy"] = "no-referrer"
    return response


app.include_router(router)
