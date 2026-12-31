# Публикация Coinsa на Cloudflare

API и сайт используют Cloudflare Workers Static Assets без серверного кода. Для production и dev создаются отдельные Workers с независимыми наборами файлов. Production и TestFlight пока используют общий канал `testflight`.

| Назначение | Production / TestFlight | Dev |
| --- | --- | --- |
| API | `https://api.coinsa.fpppy.com/ios/testflight.json` | `https://api.dev.coinsa.fpppy.com/ios/testflight.json` |
| Сайт | `https://coinsa.fpppy.com` | `https://dev.coinsa.fpppy.com` |
| Политика RU | `https://coinsa.fpppy.com/privacy-ru.html` | `https://dev.coinsa.fpppy.com/privacy-ru.html` |
| Политика EN | `https://coinsa.fpppy.com/privacy-en.html` | `https://dev.coinsa.fpppy.com/privacy-en.html` |
| Worker API | `coinsa-api` | `coinsa-api-dev` |
| Worker сайта | `coinsa-site` | `coinsa-site-dev` |

## Исходники

- `wrangler.jsonc` — конфигурация API, `wrangler.site.jsonc` — конфигурация сайта. Окружение всегда выбирается явно: `production` или `dev`.
- `public/ios/testflight.json` — конфигурация обновлений production; `public-dev/ios/testflight.json` — конфигурация dev.
- `../docs/` — production-политики и страница выбора языка; `site-dev/` — независимые dev-политики и страница выбора языка.
- `.assetsignore` в каждом каталоге публикации исключает служебные и локальные файлы из Static Assets. Исключения Git не управляют публикацией.

В iOS-приложении Debug выбирает dev-адреса, Release — production-адреса. URL API находится в `AppUpdateConfig.swift`, базовый адрес сайта — в `AppInfo.websiteURL`. Сборка iOS не требует Node.js и доступа к Cloudflare.

## Доступ

Нужны активная зона `fpppy.com` в Cloudflare и доступ к Workers, маршрутам и сертификатам. Из каталога `backend/`:

```sh
npm ci
npx wrangler login
npx wrangler whoami
```

Custom Domains заданы в конфигурациях. При публикации Cloudflare привязывает их к соответствующим Workers, создает DNS-записи и выпускает сертификаты. Если имя уже занято другим сайтом или DNS-записью, сначала нужно проверить существующее назначение.

## Проверка без публикации

Из каталога `backend/`:

```sh
npx wrangler deploy --config wrangler.jsonc --env dev --dry-run
npx wrangler deploy --config wrangler.jsonc --env production --dry-run
npx wrangler deploy --config wrangler.site.jsonc --env dev --dry-run
npx wrangler deploy --config wrangler.site.jsonc --env production --dry-run
```

## Публикация

Каждая команда обновляет только указанный Worker и его файлы:

```sh
npm run deploy:api:dev
npm run deploy:site:dev
npm run deploy:api:production
npm run deploy:site:production
```

Изменения dev не копируются в production автоматически. Для выпуска нужно отдельно перенести проверенный JSON в `public/`, а проверенные политики — в `../docs/`, затем опубликовать соответствующий production-Worker. Изменение файлов без команды публикации не обновляет сайт или API.

При изменении содержания политики согласованно обновляйте обе языковые версии и дату обновления. Историческая дата вступления в силу сохраняется.

## Проверка после публикации

На обоих API-адресах ожидается HTTP 200 и JSON с `schemaVersion: 1` и `channel: "testflight"`. Поле `notificationEnabled` управляет показом уведомления; доступный API с `false` не показывает уведомление. Публичную ссылку-приглашение TestFlight в JSON не добавляйте.

На обоих сайтах должны открываться `/`, `/privacy-ru.html` и `/privacy-en.html`. Старые страницы GitHub Pages остаются в `docs/` для прежних сборок. Старый адрес `workers.dev` зашит в уже установленных версиях: смена домена в новых сборках не меняет их адрес.

API и сайт публикуются только на Custom Domains. Доступ через `workers.dev` и адреса отдельных версий отключены явно в обеих конфигурациях. История версий Workers сохраняется для отката. Ссылки политики в App Store Connect обновляются отдельно и используют production-сайт.
