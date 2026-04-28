# EthnoWeb — лендинг для скачивания

Статический сайт (HTML + inline CSS + ванильный JS) с автоопределением ОС
и кнопками скачивания для всех платформ. Без сборщиков и зависимостей.

**Работает двойным кликом** по `index.html` — все ссылки относительные,
favicon встроен через data-URI, версия захардкожена в JS как fallback.
Просто перетащите папку `ethnoweb` куда угодно и откройте `index.html`.

## Лучший путь: GitHub Releases (автосборка для всех платформ)

В репозитории `ethnocount` лежит workflow `.github/workflows/release.yml`.
Он собирает APK / Windows.zip / .dmg / AppImage / .deb / .tar.gz и
заливает в GitHub Release **автоматически** при пуше тега:

```bash
cd C:\project\ethnocount
git tag v1.0.0
git push origin v1.0.0
```

Через ~15 минут (Mac runner самый медленный) релиз появится на
`https://github.com/USER/ethnocount/releases/latest` — со всеми бинарниками.

Чтобы лендинг подтянул их автоматически — откройте `index.html` и в JS
найдите строку:

```js
var GITHUB_REPO = null;
```

Замените `null` на свой репозиторий:

```js
var GITHUB_REPO = 'farruhsho/ethnocount';
```

Всё. Теперь:
- Кнопки автоматически указывают на `https://github.com/.../releases/latest/download/<file>`
- Размеры файлов — реальные, из API GitHub
- Версия и дата релиза — тоже автоматически
- Никаких заливок на свой сервер не нужно — бинарники раздаёт GitHub-CDN
- Любой человек со ссылкой на ваш сайт скачает и установит

GitHub API имеет лимит 60 запросов/час с одного IP без авторизации — для
лендинга это нормально (один запрос на загрузку страницы).

## Альтернатива: вручную в `builds/`

Если не хотите GitHub Releases — положите файлы локально: Самый быстрый путь — собрать APK для Android:

```powershell
# Запустить из C:\project\ethnoweb (Windows PowerShell):
powershell -ExecutionPolicy Bypass -File .\scripts\build-android.ps1
```

Скрипт:
1. Соберёт `flutter build apk --release` в `C:\project\ethnocount`
2. Скопирует `app-release.apk` в `ethnoweb\builds\ethnocount.apk`
3. Обновит `builds\version.json` (версия из pubspec, текущая дата, реальный размер)

После этого залейте `ethnoweb/builds/*` на сервер (туда же где лежит
`index.html`) — кнопка «Скачать APK» заработает.

**Сборки для других платформ собираются ТОЛЬКО на этих платформах** (если
не используете GitHub Actions):
- `.exe` / Windows portable — на Windows: `scripts\build-windows.ps1`
- `.dmg` / macOS — только на Mac (`flutter build macos --release`)
- `.AppImage` / `.deb` — только на Linux (`flutter build linux --release`)
- `.ipa` / iOS — только на Mac + Apple Developer аккаунт ($99/год). Для
  раздачи бета-тестерам без App Store используйте TestFlight (ссылка в карточке).

Пока какой-то платформы нет в `builds/` — кнопка автоматически помечается
как «скоро» и не падает в 404.

→ **Поэтому проще использовать GitHub Actions** — один пуш тега, и
GitHub собирает всё на своих runner-ах (Linux + Windows + Mac) бесплатно
для публичных репозиториев.

## Структура

```
ethnoweb/
  index.html           Главная страница (вся логика и стили inline)
  builds/
    version.json       Версия + дата + размеры — подтягивается JS-ом
    *.apk *.exe *.dmg  Сборки приложения (см. таблицу ниже)
  app/                 (опционально) Flutter Web build, отдаваемый по /app/
```

## Куда положить бинарники

Имена файлов важны — `index.html` ссылается на них напрямую.

| Файл                              | Команда сборки                                          |
| --------------------------------- | ------------------------------------------------------- |
| `ethnocount.apk`                  | `flutter build apk --release`                           |
| `EthnoCount-Setup.exe`            | `flutter build windows --release` + Inno Setup / msix   |
| `EthnoCount-windows-portable.zip` | архив `build/windows/x64/runner/Release/`               |
| `EthnoCount-arm64.dmg`            | `flutter build macos --release` (на Apple Silicon)      |
| `EthnoCount-x64.dmg`              | `flutter build macos --release` (на Intel Mac)          |
| `EthnoCount-x86_64.AppImage`      | `flutter build linux --release` + AppImage tooling      |
| `ethnocount.deb`                  | `flutter build linux` + `dpkg-deb -b`                   |
| `ethnocount.tar.gz`               | `tar czf ethnocount.tar.gz build/linux/x64/release/`    |

**iOS** не собирается в `.ipa` для прямой установки — пользователи идут в
TestFlight / App Store по ссылкам в карточке. Замените
`REPLACE_TESTFLIGHT_CODE` и `id000000000` в `index.html` на реальные.

## Версия и размеры

После каждого релиза обновляйте `builds/version.json`:

```json
{
  "version": "1.0.0+1",
  "date": "2026-04-28",
  "sizes": {
    "apk": "82 МБ",
    "win-exe": "47 МБ",
    "mac-arm": "61 МБ",
    "appimage": "73 МБ"
  }
}
```

JS на странице автоматически подменит бейдж версии, дату и размеры файлов
рядом с кнопками. Если файл недоступен — страница работает с placeholder-ами.

## Локальная проверка

```bash
cd ethnoweb
python -m http.server 8080
# открыть http://localhost:8080
```

## Деплой

Деплоится Caddy-ом (см. `../ethnocount/deploy/proxy/Caddyfile` — блок
`download.example.com`). Скопируйте содержимое этой папки в `/srv/ethnoweb/`
на VPS, замените домен в Caddyfile и перезапустите:

```bash
docker compose -f ../ethnocount/deploy/proxy/docker-compose.yml restart caddy
```

Caddy автоматически:
- получит TLS-сертификат от Let's Encrypt
- gzip+zstd сожмёт HTML/CSS
- бинарникам поставит `Content-Disposition: attachment` (форсит скачивание)
- HTML и `version.json` отдаст без кэша (чтобы новая версия сразу появилась)
