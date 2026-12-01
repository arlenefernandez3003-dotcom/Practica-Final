#!/bin/bash
sudo useradd -m -s /bin/bash admin
echo 'admin:Lab12345' | sudo chpasswd
sudo apt update
sudo apt install -y apache2 openssh-server
sudo a2enmod ssl
sudo a2ensite default-ssl
echo '<h1>Servidor L3 - Arlene Fernandez Herrera - 2025-0730</h1>' | sudo tee /var/www/html/index.html
sudo systemctl enable --now apache2 ssh
sudo systemctl reload apache2
