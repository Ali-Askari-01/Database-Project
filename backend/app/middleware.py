from starlette.middleware.base import BaseHTTPMiddleware

CSP = ("default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; "
       "connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'")


class SecurityHeaders(BaseHTTPMiddleware):
    """Clickjacking, MIME sniffing, referrer and caching protection on every response."""

    async def dispatch(self, request, call_next):
        response = await call_next(request)
        path = request.url.path
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=()"
        if not path.startswith(("/docs", "/redoc", "/openapi")):      # Swagger UI needs inline scripts
            response.headers["Content-Security-Policy"] = CSP
        if path.startswith("/api"):
            response.headers["Cache-Control"] = "no-store"
        return response
