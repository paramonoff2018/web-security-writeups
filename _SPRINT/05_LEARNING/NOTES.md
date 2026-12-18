# NOTES — лайфхаки, инструменты, «многое забываю» -> сюда

> Здесь твоя внешняя память. Пиши короткими блоками с датой. Не держи в голове.

## Инструменты (шпаргалка)
- Burp Suite (proxy, Repeater), Logger++.
- (дополняй: nmap, ffuf, SQLMap, jwt_tool, arjun, ...)

## Лайфхаки по векторам
### Access control / IDOR
- 
### API / JWT
- 
### LLM (prompt injection, excessive agency)
- 

## Что почерпнул (по датам)
- 2026-12-18 — **Clickjacking + обход CSRF-токена (PortSwigger)**: встраивание страницы в iframe
  (нет `X-Frame-Options`/`CSP frame-ancestors`) + прозрачная приманка -> клик жертвы попадает
  в реальную кнопку формы с валидным токеном. CSRF и clickjacking — разные классы (запрос vs интерфейс).
  Фикс: `CSP frame-ancestors 'none'` + `X-Frame-Options: DENY`. Грабли: height iframe -> скролл,
  приманка уезжает; на подгонке opacity 0.1 -> потом 0.0001; бот кликает по слову «click».
  OWASP: отдельного класса нет -> CWE-1021, A06 Insecure Design / A05-A02 Misconfiguration.
  Актуально в 2026: DOM-based Extension Clickjacking (менеджеры паролей), SVG Clickjacking.
- 2026-12-17 — **2FA-bypass (PortSwigger)**: 2FA-проверка как экран (`/login2`), а не свойство сессии —
  после пароля сервер сразу выдаёт «валидную» сессию, `/my-account` 2FA не перепроверяет. Обход:
  вручную сменить URL с `/login2` на `/my-account`. Правильная модель: состояния сессии
  `anonymous` / `pending_2fa` / `full`, проверка `full` на каждом защищённом роуте (на сервере).
  Корень один и тот же у: смены email/пароля без 2FA, обхода через OAuth/reset-password,
  «remember me» после включения 2FA, повторного использования backup-кодов/replay кода.
- YYYY-MM-DD — ...
