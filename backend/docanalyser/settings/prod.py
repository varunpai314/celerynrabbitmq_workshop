# backend/docanalyser/settings/prod.py

from .base import *   # noqa

# In production, Django should never serve static files itself (Gunicorn doesn't)
# Fine for this workshop since we have no frontend assets on Django's side.

# Security headers — good practice even for a short-lived workshop server
SECURE_BROWSER_XSS_FILTER = True
SECURE_CONTENT_TYPE_NOSNIFF = True