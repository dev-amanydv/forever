# Redis

A very fast store for small pieces of data. Apps often use it for things that are read a lot or only needed for a while, such as logins and counters.

## Start it

```bash
docker compose up -d --wait
```

## Use it

```bash
docker compose exec redis redis-cli
```

Try this inside `redis-cli`:

```
SET greeting "hello"
GET greeting
INCR visits
INCR visits
SET code 1234 EX 10
TTL code
```

`EX 10` makes a value disappear after 10 seconds. Type `exit` to leave.

An app on this machine connects to `redis://localhost:6379`.

## Stop it

```bash
docker compose down
```

Your data stays in the volume. `docker compose down -v` deletes it.

## Things to try

1. Set `code` again and run `GET code` until it disappears.
2. Remove `--appendonly yes` from `compose.yml` and read about how Redis saves data. What could you lose in a crash?

There is no password, because this Redis can't be reached from outside the machine. Never put one online like this.
