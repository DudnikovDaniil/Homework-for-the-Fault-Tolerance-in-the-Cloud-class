# Домашняя работа: Отказоустойчивость в облаке
## Выполнил: Даниил Дудников

---

## Задание 1: Создание 2 виртуальных машин с балансировщиком нагрузки

### Цель
Создать отказоустойчивую архитектуру из 2 виртуальных машин с сетевым балансировщиком нагрузки.

### Реализация
1. Созданы 2 идентичные виртуальные машины с использованием `count = 2`
2. На ВМ автоматически установлен Nginx через user-data
3. Создана таргет-группа с обеими ВМ
4. Настроен сетевой балансировщик на порту 80 с HTTP health check

### Terraform код (основные части)
```hcl
# Создание 2 виртуальных машин
resource "yandex_compute_instance" "vm" {
  count = 2
  
  name        = "nginx-vm-${count.index}"
  # ... конфигурация
  
  metadata = {
    ssh-keys = "ubuntu:ssh-rsa..."
    user-data = <<-EOF
      #!/bin/bash
      sudo apt-get update
      sudo apt-get install -y nginx
      sudo systemctl enable nginx
      sudo systemctl start nginx
      echo "<html><body><h1>VM ${count.index} - Netology Homework</h1></body></html>" | sudo tee /var/www/html/index.html
    EOF
  }
}

# Таргет-группа
resource "yandex_lb_target_group" "nginx-tg" {
  name = "nginx-target-group"
  
  target {
    subnet_id = yandex_vpc_subnet.subnet.id
    address   = yandex_compute_instance.vm[0].network_interface[0].ip_address
  }
  
  target {
    subnet_id = yandex_vpc_subnet.subnet.id
    address   = yandex_compute_instance.vm[1].network_interface[0].ip_address
  }
}

# Балансировщик нагрузки
resource "yandex_lb_network_load_balancer" "nginx-lb" {
  name = "nginx-load-balancer"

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

```
### Результат задания 1
- **Балансировщик:** http://158.160.134.82
- **Статус:** Active
- **2 виртуальные машины:** `nginx-vm-0`, `nginx-vm-1`
- **Таргет-группа:** `nginx-target-group` с 2 Healthy ВМ
- **Ответ сервера:** "VM 0 - Netology Homework" или "VM 1 - Netology Homework"

### Скриншоты задания 1
1. ![Балансировщик Active](load-balancer-active.png)
2. ![Таргет-группа Healthy](target-group-healthy.png)
3. ![Работа Nginx](nginx-working.png)


---

## Задание 2: Использование file() для user-data

### Цель
Создать аналогичную инфраструктуру, но с использованием функции `file()` для передачи user-data.

### Особенности реализации
1. Использована функция `file("install_nginx.sh")` для загрузки скрипта
2. Создан отдельный файл скрипта установки
3. Инфраструктура развернута в отдельном адресном пространстве

### Ключевой код
```hcl
metadata = {
  ssh-keys = "ubuntu:ssh-rsa..."
  user-data = "${file("install_nginx.sh")}"  # ← использование file()
}

```
 
```bash
#!/bin/bash
apt-get update
apt-get install -y nginx
systemctl enable nginx
systemctl start nginx
echo "Hello from Instance Group - Netology HW" > /var/www/html/index.html

```
### Результат задания 2
- **Балансировщик:** http://158.160.156.83
- **Статус:** Active
- **Имя балансировщика:** `nginx-load-balancer-task2`
- **Таргет-группа:** `nginx-target-group-task2` с 2 Healthy ВМ
- **Ответ сервера:** "Hello from Instance Group - Netology HW"
 
### Полный код задания 2
```hcl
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

# 2 виртуальные машины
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
    user-data = "${file("install_nginx.sh")}"  # ← использование file()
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

# Балансировщик нагрузки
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

```
### Скриншоты задания 2
1. ![Балансировщик Active](1-balancer-active.png)
2. ![Таргет-группа Healthy](2-target-group-healthy.png)
3. ![Работа Nginx](3-nginx-working.png)
4. ![Список ВМ](vm-list.png)
5. ![Тест балансировки](load-balancing-test.png)

### Проверка работы
```bash
# Проверка задания 1
curl http://158.160.134.82

# Проверка задания 2
curl http://158.160.156.83

# Тест балансировки для задания 2
for i in {1..5}; do
  echo "Запрос $i: $(curl -s http://158.160.156.83)"
  sleep 1
done

