# How to use your cloud machine

You have your own Linux computer in the cloud. You can write code on it, run apps and start databases with Docker. The heavy work happens there, not on your laptop.

## Which way should I use?

| | Way | Best for | What you need |
|---|---|---|---|
| **1** | **[Browser editor](#part-1-the-browser-editor)** (recommended) | Everyday work | Only a browser |
| 2 | [Your own VS Code, connected to the cloud machine](#option-a-connect-vs-code-to-the-cloud-machine-recommended) | You prefer your own VS Code | VS Code and your key |
| 3 | [Code on your laptop, databases in the cloud](#option-b-keep-the-code-on-your-laptop) | A project that is already on your laptop | Your key, and Node on the laptop |
| 4 | [Only a terminal](#part-3-connect-with-ssh) | A quick look at what's running | Your key |

**Start with the browser editor.** It needs no setup and is the lightest on your laptop. If you later miss your own VS Code, use way 2. Use way 3 only when the code has to stay on your laptop.

Ways 1, 2 and 4 show the same files and the same running containers, so you can switch between them at any time.

**What to read:**

1. [The browser editor](#part-1-the-browser-editor): open it, write a file, see a web app
2. [Databases with Docker](#part-2-databases-with-docker): Redis, Postgres and MongoDB, and their links
3. [Connect with SSH](#part-3-connect-with-ssh): needed for ways 2, 3 and 4
4. [VS Code on your own laptop](#part-4-vs-code-on-your-own-laptop)
5. [Look around the machine](#part-5-look-around-the-machine)
6. [Fix problems](#part-6-fix-problems)

Parts 1 and 2 are enough to start. Come back for the rest when you need it.

---

## Part 1: The browser editor

This is VS Code in a browser tab. It works on any computer, including a college PC.

### Open it

Go to <https://dev.amanydv.in>, enter your email address, then the code you receive by email.

A **Chat** panel may be open on the right. You don't need it, so close it with the **×**.

### Open a terminal

Click the **☰** menu at the top left, then **Terminal > New Terminal**.

Commands you type here run on the cloud machine. Paste with `Ctrl+V` or `Ctrl+Shift+V`. If the browser asks whether the page may use the clipboard, allow it.

### Make a folder for your work

1. In the terminal:

   ```bash
   mkdir -p ~/practice
   ```

2. Choose **☰ > File > Open Folder**, pick `practice` and click **OK**. The page reloads with your folder on the left.
3. Open a terminal again. The editor asks whether you trust the folder. It's yours, so choose **Trust Folder & Continue**.

The terminal now starts inside `practice`.

### Write and run a file

1. Move the mouse over the folder name on the left and click the **New File** icon. Call the file `server.mjs`.
2. Paste this:

   ```js
   import { createServer } from 'node:http'

   const server = createServer((request, response) => {
     response.end('Hello from the cloud machine')
   })

   server.listen(3000, () => console.log('Running on port 3000'))
   ```

3. Run it in the terminal:

   ```bash
   node server.mjs
   ```

Files save by themselves. `Ctrl+C` in the terminal stops the program.

### See your web app

While the app runs on port **3000**, open <https://preview.amanydv.in>. It has the same login as the editor, so only people Aman has allowed can see it.

The editor also offers an **Open in Browser** button. Use the preview address instead, because some apps, such as React ones, show a blank page with the button.

For a React app made with Vite, put this in `vite.config.js`, so that it uses port 3000 and accepts the preview address:

```js
server: {
  host: '127.0.0.1',
  port: 3000,
  allowedHosts: ['preview.amanydv.in'],
},
```

### Good to know

- You can close the tab at any time. Your files stay, and containers keep running.
- Push your code to GitHub often, so that there is always a second copy.

---

## Part 2: Databases with Docker

You can run these commands in any terminal on the cloud machine: the browser editor, your own VS Code connected to it, or SSH.

Each database runs in its own container: a small, separate box that Docker starts and stops for you. Run the start command once, then connect with the link.

| Database | Link |
|---|---|
| [Redis](#redis) | `redis://localhost:6379` |
| [Postgres](#postgres) | `postgresql://student:example@localhost:5432/practice` |
| [MongoDB](#mongodb) | `mongodb://student:example@localhost:27017/practice?authSource=admin` |

### Redis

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

### Postgres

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

### MongoDB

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

### Everyday commands

These work for all three. Replace `redis` with `postgres` or `mongo`.

| Command                         | What it does                                                   |
| ------------------------------- | -------------------------------------------------------------- |
| `docker ps`                   | Show running containers                                        |
| `docker ps -a`                | Show stopped ones too                                          |
| `docker logs redis`           | Show what it printed. Look here first when something fails     |
| `docker stop redis`           | Stop it. The data stays                                        |
| `docker start redis`          | Start it again                                                 |
| `docker rm -f redis`          | Remove the container. The data stays in the volume             |
| `docker volume ls`            | Show the volumes                                               |
| `docker volume rm redis-data` | **Delete the data for good.** Remove the container first |

After `docker rm -f`, the same `docker run` command brings the container back with its old data.

### How to read a link

```
postgresql://student:example@localhost:5432/practice
    |           |       |        |      |      |
  type        user  password  machine  port  database
```

Redis has no user, password or database name here, so its link is shorter. MongoDB needs `?authSource=admin` at the end, because it keeps its users in a database called `admin`.

`localhost` means "this same machine", so the right link depends on where your code runs:

| Where your code runs | Machine and port in the link |
|---|---|
| On the cloud machine: ways 1, 2 and 4 | `localhost:5432` |
| On your laptop: way 3 | `localhost:5432`, while the [SSH tunnel](#option-b-keep-the-code-on-your-laptop) is open |
| In another container | `postgres:5432`, the container's name. See [below](#connect-from-another-container) |

`dev.amanydv.in:5432` does not work. That address only carries the editor.

### What the start command means

| Part                         | Meaning                                                                                                               |
| ---------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| `docker run`               | Create a container from an image and start it. The image is downloaded the first time                                 |
| `-d`                       | Run it in the background, so you get your terminal back                                                               |
| `--name redis`             | The name you use in other commands                                                                                    |
| `--restart unless-stopped` | Start it again after a crash or a machine restart, unless you stopped it                                              |
| `-p 127.0.0.1:6379:6379`   | The port on the cloud machine, then the port inside the container. `127.0.0.1` means only this machine can reach it |
| `-e NAME=value`            | A setting for the program inside                                                                                      |
| `-v redis-data:/data`      | Keep the data in a volume called `redis-data`, outside the container                                                |
| `redis:8-alpine`           | The image and its version                                                                                             |

The link uses the **first** port. With `-p 127.0.0.1:5433:5432`, the Postgres link has `localhost:5433`.

### Connect from another container

You only need this when your own app also runs in a container.

Inside a container, `localhost` is that container itself. Put both on the same network and use the name instead:

```bash
docker network create apps
```

```bash
docker network connect apps redis
```

Do the same for `postgres` and `mongo` if you need them. Start your own container with `--network apps`, and use these links in it:

| Container | Link                                                                |
| --------- | ------------------------------------------------------------------- |
| Redis     | `redis://redis:6379`                                              |
| Postgres  | `postgresql://student:example@postgres:5432/practice`             |
| MongoDB   | `mongodb://student:example@mongo:27017/practice?authSource=admin` |

Here the port is always the one inside the container, the second number after `-p`.

---

## Part 3: Connect with SSH

SSH opens a terminal on the cloud machine from your laptop. You need it for ways 2, 3 and 4. You don't need it for the browser editor.

### What you need

Aman sends you:

- a file called `private-key`. It logs you in, so never share it or upload it anywhere
- its passphrase, sent separately
- your username and the server's address. In the commands below, put them in place of `YOUR_USERNAME` and `SERVER_ADDRESS`

### Connect

These steps are for Windows 10 or 11.

**1. Move `private-key` into your user folder.** Open Windows Terminal or PowerShell. This opens the folder:

```powershell
explorer $HOME
```

**2. Connect:**

```powershell
ssh -p 2222 -i ~/private-key YOUR_USERNAME@SERVER_ADDRESS
```

| Part | Meaning |
|---|---|
| `-p 2222` | The port your machine listens on. Without it, you reach a different machine, which refuses you |
| `-i ~/private-key` | The key to log in with. `~` is your user folder |
| `YOUR_USERNAME@SERVER_ADDRESS` | Who you are, and where to connect |

The first time, it shows a fingerprint and asks whether to continue. To check that it's the right machine, run this in the [browser editor's terminal](#open-a-terminal) and compare the two:

```bash
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

If they are the same, type `yes`. If not, type `no` and tell Aman.

Then type the passphrase. Nothing appears while you type it. When the prompt changes to the cloud machine's, you are in. `exit` closes the connection.

You use the same command and the same key every time.

**3. If you want your own passphrase**, change it on the laptop:

```powershell
ssh-keygen -p -f $HOME\private-key
```

Use the key only on your own laptop. On a shared or college computer, use the browser editor.

---

## Part 4: VS Code on your own laptop

First, make sure that the command in [Part 3](#part-3-connect-with-ssh) works. Then choose one:

| | Option A (recommended) | Option B |
|---|---|---|
| Your code is | On the cloud machine | On your laptop |
| Your code runs | On the cloud machine | On your laptop |
| Databases run | On the cloud machine | On the cloud machine |
| Keep an SSH window open | No | Yes |
| Install on the laptop | VS Code | VS Code and Node |

Choose A if you can. Your files are then the same ones you see in the browser editor, and the links work without a tunnel. VS Code uses more of the laptop's memory than a browser tab, so if the laptop gets slow, go back to the browser editor.

### Option A: Connect VS Code to the cloud machine (recommended)

**Set it up once:**

1. In VS Code, open **Extensions** and install **Remote - SSH** by Microsoft.
2. Press `F1`, choose **Remote-SSH: Add New SSH Host** and paste your command:

   ```
   ssh -p 2222 -i ~/private-key YOUR_USERNAME@SERVER_ADDRESS
   ```

3. It asks where to save this. Choose the first file in the list.

**Use it:**

1. Press `F1`, choose **Remote-SSH: Connect to Host** and pick the server's address. A new window opens.
2. If it asks, choose **Linux**, then type your passphrase. The first time takes longer, because VS Code installs a part of itself on the cloud machine.
3. The bottom left corner now shows **SSH:** and the address. This window works on the cloud machine.
4. Choose **File > Open Folder** and pick your folder, for example `practice`.

**Terminal > New Terminal** is now a terminal on the cloud machine. Start databases as in [Part 2](#part-2-databases-with-docker), and use the same links.

When you start a web app, VS Code offers to open it. For port 3000 that's <http://localhost:3000> on your laptop, and <https://preview.amanydv.in> works too.

To leave, choose **File > Close Remote Connection**.

### Option B: Keep the code on your laptop

Your code runs on the laptop and reaches the databases through an SSH tunnel:

```
your code  ->  localhost:5432 on the laptop  ->  SSH  ->  localhost:5432 on the cloud machine  ->  Postgres
```

Nothing is opened to the internet, and the laptop doesn't need Docker.

**1. Connect with a tunnel, and leave the window open (laptop).** It's the usual command with a `-L` part for each container. For Postgres:

```powershell
ssh -p 2222 -i ~/private-key -L 5432:localhost:5432 YOUR_USERNAME@SERVER_ADDRESS
```

For all three:

```powershell
ssh -p 2222 -i ~/private-key -L 6379:localhost:6379 -L 5432:localhost:5432 -L 27017:localhost:27017 YOUR_USERNAME@SERVER_ADDRESS
```

`-L 5432:localhost:5432` sends port 5432 on the laptop to port 5432 on the cloud machine. You also get the normal terminal. The tunnel stays open as long as this window is connected.

**2. Start the databases in that window**, as in [Part 2](#part-2-databases-with-docker). If they are already running, skip this.

**3. Open your project in VS Code on the laptop**, as usual. The links are the same as in Part 2:

| Database | Link |
|---|---|
| Redis | `redis://localhost:6379` |
| Postgres | `postgresql://student:example@localhost:5432/practice` |
| MongoDB | `mongodb://student:example@localhost:27017/practice?authSource=admin` |

When you close the SSH window, the links stop working on the laptop. The databases keep running, and the links work again the next time you connect with the tunnel.

#### Use a database app

Apps such as DBeaver, pgAdmin and MongoDB Compass also work while the tunnel is open. They take the link or these values:

| Field    | Postgres      | MongoDB                                                     | Redis         |
| -------- | ------------- | ----------------------------------------------------------- | ------------- |
| Host     | `localhost` | `localhost`                                               | `localhost` |
| Port     | `5432`      | `27017`                                                   | `6379`      |
| User     | `student`   | `student`                                                 | leave empty   |
| Password | `example`   | `example`                                                 | leave empty   |
| Database | `practice`  | `practice`, with `admin` as the authentication database | leave empty   |

#### If the laptop already uses a port

This happens when Postgres is also installed on the laptop. Change the first number after `-L`:

```powershell
ssh -p 2222 -i ~/private-key -L 5433:localhost:5432 YOUR_USERNAME@SERVER_ADDRESS
```

On the laptop, the link now has `localhost:5433`. Nothing changes on the cloud machine.

---

## Part 5: Look around the machine

These work in any terminal on the cloud machine.

| Command                                        | What it shows                                                  |
| ---------------------------------------------- | -------------------------------------------------------------- |
| `docker ps`                                  | Running containers                                             |
| `docker stats`                               | Memory and CPU of each container, live. `Ctrl+C` leaves      |
| `docker logs -f redis`                       | A container's output, live. `Ctrl+C` leaves                  |
| `docker system df`                           | Disk space used by Docker                                      |
| `htop`                                       | All programs, live. `q` leaves                               |
| `free -h`                                    | Memory. Look at `available`                                  |
| `df -h /`                                    | Disk space                                                     |
| `ss -ltn`                                    | Open ports. `127.0.0.1` means only this machine can reach it |
| `systemctl status code-server@$USER`         | Whether the browser editor is running. `q` leaves            |
| `sudo journalctl -u code-server@$USER -n 50` | The editor's last 50 log lines. `q` leaves                   |

If the browser editor stops responding, [connect with SSH](#part-3-connect-with-ssh) and restart it:

```bash
sudo systemctl restart code-server@$USER
```

### Copy files

Run these on the laptop. The first copies a file to your home folder on the cloud machine, the second copies it back:

```powershell
scp -P 2222 -i ~/private-key notes.txt YOUR_USERNAME@SERVER_ADDRESS:
```

```powershell
scp -P 2222 -i ~/private-key YOUR_USERNAME@SERVER_ADDRESS:notes.txt .
```

With `scp`, the `P` for the port is a capital letter. The `:` and the `.` at the end are part of the commands.

### Keep a program running

Containers keep running after you disconnect. For any other program, start `tmux` first and run the program inside it. Leave with `Ctrl+B`, then `D`. Come back later with `tmux attach`.

---

## Part 6: Fix problems

### Containers and databases

| What you see                                       | What to do                                                                                                                |
| -------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `The container name "/redis" is already in use`  | It already exists. Run `docker start redis`, or remove it with `docker rm -f redis` and run it again                  |
| `port is already allocated`                      | Another container uses that port. Find it with `docker ps`, or change the first port number                             |
| `ECONNREFUSED` or `Connection refused`         | The container isn't running. Check `docker ps -a`, then `docker logs`                                                 |
| `the database system is starting up`             | Wait a few seconds and try again                                                                                          |
| MongoDB says `Authentication failed`             | Check that the link ends with `?authSource=admin`                                                                       |
| You changed a password, but only the old one works | The password is set when the volume is first created. To start again with empty data, remove the container and its volume |

### SSH and the tunnel

| What you see                                                          | What to do                                                                                                                                                                   |
| --------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Identity file ... not accessible` | The key isn't where the command looks. Check that `private-key` is in your user folder, and that its name has no ending such as `.txt` |
| `Permission denied (publickey)` | Check that the command has `-p 2222`, the right username and `-i ~/private-key`. If it does, ask Aman |
| `UNPROTECTED PRIVATE KEY FILE`                                      | Other accounts on the laptop can read the key. Run the command below this table                                                                                              |
| `Connection timed out` | Check the address. Some college and office networks block this connection, so also try a phone hotspot |
| `REMOTE HOST IDENTIFICATION HAS CHANGED`                            | The machine has a different fingerprint than before. Stop and ask Aman before you continue                                                                                   |
| `Address already in use` when you connect | A tunnel is already open in another window, or [the laptop uses that port itself](#if-the-laptop-already-uses-a-port) |
| `open failed: connect failed: Connection refused` in the SSH window | The tunnel works, but that container isn't running. Start it                                                                                                                 |
| `ECONNREFUSED` on the laptop | The SSH window is closed, or the command had no `-L` for that port. Connect with the tunnel again |

This makes the key readable by your account only:

```powershell
icacls $HOME\private-key /inheritance:r /grant:r "${env:USERNAME}:F"
```

If you lose the laptop, or someone else may have the key, tell Aman straight away. You can also stop the key yourself: in the browser editor, delete the line that ends with `her-laptop` from `~/.ssh/authorized_keys`.

### Web apps

| What you see | What to do |
|---|---|
| An error page at `preview.amanydv.in` | Nothing is running on port 3000. Start your app and check its port |
| `EADDRINUSE` with port 3000 | Something already uses port 3000. Stop the other program, or look for a container in `docker ps` |
| `Blocked request. This host is not allowed` | Add `allowedHosts` to `vite.config.js`, as in [See your web app](#see-your-web-app) |
| A blank page with `/proxy/3000/` in the address | Use <https://preview.amanydv.in> instead |

### Passwords

`example` is fine here, because these ports can't be reached from the internet. Keep the `127.0.0.1` in `-p`, and use a real password for anything you put online. Keep real links in a `.env` file that is listed in `.gitignore`, not in your code.

In a link, some characters in a password need a code: `@` becomes `%40`, `:` becomes `%3A`, `/` becomes `%2F` and `#` becomes `%23`.
