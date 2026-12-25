# Run Redis, Postgres and MongoDB on the cloud machine

The containers run on the cloud machine, and the browser is all you need to start them. With SSH you can also use them from your own laptop.

- **Browser only:** [open the editor](#open-the-editor-and-its-terminal), then start [Redis](#redis), [Postgres](#postgres) or [MongoDB](#mongodb)
- **From your laptop:** [set up SSH](#set-up-ssh-on-your-laptop), [look around the machine](#look-around-the-machine-with-ssh), then [use the containers](#use-the-containers-from-your-laptop)
- **Reference:** [everyday commands](#everyday-commands), [problems with containers](#if-something-goes-wrong), [problems with SSH](#if-ssh-doesnt-work)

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
| The editor's terminal, `ssh forever`, or desktop VS Code connected with Remote-SSH | `localhost:5432` |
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

Open an SSH tunnel first, as shown in [Use the containers from your laptop](#use-the-containers-from-your-laptop). The links at the top of this page then work there too.

`dev.amanydv.in:5432` does not work. That address only carries the editor.

## Set up SSH on your laptop

You do this once. SSH gives you a terminal on the cloud machine without the browser, and it carries the tunnel that lets your laptop use the containers.

You log in with a key instead of a password. A key is a pair of files: the **private** key stays on your laptop, and the **public** key goes on the cloud machine.

These steps are for Windows 10 or 11. Commands marked **laptop** go in Windows Terminal or PowerShell. Commands marked **cloud machine** go in the browser editor's terminal.

### 1. Check that SSH is installed (laptop)

```powershell
ssh -V
```

It prints a version. If the command isn't found, open **Settings**, search for **Optional features** and add **OpenSSH Client**.

### 2. Make your key (laptop)

```powershell
ssh-keygen -t ed25519
```

- Press `Enter` to accept the suggested file.
- If it says the file already exists, answer `n`. You already have a key and can use it.
- Choose a passphrase. It protects the key if someone gets your laptop. Nothing appears while you type it.

This makes two files in the `.ssh` folder of your user folder:

| File | What it is |
|---|---|
| `id_ed25519` | The private key. Never send, paste or upload it anywhere |
| `id_ed25519.pub` | The public key. This one is safe to share |

### 3. Copy the public key (laptop)

```powershell
Get-Content $HOME\.ssh\id_ed25519.pub | Set-Clipboard
```

It is now on your clipboard: one long line that starts with `ssh-ed25519`.

### 4. Add it to the cloud machine (cloud machine)

Type this in the browser editor's terminal, with your key pasted between the quotes:

```bash
echo 'PASTE_YOUR_PUBLIC_KEY_HERE' >> ~/.ssh/authorized_keys
```

Use `>>`, with two arrows. A single `>` would remove the keys that are already there.

Check it. You should see one line for each key, and yours should be the last:

```bash
ssh-keygen -lf ~/.ssh/authorized_keys
```

### 5. Note three things (cloud machine)

- **Your username:**

  ```bash
  whoami
  ```

- **The machine's fingerprint**, which you compare in step 7:

  ```bash
  ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
  ```

- **The server address.** Ask Aman for it. Don't put it in a public place, such as a GitHub repo.

### 6. Write the SSH config (laptop)

The config gives the machine a short name, so you don't type the address every time.

```powershell
New-Item $HOME\.ssh\config
```

If it says the file already exists, that's fine. Open it:

```powershell
notepad $HOME\.ssh\config
```

Paste this, put in your own values for `SERVER_ADDRESS` and `YOUR_USERNAME`, and save:

```
Host forever forever-tunnel
    HostName SERVER_ADDRESS
    Port 2222
    User YOUR_USERNAME
    IdentityFile ~/.ssh/id_ed25519
    ServerAliveInterval 60

Host forever-tunnel
    ExitOnForwardFailure yes
    LocalForward 6379 localhost:6379
    LocalForward 5432 localhost:5432
    LocalForward 27017 localhost:27017
```

| Line | Meaning |
|---|---|
| `Host` | The short names. `forever` opens a terminal, `forever-tunnel` is for the containers |
| `HostName`, `Port`, `User` | Where to connect, and as who |
| `IdentityFile` | Your private key |
| `ServerAliveInterval 60` | Send a small message every minute, so an idle connection stays open |
| `LocalForward 6379 localhost:6379` | Send port 6379 on the laptop to port 6379 on the cloud machine |
| `ExitOnForwardFailure yes` | Stop with an error if a port can't be used, instead of carrying on without it |

### 7. Connect (laptop)

```powershell
ssh forever
```

The first time, it shows a fingerprint and asks whether to continue. Compare it with the one from step 5. If they are the same, type `yes`. If not, type `no` and tell Aman.

Enter your key's passphrase if you set one. The prompt changes to the cloud machine's, and you are in. `exit` brings you back to the laptop.

## Look around the machine with SSH

`ssh forever` opens the same machine as the browser editor: the same files, containers and running programs. You can have both open.

| Command | What it shows |
|---|---|
| `docker ps` | Running containers |
| `docker stats` | Memory and CPU of each container, live. `Ctrl+C` leaves |
| `docker logs -f redis` | A container's output, live. `Ctrl+C` leaves |
| `docker system df` | Disk space used by Docker |
| `htop` | All programs, live. `q` leaves |
| `free -h` | Memory. Look at `available` |
| `df -h /` | Disk space |
| `ss -ltn` | Open ports. `127.0.0.1` means only this machine can reach it |
| `systemctl status code-server@$USER` | Whether the browser editor is running. `q` leaves |
| `sudo journalctl -u code-server@$USER -n 50` | The editor's last 50 log lines. `q` leaves |

If the browser editor stops responding, restart it from here:

```bash
sudo systemctl restart code-server@$USER
```

**Run one command without staying logged in (laptop):**

```powershell
ssh forever docker ps
```

**Copy a file to your home folder there, and back (laptop):**

```powershell
scp notes.txt forever:
```

```powershell
scp forever:notes.txt .
```

**Keep a program running after you disconnect.** Containers do this by themselves. For anything else, start `tmux` first and run the program inside it. Leave with `Ctrl+B`, then `D`. Come back later with `tmux attach`.

## Use the containers from your laptop

The containers run on the cloud machine, and the code or database app runs on your laptop. An SSH tunnel joins them:

```
your code  ->  localhost:5432 on the laptop  ->  SSH  ->  localhost:5432 on the cloud machine  ->  Postgres
```

Nothing is opened to the internet, and the laptop doesn't need Docker.

**1. Start the containers on the cloud machine.** Connect with `ssh forever` and use the start commands for [Redis](#redis), [Postgres](#postgres) or [MongoDB](#mongodb). If they are already running, skip this.

**2. Open the tunnel (laptop):**

```powershell
ssh -N forever-tunnel
```

It prints nothing and doesn't return. That means it's working. Leave the window open, and use another one for everything else. `Ctrl+C` closes the tunnel, and the containers keep running.

**3. Use the same links on your laptop:**

| Container | Link |
|---|---|
| Redis | `redis://localhost:6379` |
| Postgres | `postgresql://student:example@localhost:5432/practice` |
| MongoDB | `mongodb://student:example@localhost:27017/practice?authSource=admin` |

The Node examples above work on the laptop without changes, if Node is installed there.

A database app such as DBeaver, pgAdmin or MongoDB Compass takes either the link or these values:

| Field | Postgres | MongoDB | Redis |
|---|---|---|---|
| Host | `localhost` | `localhost` | `localhost` |
| Port | `5432` | `27017` | `6379` |
| User | `student` | `student` | leave empty |
| Password | `example` | `example` | leave empty |
| Database | `practice` | `practice`, with `admin` as the authentication database | leave empty |

### If the laptop already uses a port

This happens when Postgres is also installed on the laptop. Change the first number in the SSH config:

```
    LocalForward 5433 localhost:5432
```

Close the tunnel and open it again. On the laptop, the link now has `localhost:5433`. Nothing changes on the cloud machine.

### Another port, only once

You don't need to change the config for this. For example, to see a web app that runs on port 3000 of the cloud machine:

```powershell
ssh -N -L 3000:localhost:3000 forever
```

Then open <http://localhost:3000> on the laptop.

### Desktop VS Code

VS Code on the laptop can also work on the cloud machine directly. Install the **Remote - SSH** extension, press `F1`, choose **Remote-SSH: Connect to Host** and pick `forever`. The code then runs on the cloud machine, so the links work without a tunnel. It uses much more of the laptop's memory than the browser editor.

## If SSH doesn't work

| What you see | What to do |
|---|---|
| `Permission denied (publickey)` | The machine doesn't know your key. Check the username in the config, then repeat steps 3 and 4 |
| `Connection timed out` | Check the address and `Port 2222` in the config. Some college and office networks block this port, so try a phone hotspot |
| `Could not resolve hostname forever` | The config isn't being read. Check that the file is called `config`, not `config.txt` |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | The machine has a different fingerprint than before. Stop and ask Aman before you continue |
| `Address already in use` when opening the tunnel | A tunnel is already open in another window, or the laptop uses that port itself |
| `open failed: connect failed: Connection refused` in the tunnel window | The tunnel works, but that container isn't running. Start it on the cloud machine |
| `ECONNREFUSED` on the laptop | The tunnel is closed. Open it again |

If you lose the laptop, or someone else may have your private key, remove its line from `~/.ssh/authorized_keys` using the browser editor. That key then stops working.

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
