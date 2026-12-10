import os

# URL prefix → downstream service base URL
# The web API owns the shared Firestore therapist, schedule, and booking records.
WEB_PORTAL_API_BASE_URL = os.getenv(
    "KHAYAL_WEB_API_BASE_URL", "http://localhost:4000/api"
).rstrip("/")
ROUTE_MAP: dict[str, str] = {
    "/auth":          "http://localhost:8001",
    "/users":         "http://localhost:8002",
    "/therapist":     WEB_PORTAL_API_BASE_URL,
    "/therapists":    "http://localhost:8003",
    "/seeker":        WEB_PORTAL_API_BASE_URL,
    "/journal":       "http://localhost:8004",
    "/chat":          "http://localhost:8005",
    "/community":     "http://localhost:8006",
    "/notifications": "http://localhost:8007",
    "/wellness":      "http://localhost:8008",
    "/admin":         "http://localhost:8009",
}
