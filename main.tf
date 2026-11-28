# =============================================================================
# TechUStart - servidor de desarrollo en Azure
# VM Linux (Ubuntu) con Apache instalado al arrancar y solo el puerto 80 abierto.
# =============================================================================

# 1. Configuracion de Terraform: versiones bloqueadas para que una version
#    nueva del proveedor publicada en internet no rompa el script.
#    "~> 4.0" acepta 4.x pero nunca 5.0. El archivo .terraform.lock.hcl
#    (generado por terraform init y versionado en git) fija la version exacta.
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

# 2. Proveedor de Azure (features {} es obligatorio).
#    En azurerm 4.x el subscription_id se toma de la sesion de "az login"
#    o de la variable de entorno ARM_SUBSCRIPTION_ID.
provider "azurerm" {
  features {}

  # No registrar automaticamente todos los Resource Providers de Azure:
  # en suscripciones Azure for Students ese paso se queda colgado o falla por
  # permisos. Este script solo usa Microsoft.Compute y Microsoft.Network, que
  # ya vienen registrados (verificar: az provider show -n Microsoft.Compute).
  resource_provider_registrations = "none"
}

# 3. Grupo de recursos: contenedor logico de todo lo demas
resource "azurerm_resource_group" "rg" {
  name     = "rg-techustart-dev"
  location = var.azure_region
}

# 4. Red basica: red virtual, subred e IP publica
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-techustart-dev"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

resource "azurerm_subnet" "subnet" {
  name                 = "snet-web"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "pip" {
  name                = "pip-techustart-dev"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# 5. Grupo de seguridad de red: unica regla de entrada, puerto 80 (HTTP)
resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-techustart-web"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  security_rule {
    name                       = "permitir-http"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# 6. Interfaz de red: conecta la VM a la subred y a la IP publica
resource "azurerm_network_interface" "nic" {
  name                = "nic-techustart-vm"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "ipconfig-principal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

# El NSG se aplica a la tarjeta de red de la VM
resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

# 7. Maquina virtual Linux (Ubuntu Server de Canonical)
resource "azurerm_linux_virtual_machine" "vm" {
  name                  = "vm-techustart-dev"
  resource_group_name   = azurerm_resource_group.rg.name
  location              = azurerm_resource_group.rg.location
  size                  = var.tamano_vm
  admin_username        = "azureuser"
  network_interface_ids = [azurerm_network_interface.nic.id]

  # Credenciales SSH basicas: clave publica, sin contrasena
  disable_password_authentication = true
  admin_ssh_key {
    username   = "azureuser"
    public_key = file(pathexpand("~/.ssh/id_rsa.pub"))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  # Ubuntu Server 22.04 LTS de Canonical. La oferta "UbuntuServer" (18.04)
  # ya no tiene soporte; 22.04 se publica como "0001-com-ubuntu-server-jammy".
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  # 8. Automatizacion: script Bash en Base64 que instala Apache al encender
  custom_data = base64encode(file("${path.module}/scripts/instalar-apache.sh"))
}

# 9. Salida: IP publica de la VM
output "ip_publica_vm" {
  description = "IP publica de la VM; abrir http://<ip> para ver Apache"
  value       = azurerm_public_ip.pip.ip_address
}
