#!/bin/bash
# Se ejecuta una sola vez, en el primer arranque de la VM (cloud-init).
set -e
sudo apt update && sudo apt install apache2 -y
sudo systemctl enable --now apache2
echo "<h1>TechUStart - servidor de desarrollo</h1><p>Desplegado con Terraform en $(hostname)</p>" | sudo tee /var/www/html/index.html
