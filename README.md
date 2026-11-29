[**Русский**](README.md) · [English](README.en.md)

<p align="center"><img src="assets/argon-banner.png" alt="Argon Theme Installer" width="1000"></p>

# Argon Theme Installer

Установка и обновление темы **Argon для LuCI** на совместимых OpenWrt, ImmortalWrt, X-Wrt и других форках. Скрипт выбирает родной OPKG или APK v3, проверяет SHA-256 пакетов и сохраняет выбор прежней темы. Совместимость зависит от LuCI, зависимостей и формата пакетов, а не только от названия прошивки.

## Установка и обновление

Одна команда для OPKG и APK v3, с проверкой HTTPS:

```sh
wget -O /tmp/argon-install.sh https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh && sh /tmp/argon-install.sh
```

Проверка без установки:

```sh
sh /tmp/argon-install.sh --dry-run
```

Тема закреплена на **3.2.0**. Настройки уже встроены; отдельный старый плагин не нужен. Если он установлен, скрипт сначала ставит переходный пакет из того же релиза, затем тему. При ошибке перехода тема не устанавливается. `--theme-only` сохранён для совместимости, но не отменяет обязательную миграцию старого плагина. Перед переходом сохраните копию настроек LuCI.

## Совместимость

| Система | Вариант |
|---|---|
| OpenWrt / форк с OPKG и совместимым LuCI | IPK |
| OpenWrt / форк с родным apk-tools 3.x | APK v3 |
| apk-tools 2.x | Не поддерживает комплектные APK; установка останавливается |
| Прошивка без LuCI или несовместимые зависимости | Не гарантируется |

Скрипт не заменяет feeds и пакетный менеджер, не обновляет прошивку и все пакеты системы. Проверка на каждой модели роутера не выполнена.

## Если HTTPS не работает

Проверьте дату и CA-сертификаты. На APK-системе:

```sh
date
apk update && apk add ca-bundle ca-certificates
```

Не отключайте проверку TLS. Если подготовка HTTPS невозможна, перенесите полную папку проекта с компьютера и запустите локально `sh install.sh --skip-update`. Это пропуск загрузки и обновления индексов, а не исправление сертификатов; недостающие зависимости могут требовать интернета.

## Другие команды

```sh
sh /tmp/argon-install.sh --help
sh /tmp/argon-install.sh --force-online
/etc/init.d/uhttpd restart
```

## Удаление

```sh
wget -O /tmp/argon-uninstall.sh https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/uninstall.sh && sh /tmp/argon-uninstall.sh
```

Обновите страницу LuCI без кэша. Предыдущая тема восстанавливается при наличии, иначе используется Bootstrap.

[Проверенная инструкция автора Argon](https://github.com/jerrykuku/luci-theme-argon/blob/v3.2.0/README.md#install) · [Подробности](GUIDE.ru.md)
