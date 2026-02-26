# Apache Tomcat on AWS Free Tier (Ubuntu 22.04) — Clean Installation Guide

A battle-tested, beginner-friendly guide to deploying Apache Tomcat on AWS Free Tier. Every step in this guide has been verified through real installation — no trial and error.

---

## 📌 What is Apache Tomcat?

Apache Tomcat is an open-source **web server and servlet container** used to run Java-based web applications. It is one of the most widely used application servers in the DevOps and Java ecosystem.

In simple terms: if a developer writes a Java web application, Tomcat is what hosts and serves it — just like Nginx serves HTML websites, Tomcat serves Java applications packaged as `.war` files.

### Why Tomcat Matters in DevOps

- Standard server for deploying Java applications (Spring Boot, JSP, Servlets)
- Integrates directly with Jenkins CI/CD pipelines for automated deployments
- Essential knowledge for any DevOps engineer working in a Java environment
- Runs in virtually every enterprise Java environment worldwide

---

## 📋 Prerequisites

- An AWS account (Free Tier eligible)
- A `.pem` key pair file for SSH access
- Git Bash (Windows) or Terminal (Mac/Linux)
- Basic familiarity with the command line

---

## ⚠️ Critical Lessons From Real Installation

> These are real mistakes discovered during installation — read before you start:

