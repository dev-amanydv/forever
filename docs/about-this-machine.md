# About this machine

> ## Use ChatGPT to understand this
>
> You don't need to know any of this before you start. **When something here is unclear, ask ChatGPT.** Copy this whole page into a chat and send this with it:
>
> ```
> This page describes a cloud machine I use for learning to code.
> Explain it to me step by step, in simple words, with everyday examples.
> I am a beginner. Stop after each part and ask me if I understood.
> ```
>
> - **Never paste** your `private-key` file, its passphrase, a login code, or real passwords and tokens. This page has none of them, so it is safe to copy.
> - ChatGPT can't see this machine. When something fails, paste the command you ran and the full error.
> - It can be wrong. Before you run a command with `sudo` or `rm`, ask it what the command does and what it could delete.

1. [What this is](#1-what-this-is)
2. [The whole picture](#2-the-whole-picture)
3. [What each part does](#3-what-each-part-does)
4. [What happens when you use it](#4-what-happens-when-you-use-it)
5. [Limits and safety](#5-limits-and-safety)
6. [Look around yourself](#6-look-around-yourself)
7. [Questions to ask ChatGPT](#7-questions-to-ask-chatgpt)

---

## 1. What this is

This is your own Linux computer, running in a data centre. Your laptop only shows it to you. The code, databases and apps all run here, so a slow laptop doesn't matter, and your work keeps running after you close the browser.

It runs Ubuntu 24.04, a common choice for real servers. What you learn here works on other Ubuntu machines too.

You are the administrator. You can install anything with `sudo`, and you can break things without harming anyone else's work.

## 2. The whole picture

I rent one server from Oracle, called a VPS. Your machine is a separate, closed-off part of it.

```
                    Your laptop
          |                            |
       Browser                    SSH command
    dev.amanydv.in                 port 2222
          |                            |
   Cloudflare login                Your key
   (code by email)              (private-key)
          |                            |
        tunnel                         |
          v                            v
+---------------- The server (VPS) ----------------+
|                                                  |
|   My projects        Your machine                |
|                      +-------------------------+ |
|   blocked from       | Editor     code-server  | |
|   your machine,      | Terminal   SSH server   | |
|   and yours     X    | Web server Caddy        | |
|   from them          | Tunnel     cloudflared  | |
|                      | Containers Docker       | |
|                      | Your files and apps     | |
|                      +-------------------------+ |
+--------------------------------------------------+
```

Both ways in lead to the same place: the same user, the same files, the same running programs. If one stops working, use the other.

There are containers at two levels, which can be confusing:

- **Your whole machine is a container**, made with a tool called Incus. It behaves like a full computer.
- **Inside it, you run Docker containers**. Each one usually holds a single program, such as a database.

## 3. What each part does

| Part | What it does |
|---|---|
| **VPS** | The rented server that everything runs on |
| **Incus** | Splits off your machine from the rest of the server |
| **Ubuntu** | The operating system, like Windows on your laptop |
| **SSH** | Opens a terminal on this machine from your laptop, using a key instead of a password |
| **code-server** | VS Code in a browser tab |
| **Cloudflare Tunnel** | Connects web addresses to this machine without opening it to the whole internet |
| **Cloudflare Access** | The login page that emails you a code |
| **Docker** | Runs databases and other programs in small, separate boxes |
| **Caddy** | A web server. It receives visitors and passes them to the right app |
| **Node and Python** | Run the code you write |

## 4. What happens when you use it

### You open the editor

1. Your browser goes to <https://dev.amanydv.in>.
2. Cloudflare asks for your email address and sends you a code.
3. After the login, the tunnel carries the page from this machine to your browser.
4. You type in the browser, but the files and the terminal are here.

### You connect with SSH

1. You run the `ssh` command on your laptop.
2. The server passes port 2222 straight to your machine.
3. Your machine checks your key. Passwords are not accepted.
4. You get a terminal, with the same files as in the editor.

### You run an app

1. You start it, for example with `npm run dev`, and it listens on a port such as 3000.
2. A port is like a numbered door. Each program needs its own.
3. If the app uses port 3000, you can see it at <https://preview.amanydv.in>, after the same login.

### You put an app online

1. Caddy listens on port 80 and looks at the address each visitor asked for.
2. You tell it which app belongs to which address in `/etc/caddy/Caddyfile`.
3. The address must also be connected to a tunnel. Ask me for one, or to help you use your own domain.

### Your addresses

| Address | What it shows | Who can open it |
|---|---|---|
| `dev.amanydv.in` | The editor and terminal | Only after login |
| `preview.amanydv.in` | Your app on port 3000 | Only after login |
| `forever.amanydv.in` | What Caddy serves on port 80 | Only after login |

## 5. Limits and safety

- **Memory:** 6 GB for everything together. If you use more, Linux stops one of your programs.
- **Disk:** about 96 GB, for your files, Docker and the nightly copies.
- **Nightly copies:** the whole machine is saved every night at about 2 am and kept for 7 days. If you break something, tell me and I can take it back to an earlier night. Everything newer than that copy is lost.
- **That is not a backup.** The copies are on the same disk. Push your code to GitHub often.
- **Privacy:** the people who manage the server, including me, can technically see the files here. Don't keep private things on it.

Leave these alone, because your own access depends on them:

| Don't change | Why |
|---|---|
| Port 8080 | The editor uses it. Run your apps on another port, such as 3000 |
| The `cloudflared` service | It is the tunnel to your browser |
| `~/.ssh/authorized_keys` | It decides which keys can log in |

If you do break them, tell me. It can be fixed.

## 6. Look around yourself

These commands only show things. They change nothing.

| Command | What it shows |
|---|---|
| `whoami` | Your username |
| `free -h` | Memory, used and free |
| `df -h /` | Disk space |
| `docker ps` | Docker containers that are running |
| `ss -ltn` | Ports in use |
| `systemctl status caddy` | Whether the web server is running. Press `q` to leave |
| `cat /etc/caddy/Caddyfile` | The web server's settings |
| `htop` | Everything that is running. Press `q` to leave |

Run one, then paste the result into ChatGPT and ask what each line means.

## 7. Questions to ask ChatGPT

Paste this page first, then try these, one at a time:

```
What is the difference between my laptop, the VPS and my machine on it?
```

```
What is a container, and why is my whole machine one if I also run Docker inside it?
```

```
What is a port? Use my editor on 8080 and my app on 3000 as examples.
```

```
Follow one visit to preview.amanydv.in from my browser to my app and back.
```

```
How does an SSH key work, and why is it safer than a password?
```

```
Quiz me on this page with five easy questions, one at a time.
```

If ChatGPT and this machine don't seem to agree, ask me.
