# Web Security Writeups

Разборы PortSwigger Web Security Academy + real-world engagements.

**Автор:** [@paramonoff2018](https://github.com/paramonoff2018)

## Прогресс

### PortSwigger Web Security Academy

| Тема | Пройдено | Всего |
|---|---|---|
| [CSRF](./csrf/) | 1 | 11 |
| [SQL Injection](./sqli/) | 2 | 18 |
| [XSS](./xss/) | 3 | 30 |
| [Access Control](./access-control/) | 0 | 13 |
| [Authentication](./authentication/) | 2 | 14 |
| [API testing](./api-testing/) | 2 | 5 |
| [Web LLM Attacks](./web-llm-attacks/) | 5 | 8 |
| [Web Cache Deception](./web-cache-deception/) | 2 | 5 |
| [Path Traversal](./path-traversal/) | 1 | 6 |
| [NoSQL Injection](./nosql-injection/) | 1 | 4 |
| [Race Conditions](./race-conditions/) | 2 | 6 |
| [XML External Entity (XXE)](./xxe/) | 1 | 9 |
| [Clickjacking](./clickjacking/) | 1 | 5 |

**Всего:** 23 / 279

_Знаменатели сверены по странице all-labs 27.12.2026. Последнее решённое: Web LLM → Indirect prompt injection (удаление `carlos` через отзыв) и Exploiting AI agents to steal sensitive information (эксфильтрация API-ключа `carlos`)._

### Real-World Bug Bounty

| Программа | Период | Векторов проверено | Найдено |
|---|---|---|---|
| Central University (Т-Банк) — архив | окт 2026 | 12 | 0 |
| [MyReviews (Standoff365)](./myreviews/) — эталон | ноя–дек 2026 | 20+ шагов | 0 (API исчерпан) |
| [Timeweb](./timeweb/) — архив | 2026 | — | — |
| Flowwow (Standoff365) — приостановлена вендором 09.12.2026 | дек 2026 | подготовка (VPN) | 0 — гейт недоступен, `git tag flowwow-archive-20261209` |
| [Standoff Bootcamp](./bootcamp/) | дек 2026 | **6 задач: LFI, log poisoning → RCE, Arbitrary File Upload → RCE, SSRF, CVE-2021-42013, внешняя разведка** | **300 баллов · рейтинг 1191 (с ~2400) · порог закрытых программ пройден 27.12.2026** |

## Структура

- csrf/ — Cross-Site Request Forgery
- sqli/ — SQL Injection
- xss/ — Cross-Site Scripting
- access-control/ — контроль доступа
- authentication/ — аутентификация
- api-testing/ — API testing (документация, скрытые эндпоинты)
- web-llm-attacks/ — атаки на интеграции LLM (prompt injection, excessive agency)
- web-cache-deception/ — обман веб-кэша (path mapping, static extension, delimiters)
- path-traversal/ — обход файловых путей
- nosql-injection/ — NoSQL Injection (MongoDB)
- race-conditions/ — Race Conditions (гонки состояний)
- xxe/ — XML External Entity Injection
- myreviews/ — эталонная структура bug bounty программы (Standoff365, закрыта)
- timeweb/ — архив программы bug bounty
- bootcamp/ — обучение Standoff365 Bootcamp
- templates/ — шаблон write-up'а
- [TOOLS.md](./TOOLS.md) — шпаргалка по инструментам: OSINT/recon + Burp-расширения
- _shared/ — общие шаблоны (отчёт, PoC, чек-лист)

## Disclaimer

Все материалы — публичная информация. Никаких куки, токенов, PII, внутренних ID. Engagement проводился в рамках правил публичной bug bounty программы.
