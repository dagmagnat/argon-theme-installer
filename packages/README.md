# Bundled Argon packages

Current installer package set: **Argon 3.2.0**, from the official [upstream release](https://github.com/jerrykuku/luci-theme-argon/releases/tag/v3.2.0).

- `opkg/`: theme IPK and matching empty legacy-config migration IPK.
- `apk/`: theme APK v3 and matching empty legacy-config migration APK.
- SHA-256 values are in the root `checksums.sha256` and install.sh; downloads were checked against upstream release digests.
- The old standalone config plugin is replaced by the matching migration package **before** installing the integrated theme. A fresh installation only needs the theme.
- Older package files remain for historical reference; the installer does not select them.
- APK v2 cannot read the new APK packages. Do not replace your firmware package manager.

Комплект установщика — Argon 3.2.0. Перед темой обновляется установленный старый плагин настроек; для новой установки отдельный плагин не нужен. Контрольные суммы находятся в корне проекта. Старые файлы не используются текущим установщиком. Проверка на каждой модели и версии LuCI не выполнена.
