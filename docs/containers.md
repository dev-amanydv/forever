# Docker containers on your cloud machine

1. [Create containers](#1-create-containers): Redis, Postgres and MongoDB
2. [Use them in the web IDE](#2-use-them-in-the-web-ide): nothing to set up
3. [Use them from your own laptop](#3-use-them-from-your-own-laptop): your code on the laptop, the containers in the cloud

At the end: [everyday commands](#everyday-commands) and [fixing problems](#fixing-problems).

---

## 1. Create containers

A container is a small, separate box that runs one program, such as a database. One command creates it and starts it.

You run these commands in a terminal on the cloud machine. The quickest one is in the [web IDE](#2-use-them-in-the-web-ide).

### Redis

```bash
docker run -d --name redis --restart unless-stopped \
  -p 127.0.0.1:6379:6379 \
  -v redis-data:/data \
  redis:8-alpine redis-server --appendonly yes
```

Link to connect:

```
redis://localhost:6379
```

### Postgres

```bash
docker run -d --name postgres --restart unless-stopped \
  -p 127.0.0.1:5432:5432 \
  -e POSTGRES_USER=student \
  -e POSTGRES_PASSWORD=example \
  -e POSTGRES_DB=practice \
  -v postgres-data:/var/lib/postgresql \
  postgres:19-alpine
```

Link to connect:

```
postgresql://student:example@localhost:5432/practice
```

### MongoDB

```bash
docker run -d --name mongo --restart unless-stopped \
  -p 127.0.0.1:27017:27017 \
  -e MONGO_INITDB_ROOT_USERNAME=student \
  -e MONGO_INITDB_ROOT_PASSWORD=example \
  -v mongo-data:/data/db \
  mongo:8
```

Link to connect:

```
mongodb://student:example@localhost:27017/practice?authSource=admin
```

### Check that they are running

```bash
docker ps
```

You should see one line for each container, with `Up` in the status.

### What the command means

| Part | Meaning |
|---|---|
| `docker run` | Create a container and start it. The first time, it also downloads the image |
| `-d` | Run it in the background |
| `--name redis` | The name you use in other commands |
| `--restart unless-stopped` | Start it again by itself after a crash or restart |
| `-p 127.0.0.1:6379:6379` | The port you connect to, then the port inside the container. `127.0.0.1` keeps it private to this machine |
| `-e NAME=value` | A setting, such as the username or password |
| `-v redis-data:/data` | Keep the data in a volume, so it survives when the container is removed |
| `redis:8-alpine` | The image and its version |

### What the link means

```
postgresql://student:example@localhost:5432/practice
    |           |       |        |      |      |
  type        user  password  machine  port  database
```

The user, password and database are the `-e` values from the command. Redis has none of them here, so its link is shorter. MongoDB needs `?authSource=admin` at the end, because it keeps its users in a database called `admin`.

---

## 2. Use them in the web IDE

The simplest way. You only need a browser.

**Step 1. Open the web IDE.** Go to <https://dev.amanydv.in>, enter your email address, then the code you receive.

**Step 2. Open a terminal.** Click **☰** at the top left, then **Terminal > New Terminal**.

**Step 3. Start a container.** Paste a command from [section 1](#1-create-containers). You do this once. After that, the container keeps running, even when you close the browser.

**Step 4. Use it.** From the terminal or from your code, as below.

### From the terminal

**Redis:**

```bash
docker exec -it redis redis-cli
```

```
SET greeting "hello"
GET greeting
```

Type `exit` to leave.

**Postgres:**

```bash
psql postgresql://student:example@localhost:5432/practice
```

```sql
CREATE TABLE books (id serial PRIMARY KEY, title text NOT NULL);
INSERT INTO books (title) VALUES ('My first row');
SELECT * FROM books;
```

Type `\q` to leave.

**MongoDB:**

```bash
docker exec -it mongo mongosh "mongodb://student:example@localhost:27017/practice?authSource=admin"
```

```js
db.books.insertOne({ title: "My first book" })
db.books.find()
```

Type `exit` to leave.

### From your code

Make a folder:

```bash
mkdir -p ~/practice
```

Open it with **☰ > File > Open Folder**, pick `practice` and click **OK**. Then open a terminal again. If the editor asks whether you trust the folder, choose **Trust Folder & Continue**.

Install the packages for the databases you use:

```bash
npm install redis pg mongodb
```

**Redis**, in a file called `redis.mjs`:

```js
import { createClient } from 'redis'

const client = createClient({ url: 'redis://localhost:6379' })
await client.connect()
console.log(await client.get('greeting'))
await client.close()
```

**Postgres**, in a file called `postgres.mjs`:

```js
import pg from 'pg'

const client = new pg.Client('postgresql://student:example@localhost:5432/practice')
await client.connect()
const { rows } = await client.query('SELECT * FROM books')
console.log(rows)
await client.end()
```

**MongoDB**, in a file called `mongo.mjs`:

```js
import { MongoClient } from 'mongodb'

const client = new MongoClient('mongodb://student:example@localhost:27017/practice?authSource=admin')
await client.connect()
console.log(await client.db().collection('books').find().toArray())
await client.close()
```

Run a file with `node` and its name:

```bash
node redis.mjs
```

Each one prints what you saved from the terminal.

---

## 3. Use them from your own laptop

Your code is in the IDE on your laptop, and the containers run on the cloud machine. SSH connects the two, so the laptop doesn't need Docker:

```
your code on the laptop  ->  SSH  ->  container on the cloud machine
```

**You need** three things from Aman: the file `private-key`, its passphrase, and the server's address. Your username is what `whoami` prints in the web IDE's terminal.

In the commands below, replace `YOUR_USERNAME` and `SERVER_ADDRESS` with your own. The steps are for Windows 10 or 11.

### Step 1. Put the key in your user folder

Open **Windows Terminal** or **PowerShell** on the laptop and run:

```powershell
explorer $HOME
```

Move `private-key` into the folder that opens. Never share this file or upload it anywhere.

### Step 2. SSH into the cloud machine

```powershell
ssh -p 2222 -i ~/private-key YOUR_USERNAME@SERVER_ADDRESS
```

- The first time, it asks whether to continue. Type `yes`, but only if the fingerprint it shows is the same as the one this prints in the web IDE's terminal:

  ```bash
  ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
  ```

- Then type the passphrase. Nothing appears while you type it.

You are now in a terminal on the cloud machine.

### Step 3. Start the containers

In that terminal, see what is already running:

```bash
docker ps
```

If a container you need is missing, create it with its command from [section 1](#1-create-containers). Then leave:

```bash
exit
```

The containers keep running.

### Step 4. Connect the ports

Back on the laptop, run the same SSH command with a `-L` part for each container:

```powershell
ssh -p 2222 -i ~/private-key -L 6379:localhost:6379 -L 5432:localhost:5432 -L 27017:localhost:27017 YOUR_USERNAME@SERVER_ADDRESS
```

`-L 5432:localhost:5432` connects port 5432 on your laptop to port 5432 on the cloud machine. You can leave out the ones you don't need.

**Keep this window open while you work.** Closing it disconnects the ports, but the containers keep running.

### Step 5. Use them in your code

Open your project in the IDE on your laptop. The links are the same as before:

| Container | Link |
|---|---|
| Redis | `redis://localhost:6379` |
| Postgres | `postgresql://student:example@localhost:5432/practice` |
| MongoDB | `mongodb://student:example@localhost:27017/practice?authSource=admin` |

The [code examples from section 2](#from-your-code) work without changes. Node has to be installed on the laptop.

Database apps on the laptop, such as DBeaver or MongoDB Compass, can use the same links.

**Next time**, you only need steps 4 and 5.

---

## Everyday commands

Run these on the cloud machine. Replace `redis` with `postgres` or `mongo`.

| Command | What it does |
|---|---|
| `docker ps` | Show running containers. Add `-a` to see stopped ones too |
| `docker logs redis` | Show what it printed. Look here first when something fails |
| `docker stop redis` | Stop it |
| `docker start redis` | Start it again |
| `docker rm -f redis` | Remove the container. The data stays, and the same `docker run` command brings it back |
| `docker volume rm redis-data` | **Delete the data for good.** Remove the container first |
| `docker stats` | Memory and CPU of each container. `Ctrl+C` leaves |

## Fixing problems

### Containers

| What you see | What to do |
|---|---|
| `The container name "/redis" is already in use` | You already created it. Run `docker start redis` |
| `port is already allocated` | Another container uses that port. Find it with `docker ps` |
| `ECONNREFUSED` or `Connection refused` | The container isn't running. Check with `docker ps -a`, then `docker logs` |
| `the database system is starting up` | Wait a few seconds and try again |
| MongoDB says `Authentication failed` | Check that the link ends with `?authSource=admin` |
| You changed a password, but only the old one works | The password is set the first time only. To start again with empty data, remove the container and its volume |

### SSH from the laptop

| What you see | What to do |
|---|---|
| `Identity file ... not accessible` | Check that `private-key` is in your user folder, and that its name has no ending such as `.txt` |
| `Permission denied (publickey)` | Check that the command has `-p 2222`, the right username and `-i ~/private-key`. If it does, ask Aman |
| `UNPROTECTED PRIVATE KEY FILE` | Run the command below this table |
| `Connection timed out` | Check the address. Some college and office networks block this, so also try a phone hotspot |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Stop and ask Aman |
| `Address already in use` | The ports are already connected in another window, or the laptop runs its own database on that port. In that case, change the first number, for example `-L 5433:localhost:5432`, and use `localhost:5433` in the link |
| `ECONNREFUSED` in your code on the laptop | The window from step 4 is closed, or the container isn't running |

```powershell
icacls $HOME\private-key /inheritance:r /grant:r "${env:USERNAME}:F"
```

If you lose the laptop, or someone else may have the key, tell Aman straight away.

### Passwords

`example` is fine here, because these containers can't be reached from the internet. Keep the `127.0.0.1` in the command, and use a real password for anything you put online.
