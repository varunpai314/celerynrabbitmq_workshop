# backend/docanalyser/settings/base.py

from pathlib import Path
from decouple import config, Csv

BASE_DIR = Path(__file__).resolve().parent.parent.parent

SECRET_KEY = config('DJANGO_SECRET_KEY')
DEBUG       = config('DJANGO_DEBUG', default=False, cast=bool)

ALLOWED_HOSTS = config('ALLOWED_HOSTS', cast=Csv())  # reads comma-separated list

INSTALLED_APPS = [
    'django.contrib.contenttypes',
    'django.contrib.auth',
    'corsheaders',
    'api',
]

MIDDLEWARE = [
    'corsheaders.middleware.CorsMiddleware',   # must be first
    'django.middleware.common.CommonMiddleware',
]

ROOT_URLCONF = 'docanalyser.urls'

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': BASE_DIR / 'db.sqlite3',
    }
}

# ── CORS ──────────────────────────────────────────────────────────────────────
# Only allow requests from your Flutter web app's Firebase domain.
# During local dev you can temporarily set CORS_ALLOW_ALL_ORIGINS = True.
CORS_ALLOWED_ORIGINS = config('CORS_ALLOWED_ORIGIN', cast=Csv())

# ── Celery ────────────────────────────────────────────────────────────────────
CELERY_BROKER_URL      = config('CELERY_BROKER_URL')
CELERY_RESULT_BACKEND  = config('CELERY_RESULT_BACKEND')

CELERY_ACCEPT_CONTENT  = ['json']
CELERY_TASK_SERIALIZER = 'json'
CELERY_RESULT_SERIALIZER = 'json'
CELERY_TASK_TRACK_STARTED = True

# How long to keep task results in Redis — 1 hour is fine for a workshop
CELERY_RESULT_EXPIRES = 3600

DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'