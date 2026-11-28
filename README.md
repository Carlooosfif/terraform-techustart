# TechUStart: servidor de desarrollo en Azure con Terraform

Crea una VM Linux (Ubuntu 22.04) en Azure con Apache instalado automáticamente
al arrancar. El único puerto de entrada abierto es el 80 (HTTP).

| Archivo | Contenido |
|---|---|
| `variables.tf` | `azure_region` (default `eastus`) y `tamano_vm` (default `Standard_B1s`) |
| `main.tf` | bloque `terraform` con las versiones bloqueadas, `provider`, grupo de recursos, VNet, subred, IP pública, NSG (solo el puerto 80), NIC, VM Ubuntu, `custom_data` y `output` |
| `scripts/instalar-apache.sh` | script que se pasa en Base64 como `custom_data` |
| `.terraform.lock.hcl` | se genera con `terraform init` y se sube a git, porque fija la versión exacta del proveedor |

## Requisitos

- Una suscripción de Azure (por ejemplo, Azure for Students)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) y [Terraform](https://developer.hashicorp.com/terraform/install) ≥ 1.5
- Una clave SSH en `~/.ssh/id_rsa.pub`. Si no tienes una: `ssh-keygen -t rsa -b 4096`

## Uso

```bash
az login
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

terraform init       # descarga azurerm ~> 4.0 y crea .terraform.lock.hcl
terraform fmt -check
terraform validate
terraform plan
terraform apply      # escribir "yes"; al final imprime ip_publica_vm
```

Espera 1 o 2 minutos a que cloud-init instale Apache y abre `http://<ip_publica_vm>`.

```bash
curl http://$(terraform output -raw ip_publica_vm)
```

Para no consumir crédito, destruye todo al terminar:

```bash
terraform destroy
```

## Por qué el script no se rompe con actualizaciones

- `version = "~> 4.0"` acepta cualquier 4.x pero nunca la 5.0, que puede traer cambios incompatibles.
- `.terraform.lock.hcl` versionado: todos los que clonen el repo usan exactamente la misma versión del proveedor, hasta que alguien ejecute `terraform init -upgrade` a propósito.
- `required_version` exige una versión mínima de Terraform.

## Notas

- Solo se abre el puerto 80, como pide el enunciado. Por eso no se puede entrar por SSH desde internet, aunque la VM tiene configurada la clave. Para entrar habría que agregar una regla para el puerto 22, idealmente restringida a tu IP.
- Si `Standard_B1s` no tiene capacidad en `eastus`, se cambia sin tocar el código: `terraform apply -var="azure_region=eastus2"`.
