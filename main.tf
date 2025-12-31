terraform {
  required_providers {
    yandex = {
      source = "terraform-registry.storage.yandexcloud.net/yandex-cloud/yandex"
      version = ">= 0.13.0"
    }
  }
}

provider "yandex" {
  service_account_key_file = "authorized_key.json"
  cloud_id  = "cloud-kakyuc31"
  folder_id = "b1g987rnqvpp7vpshktc"
  zone      = "ru-central1-a"
}

# Сеть
resource "yandex_vpc_network" "network" {
  name = "netology-network-task2"
}

# Подсеть
resource "yandex_vpc_subnet" "subnet" {
  name           = "netology-subnet-task2"
  zone           = "ru-central1-a"
  network_id     = yandex_vpc_network.network.id
  v4_cidr_blocks = ["192.168.30.0/24"]
}

# 2 виртуальные машины с использованием file() для user-data
resource "yandex_compute_instance" "vm" {
  count = 2
  
  name        = "nginx-vm-task2-${count.index}"
  platform_id = "standard-v3"
  zone        = "ru-central1-a"

  resources {
    cores  = 2
    memory = 2
  }

  boot_disk {
    initialize_params {
      image_id = "fd827b91d99psvq5fjit"
      size     = 10
    }
  }

  network_interface {
    subnet_id = yandex_vpc_subnet.subnet.id
    nat       = true
  }

  metadata = {
    ssh-keys = "ubuntu:ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDV0eHKwzLVfbASaHT7lP7bgdMtFEUMqrBo2MkqWDy3OlHWGl4EQEfYg/473Ka3edvrTRXDbfPYMVVdBD+xwzzTXyCcEdkWqx1HZdipqUzDGqP1bq+nMPsw2HvqGrEzWDIiL9xaO2O28WxFq6bSluwgVuuad6zF3l5aRGwpKg+NkyaK8/Zec79PjzNjIIJEz/CuZ61Z41SttboiQr5q97Wveg+fw0zTMLSAzfEXyRPsdNqhWM4naOwy9Hvvh1kbqj7iSabMSk/Zu9xXH+g2Q3O5mEklgorHqaqz25S5o3qx4/ot53kgxUt/HfnDeDcpe4Oedh7Kn15USXrCmOiwSuVZ daniil-dudnikov@daniil-dudnikov"
    user-data = "${file("install_nginx.sh")}"  # ГЛАВНОЕ ТРЕБОВАНИЕ ЗАДАНИЯ 2 - ИСПОЛЬЗОВАНИЕ file()
  }
}

# Таргет-группа
resource "yandex_lb_target_group" "nginx-tg" {
  name = "nginx-target-group-task2"
  
  target {
    subnet_id = yandex_vpc_subnet.subnet.id
    address   = yandex_compute_instance.vm[0].network_interface[0].ip_address
  }
  
  target {
    subnet_id = yandex_vpc_subnet.subnet.id
    address   = yandex_compute_instance.vm[1].network_interface[0].ip_address
  }
}

# Балансировщик
resource "yandex_lb_network_load_balancer" "nginx-lb" {
  name = "nginx-load-balancer-task2"

  listener {
    name = "nginx-http-listener"
    port = 80
    external_address_spec {
      ip_version = "ipv4"
    }
  }

  attached_target_group {
    target_group_id = yandex_lb_target_group.nginx-tg.id

    healthcheck {
      name = "http-healthcheck"
      http_options {
        port = 80
        path = "/"
      }
    }
  }
}

output "load_balancer_ip" {
  value = yandex_lb_network_load_balancer.nginx-lb.listener[*].external_address_spec[*].address
}
