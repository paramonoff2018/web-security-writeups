# BURP SETUP DATA — готовые значения для настройки Авто.ру (Burp Community)

> **Первый вопрос следующей сессии:** «дай данные для настройки сканера для Burp».
> Здесь — готовые значения, которые надо вбить. Только **auto.ru**, **без банка/финансов**.
>
> ⚠️ **Burp Community не имеет Active Scanner** (это только Professional). «Настройка сканера» =
> scope + идентификация + throttling + Logger++ + расширения (Autorize / Param Miner). Для настоящего
> активного скана нужен Burp **Professional** (или ручной прогон + Autorize/Param Miner в Community).

## 1. Target → Scope → Include (добавлять ПО ОДНОМУ, Add после каждого)
```
^(.*\.)?auto\.ru$
^(.*\.)?avto\.ru$
^(.*\.)?apiauto\.ru$
```
- `^(.*\.)?` = apex ИЛИ любой поддомен. Покрывает `auto.ru`, `www.auto.ru`, `auth.auto.ru`, `api.auto.ru`,
  `avatars.avto.ru`, `apiauto.ru`, `x.apiauto.ru`.
- ❌ НЕ `^.*\.auto\.ru$` — она не матчит apex (`auto.ru`, `avto.ru`, `apiauto.ru`). Это была прошлая ошибка.
- ❌ Банк/финансы в этой сессии НЕ добавляем: никаких `e-credit.one`, `ecredit.(one|dev)`, `bankbus.ru`.

## 2. Галочки (Target → Scope)
- ✅ **Use advanced scope control**
- ⚠️ **Only apply to in-scope items** — на этапе разведки/сбора **СНЯТЬ** (иначе запросы вне scope
  не пишутся в Logger++). Включить обратно, когда нужен чистый список «только in-scope».

## 3. Идентификация трафика (Match and Replace)
Proxy → Options → Match and Replace → Add:
- Type: `Request header`
- Match: *(пусто)*
- Replace: `X-Bug-Bounty: Al_x_Pv`
- ✅ Enabled
- Проверка: Logger++ → любой запрос → в Request Headers есть `X-Bug-Bounty: Al_x_Pv`.

## 4. Rate limit / throttling (≤ 2 RPS)
- В Community глобального throttling как в Pro нет. Практика:
  - Repeater: **Send → задержка вручную** либо фиксированная пауза между запросами.
  - Intruder (Community — throttled, но rate задаётся): **Resource Pool → задать задержку**, максимум 1 запрос/0.5с.
  - Массовые прогоны — только через Intruder с ограничением, либо скриптом `curl` с `sleep 0.5`.
- Правило программы: автоскан ≤ 5 RPS; наш лимит строже — ≤ 2 RPS.

## 5. Logger++ (обязательное расширение)
- Logger++ → Options → логировать **Proxy** (и Repeater по желанию).
- В **Filters** для прогона — **без scope-фильтра** (или фильтр только по Table, не по Scope).
- Экспорт сразу после прогона (Community не хранит историю): Export → JSON →
  `logs/seller/loggerpp-seller-<дата>.json` / `logs/buyer/loggerpp-buyer-<дата>.json`.

## 6. Полезные расширения (Community-совместимые)
- **Autorize** — матрица IDOR/BOLA (авто-повтор запросов с др. cookie).
- **Param Miner** — поиск скрытых параметров/заголовков.
- **JWT Editor** — анализ/подпись JWT.
- **GraphQL Raider** — если GraphQL.
- **Hackvertor** — кодирование payload.
- (Burp Collaborator НЕдоступен в Community → SSRF только с подтверждённым impact, без OOB-доменов.)

## 7. Проверка перед экспортом (главное!)
- Открыть `https://auto.ru/` → в Logger++ **должны появиться `auto.ru` (apex) и `*.apiauto.ru`**, JSON/XHR.
- Если только картинки (`avatars.avto.ru`, `st.avto.ru`) — scope/фильтр всё ещё режет (вернись к §1–2, §5).

## 8. Дополнительно (если пойдём в Pro)
- Dashboard → New Scan → Scan configuration: audit по всем типам, но с оглядкой на спец-политики
  (`_program/TESTING-POLICY.md`: RCE/SQLi/файлы — только разрешённые команды/чтения).
- Scan scope = те же 3 регэкспа; Resource Pool throttling ≤ 2 RPS; «Update config» с исключением
  out-of-scope. Не запускать автоскан по чужим объектам.

Источник/детали: `01-recon/PRE-SCAN-CHECKLIST.md`.
