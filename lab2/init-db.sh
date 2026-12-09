#!/bin/sh
# Создаёт базу для JupyterHub, если её ещё нет.
set -e
export PGPASSWORD="$POSTGRES_PASSWORD"
if psql -h postgres -U "$POSTGRES_USER" -tAc "SELECT 1 FROM pg_database WHERE datname='$HUB_DB'" | grep -q 1; then
    echo "database $HUB_DB already exists"
else
    psql -h postgres -U "$POSTGRES_USER" -c "CREATE DATABASE \"$HUB_DB\""
fi
