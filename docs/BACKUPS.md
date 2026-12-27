# Database copies

- **What:** a full copy of the database every day at 03:30 Cairo, taken by the API (`DailyBackupJob`) and read back right after (`RESTORE VERIFYONLY`).
- **Where:** `/var/opt/mssql/backup/daily-<weekday>.bak` on the `gymapp-db-data` volume. One file per weekday: a week is kept, nothing is deleted. The volume outlives a deploy and no web app is connected to it.
- **When one fails:** it is tried again every half hour and logged as an error. Two hours late, the super admin site shows a red banner on every page and `GET /health/backup` answers 503.
- **Switch:** `BACKUP_ENABLED` (on by default in docker-compose).

## Not covered

- Uploaded photos and voice recordings (`gymapp-media` volume). The copy holds their rows, not the files.
- Loss of the server itself: the copies are on the same machine. Only the hosting company's weekly copy of the whole server covers that.

## Restore

Always restore **next to** the live database first, look at it, and only then decide. On the server:

```bash
docker exec -it gymapp-db bash -c '/opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C'
```

```sql
-- which day is in the file
RESTORE HEADERONLY FROM DISK = '/var/opt/mssql/backup/daily-saturday.bak';
-- the two names to put after MOVE
RESTORE FILELISTONLY FROM DISK = '/var/opt/mssql/backup/daily-saturday.bak';

RESTORE DATABASE GymApp_restored FROM DISK = '/var/opt/mssql/backup/daily-saturday.bak'
WITH CHECKSUM,
     MOVE 'GymApp'     TO '/var/opt/mssql/data/GymApp_restored.mdf',
     MOVE 'GymApp_log' TO '/var/opt/mssql/data/GymApp_restored_log.ldf';
DBCC CHECKDB (GymApp_restored) WITH NO_INFOMSGS;
GO
```

If the database is ever encrypted (`config/sql/01_enable_tde.sql`), a copy opens on another server only with that certificate: keep it off the server.

`WholeDatabaseRestoreTests` and `DailyBackupIntegrationTests` do this restore on every pull request.
