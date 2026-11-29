[Текущая инструкция](README.md). Ниже архивная инструкция для прежней версии пакетов; не используйте её для миграции Argon 3.

# OpenWrt Argon Installer

**Русский** | [English](#english)

Универсальный установщик темы **LuCI Argon** для OpenWrt и похожих прошивок: **OpenWrt**, **ImmortalWrt**, **X-Wrt** и других сборок на базе OpenWrt.

Скрипт сам определяет пакетный менеджер на роутере:

- если найден `apk` — устанавливает `.apk` пакеты для новых OpenWrt/APK-систем;
- если найден `opkg` — устанавливает `.ipk` пакеты для классических OpenWrt/OPKG-систем.

> Важно: здесь `APK` — это пакетный формат OpenWrt/Alpine, **не Android APK**.

## Что делает установщик

- обновляет списки пакетов через `opkg update` или `apk update`;
- для OpenWrt 25.x с `apk` выводит время роутера и устанавливает недостающие `ca-bundle` и `ca-certificates` перед загрузкой пакетов темы;
- устанавливает тему `luci-theme-argon`;
- устанавливает приложение настроек `luci-app-argon-config`;
- включает Argon как активную тему LuCI;
- очищает кэш LuCI;
- перезапускает `rpcd` и `uhttpd`, чтобы интерфейс обновился.

## Что установщик НЕ делает

- не заменяет системные репозитории OpenWrt;
- не редактирует feeds;
- не запускает `apk upgrade`;
- не запускает `opkg upgrade`;
- не обновляет прошивку;
- не устанавливает AmneziaWG/WireGuard или другие VPN-пакеты.

Это сделано специально, чтобы установка темы не ломала обновление пакетов в родной системе.

## Какие пакеты входят в проект

Для OPKG-систем, например OpenWrt 23/24:

```text
luci-theme-argon_2.3.2-r20250207_all1.ipk
luci-app-argon-config_0.9_all.ipk
```

Для APK-систем, например новые OpenWrt 25+ сборки:

```text
luci-theme-argon-2.4.3-r20250722.apk
luci-app-argon-config-1.0-r20230608.apk
```

Пакеты темы LuCI не выбираются по CPU-архитектуре роутера. Для Argon обычно достаточно выбрать правильный тип пакетного менеджера: `opkg` или `apk`.

## Важное про обновление списков пакетов

Перед установкой Argon скрипт автоматически выполняет:

```sh
# Для OPKG-систем
opkg update

# Для APK-систем
apk update
```

Это нужно, чтобы пакетный менеджер видел актуальные зависимости из родных репозиториев прошивки. Это **не обновление прошивки** и **не массовое обновление установленных пакетов**. Скрипт не выполняет `opkg upgrade` и не выполняет `apk upgrade`.

Если по какой-то причине нужно отключить обновление списков, можно использовать `--skip-update`, но обычным пользователям это не рекомендуется. Этот режим также пропускает автоматическую установку CA-сертификатов в OpenWrt 25, чтобы сохранить возможность установки из локального архива. Недостающие зависимости темы всё ещё могут потребовать интернета.

## Установка одной командой

Подключитесь к роутеру по SSH и выполните:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)"
```

Если на роутере есть `curl`, но нет `wget`:

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)"
```

После установки обновите страницу LuCI или зайдите в веб-интерфейс заново.

## Безопасная проверка без установки

Можно проверить, что именно определит скрипт, не меняя систему:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)" -- --dry-run
```

## Установка только темы, без приложения настроек Argon

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)" -- --theme-only
```

## Если не хватает зависимостей

Скрипт уже выполняет `opkg update` или `apk update` перед установкой. Если установка всё равно не прошла из-за зависимостей, можно запустить расширенный режим восстановления зависимостей:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)" -- --force-online
```

Этот режим **не заменяет** репозитории. Он использует только те источники пакетов, которые уже настроены в вашей прошивке.

## Удаление

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/uninstall.sh)"
```

Скрипт удаления удалит `luci-theme-argon` и `luci-app-argon-config`, затем вернёт предыдущую тему LuCI, если она была сохранена. Если предыдущая тема не найдена, будет выбран стандартный Bootstrap.

## Локальная установка без GitHub

Можно скопировать весь проект на роутер, например в `/tmp/argon-theme-installer`, и запустить установку локально:

