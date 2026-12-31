# Database copies

- **What:** a full copy of the database every day at 03:30 Cairo, taken by the API (`DailyBackupJob`) and read back right after (`RESTORE VERIFYONLY`).
- **Where:** `/var/opt/mssql/backup/<folder>/copy-1.bak` to `copy-8.bak`, on the `gymapp-db-data` volume. The volume outlives a deploy, and no web app is connected to it.
- **How many:** each copy goes over the oldest of the eight files, and only moves on after a good one. So the last seven good copies are always there, even when new ones keep failing.
- **`kept-<name>.bak`** in the same folder is a copy taken before a change that cannot be undone. No daily copy goes over it.
- **The folder** is new after every restore and for a new database, so the copies from before the trouble are never written over. Old folders are not deleted by themselves.
- **When one fails:** it is tried again every half hour and logged as an error. Two hours late, the super admin site shows a red banner on every page and `GET /health/backup` answers 503. (`ok` there means the last copy was good when it was taken, not that nobody deleted the file since.)
- **Morning check:** the `Daily backup check` workflow asks that address at 05:47 Cairo. A failed run is mailed by GitHub to the account that added the workflow. It has to be on `main` too, where GitHub reads schedules from.
- **Switch:** `BACKUP_ENABLED` (on by default in docker-compose).

## Not covered

- Uploaded photos and voice recordings (`gymapp-media` volume). The copy holds their rows, not the files.
- Loss of the server itself: the copies are on the same machine. Only the hosting company's weekly copy of the whole server covers that.

## Restore

Always restore **next to** the live database first and look at it. On the server:

```bash
docker exec gymapp-db bash -c 'ls -lt /var/opt/mssql/backup/*/'   # newest first
docker exec -it gymapp-db bash -c '/opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C'
```

```sql
-- the two names to put after MOVE
RESTORE FILELISTONLY FROM DISK = '/var/opt/mssql/backup/<folder>/copy-3.bak';

RESTORE DATABASE GymApp_restored FROM DISK = '/var/opt/mssql/backup/<folder>/copy-3.bak'
WITH CHECKSUM,
     MOVE 'GymApp'     TO '/var/opt/mssql/data/GymApp_restored.mdf',
     MOVE 'GymApp_log' TO '/var/opt/mssql/data/GymApp_restored_log.ldf';
-- without this the log of a restored database grows until the disk is full
ALTER DATABASE GymApp_restored SET RECOVERY SIMPLE;
DBCC CHECKDB (GymApp_restored) WITH NO_INFOMSGS;
GO
```

To make it the live one, stop the API (`docker stop gymapp-api`), swap the names, and start it again (`docker start gymapp-api`). The old database stays as `GymApp_old`:

```sql
ALTER DATABASE GymApp MODIFY NAME = GymApp_old;
ALTER DATABASE GymApp_restored MODIFY NAME = GymApp;
GO
```

If the database is ever encrypted (`config/sql/01_enable_tde.sql`), a copy opens on another server only with that certificate: keep it off the server.

`WholeDatabaseRestoreTests` and `DailyBackupIntegrationTests` do this restore on every pull request.

## When the machine itself restarts

The hosting company can restart the machine without asking (30 Dec 2026, 02:18 Cairo: security updates on all its servers; the API and the database stayed off until 19:00). Every service in `docker-compose.yml` has `restart: unless-stopped` since then, and `ServerRestartWiringTests` fails for a new one without it. Tried on a copy of the server: Docker stopped and started, everything killed at once, the API or the database killed alone, and the API started 90 seconds before the database. All came back by themselves.

Not covered: a service that hangs without stopping. Docker marks it unhealthy but does not restart it.

## The database edition

SQL Server Developer may not serve real customers, so `docker-compose.yml` runs Express: free, up to 10 GB per database, 4 cores and about 1.4 GB of memory for the data cache.

- **Moving:** the same data volume opens as it is, nothing is copied or converted. The database restarts once with the deploy.
- **Before:** `GET /health/backup` says `ok`, and the database is well under 10 GB (`SELECT SUM(size) * 8 / 1024 FROM GymApp.sys.database_files WHERE type = 0`, in MB).
- **After:** `SELECT SERVERPROPERTY('Edition')` says Express, `/health/ready` is healthy, and the next daily copy is `ok`.
- **Going back:** set `MSSQL_PID=Developer` in the environment and deploy again. The same volume opens again.

Tried on 1 January 2027 on a copy of a test database: Developer to Express and back, every table kept its rows, the API ran on Express and its daily copy was good.
