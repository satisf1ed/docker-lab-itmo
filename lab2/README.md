# ЛР 2. Docker Compose

JupyterHub хранит свои данные в PostgreSQL. Compose-проект состоит из трёх сервисов:

- `postgres` — база данных (`postgres:14`). Данные лежат в томе `pgdata`, готовность проверяется через `pg_isready`.
- `db-init` — одноразовый контейнер. Дожидается healthy-статуса `postgres`, создаёт базу `jupyterhub` (если её ещё нет) скриптом `init-db.sh` и завершается.
- `jupyterhub` — образ собирается из `Dockerfile` (копия `lab1/Dockerfile.good`) и получает имя `lab2-jupyterhub:latest`. Стартует только после успешного завершения `db-init`. Конфиг `jupyterhub_config.py` с подключением к Postgres монтируется поверх конфига из образа, в `entrypoint` добавлен `--log-level=INFO`. Порт 8000 проброшен наружу, healthcheck ходит на `/hub/health`.

У всех контейнеров заданы имена через `container_name`, все сервисы подключены к одной сети `lab2-net`. Переменные окружения лежат в `.env` и подключаются через `env_file`; оттуда же берётся внешний порт `HUB_PORT`.

## Запуск

Нужны Docker и Docker Compose v2.

```sh
cd lab2
docker compose up -d --build
docker compose ps -a
```

`db-init` должен быть в статусе `Exited (0)`, `postgres` и `jupyterhub` в статусе `healthy`. Проверка хаба:

```sh
curl http://localhost:8000/hub/health
docker exec lab2-postgres psql -U postgres -d jupyterhub -c '\dt'
```

Вторая команда покажет таблицы, которые JupyterHub создал в Postgres.

Остановка: `docker compose down`. С флагом `-v` удалится и том с данными базы.

## Ответы на вопросы

**Можно ли ограничивать ресурсы (память, CPU) для сервисов в docker-compose.yml?**

Можно. В Compose v2 лимиты задаются в секции `deploy.resources`:

```yaml
services:
  jupyterhub:
    deploy:
      resources:
        limits:
          cpus: "0.5"
          memory: 512M
        reservations:
          memory: 256M
```

`limits` задаёт жёсткий потолок: при превышении памяти контейнер убивает OOM killer, CPU урезается. `reservations` задаёт гарантированный минимум. Есть и короткие ключи на уровне сервиса (`mem_limit`, `cpus`), они работают так же, как флаги `--memory` и `--cpus` у `docker run`.

**Как запустить только определённый сервис, не запуская остальные?**

Указать имя сервиса в команде: `docker compose up -d postgres`. Сервисы из `depends_on` при этом всё равно поднимутся. Чтобы запустить только сам сервис, есть флаг `--no-deps`: `docker compose up -d --no-deps jupyterhub`. Для разовой команды в отдельном контейнере подходит `docker compose run --rm <сервис> <команда>`. Ещё можно пометить сервис через `profiles`: тогда он не стартует при обычном `docker compose up`, а только при `--profile <имя>`.
