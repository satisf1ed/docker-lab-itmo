FROM jupyterhub/jupyterhub:3.1.1

RUN pip install --no-cache-dir psycopg2-binary==2.9.9

WORKDIR /srv/jupyterhub
COPY jupyterhub_config.py .

VOLUME /srv/jupyterhub/data
EXPOSE 8000

ENTRYPOINT ["jupyterhub", "-f", "/srv/jupyterhub/jupyterhub_config.py"]
