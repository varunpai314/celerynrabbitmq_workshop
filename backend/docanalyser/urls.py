# backend/docanalyser/urls.py

from django.urls import path
from api import views

urlpatterns = [
    path('upload/', views.upload_document),
    path('status/<str:task_id>/', views.task_status),
]