from django.contrib import admin
from django.db import connection
from django.http import HttpResponse
from django.urls import path


def home(request):
    with connection.cursor() as cursor:
        cursor.execute("SELECT 1")
    return HttpResponse("Django is running on Kubernetes. PostgreSQL is connected.")


urlpatterns = [
    path("", home),
    path("admin/", admin.site.urls),
]