- **Java path matters** — Ubuntu 22.04 installs Java at `/usr/lib/jvm/java-1.17.0-openjdk-amd64` NOT `/usr/lib/jvm/java-17-openjdk-amd64`. Always verify with `sudo update-java-alternatives -l`
- **Systemd service type** — Use `Type=simple` with `catalina.sh run`, NOT `Type=forking` with `startup.sh`
- **Run as ubuntu user** — Use `User=ubuntu` in the service file, not a separate tomcat user
- **Tomcat version** — Always check the latest version at [tomcat.apache.org](https://tomcat.apache.org) before downloading. Older versions get removed from the CDN
- **Manager context.xml** — Do NOT add `allow=".*"` to RemoteCIDRValve — it breaks the manager deployment. Simply remove the Valve line entirely
- **Bitdefender users** — Disable or whitelist your EC2 IP — Bitdefender blocks SonarQube and Tomcat redirects

---

## 🗂️ Step 1: Create GitHub Repository

1. Go to [github.com](https://github.com) → **+** → **New repository**
2. Fill in:

   | Field | Value |
   |---|---|
   | Name | `tomcat-aws-setup` |
   | Description | `Clean Apache Tomcat installation on AWS Free Tier — battle tested` |
   | Visibility | **Public** |
   | Add README | **Do NOT check — we have our own** |

3. Click **Create repository** — push files after installation

---

## ☁️ Step 2: Launch EC2 Instance on AWS

### 2.1 — In AWS Console → EC2 → Launch Instance

**Name:** `tomcat-server`

**AMI:** Ubuntu Server 22.04 LTS ✅ Free tier eligible

**Instance type:** `t2.micro` ✅ Free tier eligible

**Key pair:**
- Click **Create new key pair**
- Name: `tomcat-key`
- Type: **RSA**
- Format: **.pem**
- Click **Create key pair** — downloads automatically
- ⚠️ **Keep this file safe — you cannot SSH without it**

**Network Settings → Edit → Create security group `tomcat-sg`:**

| Type | Protocol | Port | Source | Purpose |
|---|---|---|---|---|
| SSH | TCP | 22 | My IP | Secure SSH from your laptop only |
| Custom TCP | TCP | 8080 | Anywhere (0.0.0.0/0) | Tomcat web interface |
| HTTP | TCP | 80 | Anywhere (0.0.0.0/0) | Standard web traffic |

**Storage:** Change **8 GiB** to **20 GiB** (still free tier)

Click **Launch instance** → wait for 🟢 **Running** → copy **Public IPv4 address**

---

## 🔌 Step 3: Connect to Your EC2 Instance

Open **Git Bash** (Windows) or **Terminal** (Mac/Linux):

```bash
# Navigate to where your key downloaded
cd Downloads

# Fix key permissions — SSH will refuse the key without this
chmod 400 tomcat-key.pem

# Connect to your instance (replace YOUR_PUBLIC_IP)
ssh -i tomcat-key.pem ubuntu@YOUR_PUBLIC_IP
```

Type `yes` when prompted.

✅ You should see: `ubuntu@ip-172-31-xx-xx:~$`

> **SSH timing out?** Go to AWS → EC2 → Security Groups → Edit inbound rules → confirm SSH port 22 is set to **My IP**. Your home IP may have changed — update it and try again.

---

## 🔄 Step 4: Update the Server

Always update before installing anything:

```bash
sudo apt update && sudo apt upgrade -y
```

This takes 1–2 minutes.

---

## ☕ Step 5: Install Java

Tomcat requires Java. We install OpenJDK 17 — the current LTS version:

```bash
sudo apt install openjdk-17-jdk -y
```

Verify installation:
```bash
java -version
```

Expected output:
```
openjdk version "17.x.x" ...
```

Now get the **exact Java path** — you will need this in Step 8:
```bash
sudo update-java-alternatives -l
```

Note the path shown. It will look like:
```
java-1.17.0-openjdk-amd64   1711   /usr/lib/jvm/java-1.17.0-openjdk-amd64
```

> ⚠️ **Copy this path exactly** — it is used in the systemd service file. A wrong path causes the service to fail.

---

## 📦 Step 6: Download and Install Tomcat

### 6.1 — Check the latest Tomcat version

Before downloading, check what version is currently available:

```bash
wget https://dlcdn.apache.org/tomcat/tomcat-10/ -O - 2>/dev/null | grep -o 'v10\.[0-9]*\.[0-9]*' | head -1
```

This shows the exact current version (e.g. `v10.1.52`). Use this version in the next step.

### 6.2 — Download Tomcat (replace VERSION with what you found above)

```bash
cd /tmp
wget https://dlcdn.apache.org/tomcat/tomcat-10/VERSION/bin/apache-tomcat-VERSION.tar.gz
```

Example (using v10.1.52):
```bash
wget https://dlcdn.apache.org/tomcat/tomcat-10/v10.1.52/bin/apache-tomcat-10.1.52.tar.gz
```

### 6.3 — Create installation directory and extract

```bash
sudo mkdir /opt/tomcat
sudo tar -xzf /tmp/apache-tomcat-10.1.52.tar.gz -C /opt/tomcat --strip-components=1
```

### 6.4 — Set correct ownership and permissions

```bash
sudo chown -R ubuntu:ubuntu /opt/tomcat
chmod +x /opt/tomcat/bin/*.sh
```

### 6.5 — Verify extraction succeeded

```bash
sudo ls /opt/tomcat/bin/
```

You should see files including `startup.sh`, `shutdown.sh`, `catalina.sh`. If this directory is empty, the extraction failed — repeat Step 6.2 and 6.3.

---

## ⚙️ Step 7: Test Tomcat Starts Manually

Before setting up the service, confirm Tomcat runs correctly:

```bash
/opt/tomcat/bin/startup.sh
```

Expected output:
```
Using CATALINA_BASE:   /opt/tomcat
Using CATALINA_HOME:   /opt/tomcat
Tomcat started.
```

Check it's running:
```bash
ps aux | grep tomcat
```

You should see a Java process. Now stop it before creating the service:
```bash
/opt/tomcat/bin/shutdown.sh
sleep 3
```

---

## 🔁 Step 8: Create the Systemd Service

This is the correct, battle-tested service configuration that works on Ubuntu 22.04:

```bash
sudo nano /etc/systemd/system/tomcat.service
```

Paste this **exactly** — replace the JAVA_HOME path with the one you noted in Step 5:

```ini
[Unit]
Description=Apache Tomcat
After=network.target

[Service]
Type=simple
User=ubuntu
Group=ubuntu
Environment="JAVA_HOME=/usr/lib/jvm/java-1.17.0-openjdk-amd64"
Environment="CATALINA_HOME=/opt/tomcat"
Environment="CATALINA_BASE=/opt/tomcat"
Environment="CATALINA_PID=/opt/tomcat/temp/tomcat.pid"

ExecStart=/bin/bash /opt/tomcat/bin/catalina.sh run
ExecStop=/bin/bash /opt/tomcat/bin/catalina.sh stop
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
```

Save: `Ctrl + X` → `Y` → `Enter`

> ⚠️ **Why these specific settings?**
> - `Type=simple` with `catalina.sh run` keeps Tomcat in the foreground so systemd can track it. Using `Type=forking` with `startup.sh` causes systemd to think Tomcat failed immediately.
> - `User=ubuntu` matches the file ownership we set in Step 6.4. Using a separate tomcat user causes permission errors.

---

## ▶️ Step 9: Start and Enable Tomcat

```bash
# Reload systemd to register the new service
sudo systemctl daemon-reload

# Start Tomcat
sudo systemctl start tomcat

# Enable auto-start on server reboot
sudo systemctl enable tomcat

# Verify it is running
sudo systemctl status tomcat
```

You should see:
```
Active: active (running)
```

---

## 🌐 Step 10: Access Tomcat in Browser

Open your browser and go to:
```
http://YOUR_PUBLIC_IP:8080
```

You should see the **Apache Tomcat** welcome page with the cat logo and a green success banner. 🐱

✅ **Tomcat is running!**

---

## 👤 Step 11: Configure Tomcat Manager

The Manager UI allows you to deploy and manage applications through the browser.

### 11.1 — Add admin user

```bash
nano /opt/tomcat/conf/tomcat-users.xml
```

Find `</tomcat-users>` at the very bottom and add these lines **just before it:**

```xml
<role rolename="manager-gui"/>
<role rolename="admin-gui"/>
<user username="admin" password="Admin@12345" roles="manager-gui,admin-gui"/>
```

Save: `Ctrl + X` → `Y` → `Enter`

### 11.2 — Allow remote access to Manager

> ⚠️ **Critical:** Do NOT add `allow=".*"` — this breaks the manager deployment entirely. The correct fix is to remove the Valve line completely.

```bash
nano /opt/tomcat/webapps/manager/META-INF/context.xml
```

Replace the **entire file content** with this:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Context antiResourceLocking="false" privileged="true" >
  <CookieProcessor className="org.apache.tomcat.util.http.Rfc6265CookieProcessor"
                   sameSiteCookies="strict" />
  <Manager sessionAttributeValueClassNameFilter="java\.lang\.(?:Boolean|Integer|Long|Number|String)|org\.apache\.catalina\.filters\.CsrfPreventionFilter\$LruCache(?:\$1)?|java\.util\.(?:Linked)?HashMap"/>
</Context>
```

Save: `Ctrl + X` → `Y` → `Enter`

### 11.3 — Restart Tomcat

```bash
sudo systemctl restart tomcat
```

### 11.4 — Access Manager UI

```
http://YOUR_PUBLIC_IP:8080/manager/html
```

Login: `admin` / `Admin@12345`

---

## 🚀 Step 12: Deploy a Sample WAR File

A WAR file (Web Application Archive) is how Java apps are packaged for deployment.

```bash
cd /tmp
wget https://tomcat.apache.org/tomcat-10.1-doc/appdev/sample/sample.war
cp sample.war /opt/tomcat/webapps/
```

Wait 30 seconds then visit:
```
http://YOUR_PUBLIC_IP:8080/sample
```

You should see the **Hello World** Java sample application. 🎉

---

## ✅ Verify Everything Is Working

```bash
# Service status
sudo systemctl status tomcat

# Live logs
sudo tail -f /opt/tomcat/logs/catalina.out

# Confirm port is listening
sudo ss -tlnp | grep 8080
```

---

## 🔄 Useful Tomcat Commands

```bash
sudo systemctl start tomcat      # Start
sudo systemctl stop tomcat       # Stop
sudo systemctl restart tomcat    # Restart
sudo systemctl status tomcat     # Check status
sudo tail -f /opt/tomcat/logs/catalina.out  # Live logs
```

---

## 🐛 Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| SSH connection timeout | Security group missing port 22 | Add SSH inbound rule with My IP |
| Port 8080 not accessible | Security group missing port 8080 | Add Custom TCP 8080 inbound rule |
| `Active: failed` on systemctl | Wrong JAVA_HOME path | Run `sudo update-java-alternatives -l` and update the path in tomcat.service |
| Tomcat starts manually but not via systemd | Wrong service Type | Confirm `Type=simple` and `catalina.sh run` in service file |
| Manager shows 404 | Valve error in context.xml | Replace context.xml content with the version in Step 11.2 |
| Manager shows 403 | Wrong credentials | Check tomcat-users.xml has correct roles and password |
| WAR not deploying | Wrong permissions | Run `chown ubuntu:ubuntu /opt/tomcat/webapps/your.war` |
| IP changed after restart | EC2 gets new public IP on restart | Get new IP from AWS Console → Instances |

---

## 📌 Architecture Overview

```
Your Laptop / Browser
        │
        │ HTTP :8080
        ▼
AWS EC2 t2.micro (Ubuntu 22.04)
        │
        │ systemd (Type=simple, User=ubuntu)
        ▼
Apache Tomcat 10.1
    /opt/tomcat/
        │
        ├── webapps/ROOT     → default welcome page
        ├── webapps/manager  → manager UI
        └── webapps/sample   → your deployed WAR
```

---

## 🔮 Next Steps

- Integrate Tomcat with **Jenkins** for automated WAR deployments
- Connect **SonarQube** to scan Java code before deployment
- Use **Nexus** to store and version your WAR files
- Set up a complete pipeline:

```
Code → GitHub → Jenkins → SonarQube → Nexus → Tomcat
```

---

## 📄 License

Open source and free to use. Fork, modify, and share.

---
**Update 1 — Add this to the Critical Lessons section:**
```
- **JAVA_HOME must be path only** — when setting JAVA_HOME in the service file, 
  use only the path e.g. `/usr/lib/jvm/java-1.17.0-openjdk-amd64` 
  NOT the full output of `update-java-alternatives -l`
```

**Update 2 — Add tomcat-users.xml to the troubleshooting table:**
```
| Manager login fails | Admin user not added to tomcat-users.xml | 
Add roles and user just before </tomcat-users> |

------
------
*Created by Roland Agodzo | DevOps Setup Guide Series*
