# listmonk

Runs listmonk and its Postgres database with Docker Compose on the Debian VM.
Image versions are pinned in `files/docker-compose.yaml` and bumped by
Renovate PRs.

## How an upgrade rolls out

When the compose file changes (for example, a merged Renovate PR), the play:

1. Dumps the database to `/data/listmonk/dumps/listmonk-<timestamp>.sql.gz`
   while the old containers are still running. The five newest dumps are kept,
   and restic backs them up with the rest of `/data`.
2. Runs compose, which pulls the new image and recreates the container. On
   start, listmonk runs `--upgrade`, which migrates the database.
3. Waits up to a minute for `http://localhost:9000/admin/login` to return
   200. listmonk only starts serving after the migration succeeds, so if it
   doesn't come back, the play fails and the CI apply goes red.
4. Removes old `listmonk/listmonk` and `postgres` images that no container
   uses. Other stacks' images (Immich) are left alone.

## Rolling back

Reverting the PR alone is not enough: the new version has probably already
migrated the database, and older versions generally can't run on a newer
schema. On the Debian VM:

```sh
cd ~/listmonk

# 1. Stop the app so nothing writes to the database
docker compose stop app

# 2. Pick the dump taken just before the upgrade
ls -lt /data/listmonk/dumps/

# 3. Replace the database with that dump
docker exec -i listmonk_db psql -U listmonk -d postgres \
  -c 'DROP DATABASE listmonk WITH (FORCE);' \
  -c 'CREATE DATABASE listmonk OWNER listmonk;'
gunzip -c /data/listmonk/dumps/listmonk-<timestamp>.sql.gz \
  | docker exec -i listmonk_db psql -U listmonk -d listmonk
```

Then revert the PR and merge the revert. The apply deploys the old image on
top of the restored database. Since the compose file changes, it also takes a
dump of the restored database first, which is harmless.

If the failed upgrade was Postgres itself (a patch release; majors are
disabled in Renovate), revert the PR first so the old Postgres comes back,
then restore the dump.
