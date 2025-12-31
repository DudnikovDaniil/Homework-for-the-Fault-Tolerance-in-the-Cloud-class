#!/bin/bash
apt-get update
apt-get install -y nginx
systemctl enable nginx
systemctl start nginx
echo "Hello from Instance Group - Netology HW" > /var/www/html/index.html
