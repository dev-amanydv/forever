# Todo

A small app with all the usual parts:

| Part | Where | What it does |
|---|---|---|
| Page | `src/` | React. What you see in the browser |
| API | `server/` | Node and Express. Receives requests and talks to the database |
| Database | `compose.yml` | Postgres. Keeps the todos |

Follow one click: `src/App.jsx` calls `src/api.js`, which sends a request to `server/index.js`, which calls `server/database.js`.

## Work on it

Start the database, then the app:

```bash
docker compose up -d --wait db
```

```bash
npm install
```

```bash
npm run dev
```

Open <https://preview.amanydv.in>, change something in `src/App.jsx` and save. The page updates by itself. `Ctrl+C` stops the app.

The editor may offer to open port 3000 for you. Use the preview address instead, because this app needs an address of its own.

## Run it like a finished app

Stop `npm run dev` first, because both use port 3000.

```bash
docker compose up -d --build --wait
```

This builds the page, packs the app into an image and runs it next to the database. It's at the same preview address, and it starts again by itself after a restart. After you change the code, run the command again.

## Put it online

Anyone will be able to open it, and to add and delete todos, because this app has no login.

1. Keep the finished app running.
2. Open the Caddy settings:

   ```bash
   sudo nano /etc/caddy/Caddyfile
   ```

3. Add this at the end:

   ```
   http://todo.amanydv.in {
       reverse_proxy localhost:3000
   }
   ```

4. Check the file, then load it:

   ```bash
   caddy validate --config /etc/caddy/Caddyfile
   ```

   ```bash
   sudo systemctl reload caddy
   ```

It's now at <https://todo.amanydv.in>. To take it offline, remove those lines and reload Caddy again.

## Stop it

```bash
docker compose down
```

The todos stay in the volume. `docker compose down -v` deletes them.

## If something goes wrong

| What you see | What to do |
|---|---|
| A blank white page at an address with `/proxy/3000/` | Open <https://preview.amanydv.in> instead. The page looks for its files at the top of the address, and there that is the editor |
| `Port 3000 is already in use` | The finished app is still running: `docker compose stop app` |
| `ECONNREFUSED 127.0.0.1:5433` | The database isn't running: `docker compose up -d --wait db` |
| Anything else in the finished app | `docker compose logs app` |

## Things to try

1. Show the todos that are done at the bottom of the list.
2. Let people edit a title. You need a change in all three parts.
3. Look at the data yourself: `psql postgresql://todo:example@localhost:5433/todo`
