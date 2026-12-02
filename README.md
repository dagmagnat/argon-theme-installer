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

Для LuCI с Ucode установщик выбирает **Argon 3.2.0** — последний официальный релиз на 3 декабря 2026 года. Настройки встроены; отдельный старый плагин не нужен. Если он установлен, скрипт сначала ставит переходный пакет из того же релиза, затем тему. `--theme-only` не отменяет обязательную миграцию. Перед переходом сохраните копию настроек LuCI.

Для прошивок со старым **Lua LuCI без Ucode**, включая описанный X-WRT 26.10, установщик выбирает официальный **Argon 2.3.2** с Lua-шаблонами. На некоторых форках LuCI встроен в прошивку, но не зарегистрирован в OPKG. Скрипт проверяет файлы Lua LuCI и `jsonfilter` перед установкой и использует `--force-depends` только для этого пакета. Если `curl` отсутствует, онлайн-обои могут не работать. Этот путь не добавляет сторонние feeds. Argon 2.3.2 не содержит переключателя **Classic sidebar / Centered card** из 3.x.

## Совместимость

| Система | Вариант |
|---|---|
| OpenWrt / форк с OPKG и совместимым LuCI | IPK |
| Lua LuCI без Ucode | Argon 2.3.2 с Lua-шаблонами |
| OpenWrt / форк с родным apk-tools 3.x | APK v3 |
| apk-tools 2.x | Не поддерживает комплектные APK; установка останавливается |
| Прошивка без LuCI или несовместимые зависимости | Не гарантируется |

Скрипт не заменяет feeds и пакетный менеджер, не обновляет прошивку и все пакеты системы. Проверка на каждой модели роутера не выполнена. Два оформления входа со скриншотов доступны только в Argon 3.x: **Система → Argon Config → Login layout** на прошивке с Ucode LuCI.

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
