# Postgres

A database that runs in Docker and keeps its data.

## Start it

```bash
docker compose up -d --wait
```

`-d` runs it in the background. `--wait` returns once the database is ready.

## Use it

```bash
psql postgresql://student:example@localhost:5432/practice
```

Try this inside `psql`:

```sql
CREATE TABLE books (id serial PRIMARY KEY, title text NOT NULL);
INSERT INTO books (title) VALUES ('My first row');
SELECT * FROM books;
```

`\dt` lists the tables and `\q` leaves.

An app on this machine connects with the same address.

## Stop it

| Command | What happens to your data |
|---|---|
| `docker compose stop` | Kept |
| `docker compose down` | Kept. The container is removed, the volume stays |
| `docker compose down -v` | **Deleted**, because `-v` also removes the volume |

## See what is going on

```bash
docker compose ps
```

```bash
docker compose logs
```

## Things to try

1. Add a row, run `docker compose down`, then start it again. Is the row still there?
2. Do the same with `down -v`.
3. Change `5432:5432` to `5555:5432` in `compose.yml` and start it again. Which port does `psql` need now?

The password is only an example. This database can't be reached from outside the machine, because its port starts with `127.0.0.1`. Pick a real password for anything you put online.