```sh
cd /tmp/argon-theme-installer
sh install.sh
```

В этом режиме скрипт возьмёт пакеты из папки `packages/` и не будет скачивать их заново.

## Опции install.sh

```text
--theme-only       установить только luci-theme-argon, без luci-app-argon-config
--force-online     расширенный режим восстановления зависимостей
--skip-update      пропустить обновление индексов и автоустановку CA в OpenWrt 25
--dry-run          показать определённую систему и выбранные пакеты без установки
--base-url URL     использовать другой raw URL для загрузки пакетов
-h, --help         показать справку
```

## Решение частых проблем

### OpenWrt 25: Invalid SSL certificate

При обычном запуске установщик выполняет `apk update`, затем проверяет наличие
`ca-bundle`, `ca-certificates` и непустого `/etc/ssl/certs/ca-certificates.crt`.
Недостающие пакеты устанавливаются через `apk add ca-bundle ca-certificates`
до скачивания Argon. Проверка TLS остаётся включённой; автоматического повтора
с `--no-check-certificate` или `curl -k` больше нет.

Скрипт выводит дату роутера. Если год меньше 2025, обычная онлайн-установка
останавливается с подсказкой исправить время. Это лишь проверка явно неверного
года, а не подтверждение синхронизации: сравните дату и время с компьютером.
При неверном времени выполните `/etc/init.d/sysntpd restart`, подождите
20–30 секунд и повторите `date`. Скрипт сам часы и настройки NTP не меняет.

**Если ошибка возникает при скачивании самого `install.sh`, его код ещё не
выполняется и исправить это изнутри невозможно.** Подготовьте роутер вручную:

```sh
date
apk update && apk add ca-bundle ca-certificates
```

Затем скачайте скрипт с проверкой результата:

```sh
wget -O /tmp/argon-install.sh https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh && sh /tmp/argon-install.sh
```

Другой способ первого запуска: распакуйте ZIP на компьютере, скопируйте всю
папку `argon-theme-installer-main` через SCP/SFTP в `/tmp` и выполните:

```sh
cd /tmp/argon-theme-installer-main
sh install.sh
```

Если `apk update` тоже не может проверить сертификаты, установщик остановится
с диагностикой. Перенесите доверенные CA-пакеты и необходимые зависимости
для своей прошивки с компьютера. Для установки локальных пакетов темы без
подготовки HTTPS можно использовать `sh install.sh --skip-update` — это
обход загрузки, а не исправление системного HTTPS.

`--dry-run` только сообщает о планируемой установке CA, не устанавливает их
и не меняет часы. Изменение подготовки CA относится к версиям `25.*` с `apk`;
другие версии и OPKG не получают дополнительных пакетов.

### LuCI не изменился после установки

Обновите страницу без кэша или зайдите в LuCI заново. Также можно перезапустить веб-интерфейс:

```sh
/etc/init.d/uhttpd restart
/etc/init.d/rpcd restart
```

### Установка APK пишет про неподписанный пакет

Это нормально для локального пакета из GitHub. Скрипт использует:

```sh
apk add --allow-untrusted файл.apk
```

### После установки не открывается LuCI

Подключитесь по SSH и удалите тему:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/uninstall.sh)"
```

### У меня ImmortalWrt или X-Wrt

Скрипт не привязан жёстко к названию прошивки. Он проверяет наличие `apk` или `opkg`, поэтому должен работать и на форках OpenWrt, если они используют совместимый пакетный менеджер и LuCI.

## Для разработчиков

Переменные окружения:

```sh
REPO_OWNER="dagmagnat"
REPO_NAME="argon-theme-installer"
REPO_BRANCH="main"
BASE_URL="https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main"
```

Пример запуска из другого форка:

```sh
REPO_OWNER="YOUR_GITHUB_USERNAME" REPO_NAME="argon-theme-installer" sh -c "$(wget -O- https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/argon-theme-installer/main/install.sh)"
```

## Важное замечание про AmneziaWG

AmneziaWG не включён в этот установщик. Для AmneziaWG нужен отдельный установщик, потому что VPN/kernel-пакеты зависят от target, subtarget, архитектуры и версии ядра. Для LuCI-темы Argon такая проверка обычно не нужна.

---
