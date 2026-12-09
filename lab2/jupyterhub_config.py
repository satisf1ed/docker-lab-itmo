import os

c.JupyterHub.ip = "0.0.0.0"
c.JupyterHub.port = 8000
c.JupyterHub.hub_connect_ip = "127.0.0.1"
c.JupyterHub.db_url = "postgresql://{POSTGRES_USER}:{POSTGRES_PASSWORD}@postgres:5432/{HUB_DB}".format(**os.environ)
