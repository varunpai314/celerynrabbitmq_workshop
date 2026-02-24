# backend/docanalyser/celery.py

import os
from celery import Celery

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'docanalyser.settings')

app = Celery('docanalyser')
app.config_from_object('django.conf:settings', namespace='CELERY')
app.autodiscover_tasks()