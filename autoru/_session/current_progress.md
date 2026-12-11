# CURRENT PROGRESS — Авто.ру (Standoff 365)

> Актуальное состояние. Перезаписывать после каждого шага.
> **Продолжение работы:** «Прочитай `_session/current_progress.md` и продолжи».

**Хантер:** Al_x_Pv · **Заголовок:** `X-Bug-Bounty: Al_x_Pv`
**Прокси:** Burp **Community** `http://127.0.0.1:8080`
**Стадия:** Анализ первых выгрузок Logger++ завершён; выявлена проблема скоупа; готов чек-лист пересбора
**Отчётов:** 0 · **Подтверждённых уязвимостей:** 0
**Аккаунты:** #1 seller `id=31715121` (alias AU_ACC1) · #2 buyer `id=168024786` — залогинены в логах

## Что сделано (сессия изучения JSON)
- Разобраны оба JSON: `logs/seller/LoggerPlusPlus.json` (939) и `logs/buyer/LoggerPlusPlus.json` (563).
- Диагностика по сырью: трафик = ~97–99% CDN (картинки/видео) + `auth.auto.ru`. **apex `auto.ru`=0,
  `apiauto.ru`=0**, business/bank/ecredit=0. Не-картинок: 27 и 5.
- **Найдена причина:** регэкспы скоупа `^.*\.auto\.ru$` и т.п. НЕ матчат apex (`auto.ru`,`avto.ru`,
  `apiauto.ru`) → прод-приложение и API не попадали в скоуп (доказано тестом regex).
- Задокументированы: `_notes/impact-candidates.md` (векторы×impact×статус), `01-recon/PRE-SCAN-CHECKLIST.md`.

## Твёрдые факты из логов
- Модель авторизации: cookie-сессия; `session.id`=`<user_id>|<phone>.7776000.<sign>`, `device_uid`, ttl 90д.
- Email-код 6 цифр, phone-код 4 цифры; `retpath` задаётся клиентом. Bearer не встречался.
- Единственная содержательная поверхность — auth-флоу (`auth.auto.ru/-/ajax/auth/*`).

## ⏭ ПЕРВЫЙ ВОПРОС СЛЕД. СЕССИИ
Пользователь попросит: **«дай данные для настройки сканера для Burp»**.
→ Ответить готовыми значениями из **`01-recon/BURP-SETUP-DATA.md`** (scope-регэкспы, заголовок,
галочки, throttling, Logger++, расширения). Помнить: у него **Burp Community — Active Scanner нет**,
это scope+Logger+++Autorize/Param Miner; автоскан — только Pro.

## Следующий шаг (после пересбора трафика)
1. Пересобрать по `01-recon/PRE-SCAN-CHECKLIST.md`: исправить Scope на `^(.*\.)?auto\.ru$` /
   `^(.*\.)?avto\.ru$` / `^(.*\.)?apiauto\.ru$`; bank/finance убрать; Logger++ без scope-фильтра.
2. Прокликать объявления/чат/профиль/кабинет; убедиться, что в Logger++ есть `auto.ru`+`apiauto.ru` и JSON/XHR.
3. Экспорт → `logs/{seller,buyer}/` → `python _notes/parse_autoru_log.py ...` → обновить карту API.
4. Векторы A1/A4/A5 (auth/ATO) — точечно по своим аккаунтам.
