# Out-of-Scope — Timeweb

Полный машиночитаемый список — в `../out_of_scope.txt`.
Здесь — расшифровка и логика.

## Хосты вне scope
- `https://vds-*.timeweb.ru`
- `https://sentry.timeweb.*`
- `https://webconsole.timeweb.ru/`
- `https://console*.timeweb.ru/`
- `https://*.timeweb.ru/ide/`

## Сервисные IP вне scope
- `92.53.116.0/24`
- `176.57.223.0/24`
- `193.164.152.0/24`
- `45.149.128.0/24`

## Продуктовые исключения
- Bitrix на сайте timeweb.com.
- Старый файловый менеджер на VH, включая устаревший `fileman` / AJAX-версию.
- Партнёрские сервисы, не влияющие на безопасность Timeweb.

## Не принимается (без самостоятельного impact)
### XSS / CSRF / UI
- CSRF для `community.timeweb.com`, `timeweb.com/ru/community`, `mail.timeweb.com`.
- Self-XSS; XSS в рамках одного аккаунта; logout CSRF.
- Clickjacking/фрейминг без подтверждённого impact; скриптинг в PDF.

### Раскрытие информации
- Версии продукта, публичные API-методы, demo/test-токены без доступа к данным.
- Публичные данные пользователя (nickname).
- Stack traces, внутренние hostname/IP/service names/paths без impact.
- EXIF; IP клиента без ФИО/логина; публичные API-ключи без доступа к системам.

### Аутентификация / авторизация
- Отсутствие капчи/SMS/best practices при регистрации.
- Недостатки auth без доступа к данным других пользователей.
- IAM: ограниченные токены и доп. пользователи — если нет выхода за пределы tenant.
- Эскалация «shared-хостинг ↔ основная учётка» без доступа к данным независимого клиента.
- Session fixation без account takeover; перечисление пользователей без доступа к данным.
- Любой brute force.

### Конфигурация / hardening
- Некорректный CORS/CSP/CSRF/SameSite/X-Frame-Options без impact.
- Отсутствие security-заголовков; отсутствие Secure/HttpOnly без impact.
- DMARC/SPF/DNSSEC/DKIM.
- OPTIONS/TRACE без практического impact.
- Продуктовые функции без учёта best practices ИБ, dark patterns.

### SSRF / сеть
- Blind SSRF / внутренняя достижимость без безопасно подтверждённого impact.
- MitM, контроль сети жертвы, физическое присутствие.
- Обход WAF / прямой доступ к серверу без практического impact.

### Redirect / домены
- Open redirect без влияния на безопасность (например, без кражи токена).
- Broken link hijacking, domain hijacking, IDN homograph.

### DoS / abuse
- DoS/DDoS; массовые сообщения; спам/малварь в письмах.
- Abuse публичных форм без доступа к чужим данным/операциям.

### Race conditions / валидация
- Race без нарушения авторизации, биллинга, квот, доступа к данным.
- Проблемы валидации ввода без реальной уязвимости.

### Отчёты без подтверждения
- Автосканеры без ручной валидации.
- Версии ПО/протокола без PoC; теоретические атаки.
