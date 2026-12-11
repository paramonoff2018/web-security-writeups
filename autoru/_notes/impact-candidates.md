# impact-candidates — векторы × impact × статус (Авто.ру)

> Итог изучения двух выгрузок Logger++ (`logs/seller/`, `logs/buyer/`). Только факты из логов,
> без эксплуатации. Статус «подтверждено» = серверный эффект на ЧУЖОМ объекте, подтверждённый
> вторым запросом (см. `_program/TESTING-POLICY.md`). Обновлено в сессии изучения JSON.

## 1. Покрытие выгрузок (что реально есть)

| Канал | Записей | Хосты | Природа |
|---|---|---|---|
| seller #1 | 939 | avatars.avto.ru 814, st.avto.ru 63, photo.auto.ru 23, auth.auto.ru 19, playlist.video.auto.ru 8 | ~97% статика/CDN + авторизация |
| buyer #2 | 563 | avatars.avto.ru 440, st.avto.ru 80, photo.auto.ru 30, auth.auto.ru 5 | ~99% статика/CDN + авторизация |

- **`auto.ru` (apex) — 0, `apiauto.ru` — 0, business/bank/ecredit — 0** (проверено по сырому JSON).
- Не-картинок: seller 27/939, buyer 5/563.
- Out-of-scope отброшено: `nuc-cdp.voskhod.ru`, `nuc-cdp.digital.gov.ru`.
- **Причина малого объёма/картинок:** регэкспы скоупа `^.*\.auto\.ru$` не матчат apex (`auto.ru`,
  `avto.ru`, `apiauto.ru`) → прод-приложение и его API не попадали в скоуп. Разбор и исправление —
  `01-recon/PRE-SCAN-CHECKLIST.md`.

## 2. Наблюдаемые auth-эндпоинты (`auth.auto.ru`) — единственная содержательная поверхность

| Метод | Путь | Поля запроса | Ответ |
|---|---|---|---|
| GET | `/login/?r=` , `/email/change/?r=` , `/logout/?r=` | `r=retpath` | HTML / 302 |
| POST | `/-/ajax/auth/publicApiAuthLoginOrRegister/` | `{email|phone, retpath}` | `{"code_length":6(email)/4(phone),"status":"SUCCESS"}` |
| POST | `/-/ajax/auth/publicApiAuthConfirm/` | `{email|phone, code}` | объект `user` + `session` |
| POST | `/-/ajax/auth/sendUserChoice/` | `{events:[{uuid,timestamp,auth_success_event,...}]}` | `{"status":"SUCCESS"}` (телеметрия) |
| POST | `/-/ajax/auth/publicApiAuthEmailRequestChangeCode/` | `{email,new_email,retpath}` | `{"code_length":6}` |
| POST | `/-/ajax/auth/publicApiAuthEmailChange/` | `{new_email,email,code,retpath}` | `{need_confirm,code_length:6,status:SUCCESS}` / `HTTP_500 passport/change_email` |

Факты (не секреты):
- seller #1: `user.id=31715121`, `alias=AU_ACC1`, reg 2018-02-20.
- buyer #2: `user.id=168024786`, reg 2026-12-10, `registration_ip=5.227.50.11` (раскрывается клиенту).
- Сессия cookie-based: `session.id="<user_id>|<phone>.7776000.<sign>"`, `device_uid`, `ttl_sec=7776000` (90 дней). Bearer не встречался.

## 3. Векторы и impact (кандидаты — НЕ подтверждено)

| # | Вектор | Где | Что проверять | Impact | Статус |
|---|---|---|---|---|---|
| A1 | ATO через смену email/телефона | EmailRequestChangeCode→EmailChange, Confirm | привязка кода к user/сессии; смена контакта без владения; переиспользование/срок/гонки | Захват аккаунта (High) | не проверено |
| A4 | Структура `session.id` (видны user_id/phone/ttl) | ответ Confirm | HMAC или иное; форж/подмена user_id | ATO (High если подделывается) | не проверено |
| A5 | `device_uid` / инвалидация сессий | Confirm, logout | переживают ли сессии смену пароля/контакта/выход | Персистентный доступ (Med/High) | не проверено |
| A2 | Enumeration email/phone | LoginOrRegister | разное поведение (6 vs 4, тексты) | вне scope без impact | carve-out |
| A3 | 4-значный SMS-код / нет rate-limit | Login+Confirm | брут 4 цифр | НЕ принимается (политика) | carve-out |
| A6 | `retpath` open redirect | /login/,/email/change/,/logout/ | только с кражей токена/кода | низкий (только с цепочкой) | не проверено |
| B1 | int-ID в CDN-путях (`get-autoru-users/{id}` и т.п.) | avatars.avto.ru | за {id} только публичные фото → вероятно НЕ IDOR | маловероятно | низкий |
| C1 | Продуктовые API (объявления/чат/кабинет/кредит) | НЕТ в логах | требует новой навигации + сбора | основной фонд (High) | нет данных |

**Итог:** подтверждённых нет. Приоритет №1 при новых данных — **A1/A4/A5 (auth/ATO)**; **C1** требует сбора трафика по разделам (см. чек-лист §5).

## 4. Следующие шаги
1. Пересобрать трафик по `01-recon/PRE-SCAN-CHECKLIST.md` (скоуп исправлен!) — поймать `auto.ru`+`apiauto.ru`.
2. Точечно A1/A4/A5 по своим аккаунтам; матрицу IDOR — в `_notes/feature-map.md`.
3. Правила: свои аккаунты, ≤2 RPS, `X-Bug-Bounty: Al_x_Pv`, стоп после первого impact.
