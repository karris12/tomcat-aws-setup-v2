#!/bin/bash
# =============================================================
# Apache Tomcat Setup Script — Clean & Battle-Tested
# AWS Free Tier | Ubuntu 22.04
# Author: Roland Agodzo
# Version: 2.0 (verified through real installation)
# =============================================================

set -e  # Exit immediately on any error

echo "============================================"
echo "  Apache Tomcat — Clean Installation"
echo "  AWS Free Tier | Ubuntu 22.04"
echo "============================================"

# --- Step 1: Update System ---
echo ""
echo "[1/6] Updating system packages..."
sudo apt update -y && sudo apt upgrade -y
echo "✅ System updated"

# --- Step 2: Install Java ---
echo ""
echo "[2/6] Installing OpenJDK 17..."
sudo apt install openjdk-17-jdk -y

JAVA_HOME_PATH=$(sudo update-java-alternatives -l | awk '{print $3}' | head -1)
echo "✅ Java installed at: ${JAVA_HOME_PATH}"

# --- Step 3: Get Latest Tomcat Version and Download ---
echo ""
echo "[3/6] Finding latest Tomcat version..."
TOMCAT_VERSION=$(wget https://dlcdn.apache.org/tomcat/tomcat-10/ -O - 2>/dev/null | grep -o 'v10\.[0-9]*\.[0-9]*' | head -1 | sed 's/v//')
echo "✅ Latest version: ${TOMCAT_VERSION}"

echo "Downloading Apache Tomcat ${TOMCAT_VERSION}..."
cd /tmp
wget -q "https://dlcdn.apache.org/tomcat/tomcat-10/v${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION}.tar.gz"
echo "✅ Downloaded successfully"

# --- Step 4: Install Tomcat ---
echo ""
echo "[4/6] Installing Tomcat..."
sudo mkdir -p /opt/tomcat
sudo tar -xzf "/tmp/apache-tomcat-${TOMCAT_VERSION}.tar.gz" -C /opt/tomcat --strip-components=1

# Set correct ownership and permissions
sudo chown -R ubuntu:ubuntu /opt/tomcat
chmod +x /opt/tomcat/bin/*.sh
echo "✅ Tomcat installed to /opt/tomcat"

# --- Step 5: Create Systemd Service ---
echo ""
echo "[5/6] Creating systemd service..."
sudo tee /etc/systemd/system/tomcat.service > /dev/null <<EOF
[Unit]
Description=Apache Tomcat
After=network.target

[Service]
Type=simple
User=ubuntu
Group=ubuntu
Environment="JAVA_HOME=${JAVA_HOME_PATH}"
Environment="CATALINA_HOME=/opt/tomcat"
Environment="CATALINA_BASE=/opt/tomcat"
Environment="CATALINA_PID=/opt/tomcat/temp/tomcat.pid"

ExecStart=/bin/bash /opt/tomcat/bin/catalina.sh run
ExecStop=/bin/bash /opt/tomcat/bin/catalina.sh stop
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
echo "✅ Systemd service created with JAVA_HOME=${JAVA_HOME_PATH}"

# --- Step 6: Configure Manager and Start ---
echo ""
echo "[6/6] Configuring Tomcat Manager and starting service..."

# Add admin user to tomcat-users.xml
sudo sed -i 's|</tomcat-users>||' /opt/tomcat/conf/tomcat-users.xml
sudo tee -a /opt/tomcat/conf/tomcat-users.xml > /dev/null <<EOF
<role rolename="manager-gui"/>
<role rolename="admin-gui"/>
<user username="admin" password="Admin@12345" roles="manager-gui,admin-gui"/>
</tomcat-users>
EOF

# Fix context.xml — remove the Valve line that breaks remote access
sudo tee /opt/tomcat/webapps/manager/META-INF/context.xml > /dev/null <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<Context antiResourceLocking="false" privileged="true" >
  <CookieProcessor className="org.apache.tomcat.util.http.Rfc6265CookieProcessor"
                   sameSiteCookies="strict" />
  <Manager sessionAttributeValueClassNameFilter="java\.lang\.(?:Boolean|Integer|Long|Number|String)|org\.apache\.catalina\.filters\.CsrfPreventionFilter\$LruCache(?:\$1)?|java\.util\.(?:Linked)?HashMap"/>
</Context>
EOF

# Deploy sample WAR
wget -q https://tomcat.apache.org/tomcat-10.1-doc/appdev/sample/sample.war -O /opt/tomcat/webapps/sample.war
chown ubuntu:ubuntu /opt/tomcat/webapps/sample.war

# Start Tomcat
sudo systemctl daemon-reload
sudo systemctl start tomcat
sudo systemctl enable tomcat
echo "✅ Tomcat started and enabled on boot"

# --- Done ---
PUBLIC_IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)
echo ""
echo "============================================"
echo "  Installation Complete!"
echo "============================================"
echo ""
echo "🌐 Tomcat Home:    http://${PUBLIC_IP}:8080"
echo "🔧 Manager UI:     http://${PUBLIC_IP}:8080/manager/html"
echo "📦 Sample App:     http://${PUBLIC_IP}:8080/sample"
echo ""
echo "🔐 Manager credentials:"
echo "   Username: admin"
echo "   Password: Admin@12345"
echo ""
echo "📋 Useful commands:"
echo "   sudo systemctl status tomcat              → check status"
echo "   sudo systemctl restart tomcat             → restart"
echo "   sudo tail -f /opt/tomcat/logs/catalina.out → view logs"
echo ""
echo "✅ Tomcat version: ${TOMCAT_VERSION}"
echo "✅ Java path: ${JAVA_HOME_PATH}"
echo ""
