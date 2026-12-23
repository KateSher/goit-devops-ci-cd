import os

from django.contrib import admin
from django.db import connection
from django.http import HttpResponse
from django.urls import path


def home(request):
    with connection.cursor() as cursor:
        cursor.execute("SELECT 1")
    version = os.getenv("APP_VERSION", "dev")
    return HttpResponse(
        f"Django is deployed with Jenkins and Argo CD. PostgreSQL is connected. Version: {version}"
    )


urlpatterns = [
    path("", home),
    path("admin/", admin.site.urls),
]
