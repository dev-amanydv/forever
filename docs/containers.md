# Run Redis, Postgres and MongoDB in the browser editor

Everything here runs on the cloud machine. Your laptop only needs a browser.

## The links

Once a container is running, code on the cloud machine connects to it with these:

| Container | Link |
|---|---|
| Redis | `redis://localhost:6379` |
| Postgres | `postgresql://student:example@localhost:5432/practice` |
| MongoDB | `mongodb://student:example@localhost:27017/practice?authSource=admin` |

They all have the same shape:

```
postgresql://student:example@localhost:5432/practice
    |           |       |        |      |      |
  type        user  password  machine  port  database
```

Redis has no user, password or database name here, so its link is shorter. MongoDB needs `?authSource=admin` at the end, because it keeps its users in a database called `admin`.

`localhost` means "this same machine". See [Which link to use where](#which-link-to-use-where) if your code runs somewhere else.

## Open the editor and its terminal

1. Open <https://dev.amanydv.in>, enter your email address and then the code you receive.
2. Open the terminal: **☰ menu > Terminal > New Terminal**.
3. Check that Docker answers:

   ```bash
   docker ps
   ```

   It prints a list of running containers. The list is empty the first time.

Paste into the terminal with `Ctrl+V` or `Ctrl+Shift+V`. If the browser asks whether the page may use the clipboard, allow it.

You can close the tab at any time. The containers keep running.

## Redis

**Start it:**

```bash
docker run -d --name redis --restart unless-stopped \
  -p 127.0.0.1:6379:6379 \
  -v redis-data:/data \
  redis:8-alpine redis-server --appendonly yes
```

**Link:** `redis://localhost:6379`

**Try it:**

```bash
docker exec -it redis redis-cli
```

```
PING
SET greeting "hello"
GET greeting
```

`PING` answers `PONG`. Type `exit` to leave.

**Use it from Node:**

```bash
npm install redis
```

```js
import { createClient } from 'redis'

const client = createClient({ url: 'redis://localhost:6379' })
await client.connect()
console.log(await client.get('greeting'))
await client.close()
```

Save it as `redis.mjs` and run `node redis.mjs`. It prints `hello`.

## Postgres

**Start it:**

```bash
docker run -d --name postgres --restart unless-stopped \
  -p 127.0.0.1:5432:5432 \
  -e POSTGRES_USER=student \
  -e POSTGRES_PASSWORD=example \
  -e POSTGRES_DB=practice \
  -v postgres-data:/var/lib/postgresql \
  postgres:19-alpine
```

**Link:** `postgresql://student:example@localhost:5432/practice`

The user, password and database in the link are the three `-e` values.

**Try it:**

```bash
psql postgresql://student:example@localhost:5432/practice
```

```sql
CREATE TABLE books (id serial PRIMARY KEY, title text NOT NULL);
INSERT INTO books (title) VALUES ('My first row');
SELECT * FROM books;
```

`\dt` lists the tables. `\q` leaves.

**Use it from Node:**

```bash
npm install pg
```

```js
import pg from 'pg'

const client = new pg.Client('postgresql://student:example@localhost:5432/practice')
await client.connect()
const { rows } = await client.query('SELECT * FROM books')
console.log(rows)
await client.end()
```

Save it as `postgres.mjs` and run `node postgres.mjs`.

## MongoDB

**Start it:**

```bash
docker run -d --name mongo --restart unless-stopped \
  -p 127.0.0.1:27017:27017 \
  -e MONGO_INITDB_ROOT_USERNAME=student \
  -e MONGO_INITDB_ROOT_PASSWORD=example \
  -v mongo-data:/data/db \
  mongo:8
```

**Link:** `mongodb://student:example@localhost:27017/practice?authSource=admin`

The user and password are the two `-e` values. MongoDB creates the `practice` database when you first save something in it.

**Try it:**

```bash
docker exec -it mongo mongosh "mongodb://student:example@localhost:27017/practice?authSource=admin"
```

```js
db.books.insertOne({ title: "My first book" })
db.books.find()
```

Type `exit` to leave.

**Use it from Node:**

```bash
npm install mongodb
```

```js
import { MongoClient } from 'mongodb'

const client = new MongoClient('mongodb://student:example@localhost:27017/practice?authSource=admin')
await client.connect()
console.log(await client.db().collection('books').find().toArray())
await client.close()
```

Save it as `mongo.mjs` and run `node mongo.mjs`.

## What the start command means

| Part | Meaning |
|---|---|
| `docker run` | Create a container from an image and start it. The image is downloaded the first time |
| `-d` | Run it in the background, so you get your terminal back |
| `--name redis` | The name you use in other commands |
| `--restart unless-stopped` | Start it again after a crash or a machine restart, unless you stopped it |
| `-p 127.0.0.1:6379:6379` | The port on the cloud machine, then the port inside the container. `127.0.0.1` means only this machine can reach it |
| `-e NAME=value` | A setting for the program inside |
| `-v redis-data:/data` | Keep the data in a volume called `redis-data`, outside the container |
| `redis:8-alpine` | The image and its version |

The link uses the **first** port. With `-p 127.0.0.1:5433:5432`, the Postgres link has `localhost:5433`.

## Which link to use where

Only the machine and port in the link change.

| Where your code runs | Machine and port in the link |
|---|---|
| The editor's terminal, or desktop VS Code connected with Remote-SSH | `localhost:5432` |
| Another container | `postgres:5432`, the container's name |
| Your own laptop | `localhost:5432`, while an SSH tunnel is open |

### From another container

Inside a container, `localhost` is that container itself. Put both on the same network and use the name instead:

```bash
docker network create apps
```

```bash
docker network connect apps redis
```

Do the same for `postgres` and `mongo` if you need them. Start your own container with `--network apps`, and use these links in it:

| Container | Link |
|---|---|
| Redis | `redis://redis:6379` |
| Postgres | `postgresql://student:example@postgres:5432/practice` |
| MongoDB | `mongodb://student:example@mongo:27017/practice?authSource=admin` |

Here the port is always the one inside the container, the second number after `-p`.

### From your own laptop

This is for code or a database app that runs on your laptop. It needs SSH access to be set up first, with `forever` in your SSH config. Run this on the laptop and leave it open:

```bash
ssh -N -L 6379:localhost:6379 -L 5432:localhost:5432 -L 27017:localhost:27017 forever
```

It prints nothing while it works. The links at the top of this page now work on the laptop too. `Ctrl+C` closes the tunnel.

If a port is already used on the laptop, change the first number, for example `-L 5433:localhost:5432`, and use `localhost:5433` in the link.

`dev.amanydv.in:5432` does not work. That address only carries the editor.

## Everyday commands

These work for all three. Replace `redis` with `postgres` or `mongo`.

| Command | What it does |
|---|---|
| `docker ps` | Show running containers |
| `docker ps -a` | Show stopped ones too |
| `docker logs redis` | Show what it printed. Look here first when something fails |
| `docker stop redis` | Stop it. The data stays |
| `docker start redis` | Start it again |
| `docker rm -f redis` | Remove the container. The data stays in the volume |
| `docker volume ls` | Show the volumes |
| `docker volume rm redis-data` | **Delete the data for good.** Remove the container first |

After `docker rm -f`, the same `docker run` command brings the container back with its old data.

## If something goes wrong

| What you see | What to do |
|---|---|
| `The container name "/redis" is already in use` | It already exists. Run `docker start redis`, or remove it with `docker rm -f redis` and run it again |
| `port is already allocated` | Another container uses that port. Find it with `docker ps`, or change the first port number |
| `ECONNREFUSED` or `Connection refused` | The container isn't running. Check `docker ps -a`, then `docker logs` |
| `the database system is starting up` | Wait a few seconds and try again |
| MongoDB says `Authentication failed` | Check that the link ends with `?authSource=admin` |
| You changed a password, but only the old one works | The password is set when the volume is first created. To start again with empty data, remove the container and its volume |

## Passwords

`example` is fine here, because these ports can't be reached from the internet. Keep the `127.0.0.1` in `-p`, and use a real password for anything you put online. Keep real links in a `.env` file that is listed in `.gitignore`, not in your code.

In a link, some characters in a password need a code: `@` becomes `%40`, `:` becomes `%3A`, `/` becomes `%2F` and `#` becomes `%23`.
