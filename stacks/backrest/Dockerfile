# Backrest plus a Postgres client. Backrest ships restic, rclone and curl, but no
# pg_dump -- and the Authentik database has to be dumped, not copied.
# pg_dump 17 dumps a 16 server fine; the reverse is not true.
FROM garethgeorge/backrest:v1.15.1
# sqlite3 for Shoka: its database is SQLite in WAL mode, so a live file copy is
# not a backup. `.backup` is.
RUN apk add --no-cache postgresql17-client sqlite
