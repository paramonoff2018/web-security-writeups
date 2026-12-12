# TARGETS — цели текущей работы (Авто.ру)

> ## 🎯 РЕЖИМ СКОУПА — читать первым (задан владельцем проекта 2026-12-12)
>
> | Контур | Статус | Комментарий |
> |---|---|---|
> | **`auto.ru` + `*.auto.ru`** | ✅ **работаем** | основная и **фактически единственная** цель |
> | **`auth.auto.ru`** | ✅ **работаем** | SSO, часть `*.auto.ru` |
> | `avto.ru` / `*.avto.ru` | ✅ формально in-scope | в трафике 0 запросов, практического интереса нет |
> | `apiauto.ru` / `*.apiauto.ru` | ✅ формально in-scope | **0 запросов**; если не появится — не тратим время |
> | **Дилерский кабинет** `business.auto.ru` | ⛔ **недоступен и не будет** | доступа дилера нет. Гипотезы по лидам/ролям/квотам **снимаем** |
> | **Финтех** `e-credit.one`, `*.e-credit.one`, `ecredit.one`, `*.ecredit.one`, `ecredit.dev`, `bankbus.ru`, `api.bankbus.ru`, `api-int.bankbus.ru`, `apiold-int.bankbus.ru`, `bde.bankbus.ru`, `mbb.bankbus.ru` | ⛔ **ВЫКЛЮЧЕН** | запросов не делаем. Хосты остаются в `scope.txt` как факт программы, но вне нашей работы |
> | **Новая программа** | ⏭ после откатки этой | сначала закрываем `auto.ru` |
>
> ### Практические следствия
> 1. **Scope-регэкспы в Burp — только три:** `^(.*\.)?auto\.ru$`, `^(.*\.)?avto\.ru$`, `^(.*\.)?apiauto\.ru$`.
>    Финтех-маски **не добавляем**.
> 2. Если в Logger++ появился запрос к `e-credit`/`bankbus` — это **ошибка настройки**, а не находка.
> 3. `ecreditCabinetDomain=go.e-credit.one` и `frame-src *.e-credit.one` остаются в `TECH.md`/`API.md`
>    как **архитектурный факт кода `auto.ru`**, но **не являются целью**.
> 4. По дилерскому кабинету: `business.auto.ru` **не тестируем вообще** — ни разведку, ни запросы.

## Фактически подтверждено (отдали HTTP-ответ в наших сессиях)
| Хост | Что | Запросов S/B | Приоритет | Статус |
|---|---|---|---|---|
| **`auto.ru` (apex)** | SSR (React) + **API `/-/ajax/*`** | 533 / 385 | **высший** | ✅ собран, **129 эндпоинтов** |
| **`auth.auto.ru`** | SSO: login/register/confirm/email-change | 19 / 9 | высокий | ✅ собран |
| `avatars.avto.ru` | CDN фото | 401 / 970 | фон | статика, не цель |
| `st.avto.ru` | CDN бандлов (`.js/.wasm`) | 116 / 52 | фон | статика, но **бандлы полезны** для поиска новых путей |
| `photo.auto.ru` | фото объявлений | 29 / 7 | фон | статика |
| `playlist.video.auto.ru` | DASH-видео | 4 / 40 | фон | статика |

## Главные поверхности (по факту карты API)
| # | Поверхность | Где | Почему приоритет |
|---|---|---|---|
| 1 | **ИИ-бот `autoexpert`** (DeepSeek) | `chat/chatBotPresets`, `chatOfferSuggest`, флаги `AUTORUFRONT-37011_ai_chat_with_offers`, `AUTOEXPERT_STREAMING` | **excessive agency**: бот вызывает API от имени пользователя → prompt injection |
| 2 | **Чат (BOLA)** | `chat/chatMessages`, `chatOpenRoom`, `chatPostMessage`, `chatRead`, `chatBlock`, `chatListByIds` | `room_id` приходит с клиента в **7 методах**; чтение **и запись** |
| 3 | **Телефон/VIN владельца** | `desktop-search/getOfferPhones`, `getRichVinReport` | `offerIdHash` в теле, сервер отдаёт телефон |
| 4 | **UGC-действия от чужого имени** | `ugc/setReactions` (`userId`), `logbookSubscribers` (`authorId`), `ugcUpdateRecordPrivacy` (`id`), `deleteLogbookEntityGQL` (`publishedId`) | ID объекта/пользователя в теле |
| 5 | **Дубли проверок в 5 приложениях** | `desktop`, `desktop-search`, `desktop-lk`, `ugc`, `desktop-compare` × `getUserOffersCategoryCount` / `getAutoLoanOffers` / `getUserCreditApplicationsCounter` | одна проверка прав забыта в одном из пяти |
| 6 | **Мастер объявления** | `poffer/saveDraftFormsToPublicApi`, `publishDraftPublicApi` | объект целиком с клиента (`vin`, `phones`, `fingerprint`) |
| 7 | **Загрузка картинки в UGC** | `ugc/getCommentImageUploadUrl` | выдаёт URL загрузки — проверить валидацию типа/размера |

## Что снято с приоритета (и почему)
| Вектор | Причина |
|---|---|
| Гонки на квотах/промокодах (`offerCanCreateRedirect`, `applyPromocode`, `processPayment`) | ⛔ «обход оплаты/квот без чужого impact» — вне выплат |
| Дилерские лиды/роли/статистика | ⛔ доступа к `business.auto.ru` нет и не будет |
| Кредитные заявки/скоринг/ПДн | ⛔ финтех выключен |
| СМС-коды / перечисление email | ⛔ прямо исключено политикой |
| Blind SSRF/XXE/OOB | ⛔ нет Collaborator + без impact не принимается |
| Версии ПО / заголовки / DNS | ⛔ «техинфо вне выплат» |
| Брутфорс (Hydra) | ⛔ нарушение правил программы |

## Кандидаты-гипотезы (не выдумки — только для поиска в бандлах/трафике)
`api.auto.ru`, `m.auto.ru`, `s.avto.ru`, `photo.avto.ru`, `cdn.video.auto.ru`, `mag.auto.ru`, `prod.auto.ru`.
> Любой найденный хост под `*.auto.ru` — in-scope. **DNS-разведку/bruteforce не запускаем**
> (вне выплат + шум). Ищем только в реальном трафике и JS-бандлах `st.avto.ru/autoru/*_1.js`.

## Вне scope по правилам программы
CDN (Selectel и пр.), аналитика (Метрика/AppMetrica), чат-виджеты, партнёрские площадки,
платёжные шлюзы (`trust.yandex.ru`, `card-form.diehard.yandex.net`), Sentry-хосты,
`push.yandex.ru`, `csp.yandex.net`, `cm.expert`, `*.vertis.yandex-team.ru`,
`autoru-public.storage.yandexcloud.net`, любые чистые IP вне доменов scope,
`pdd.auto.ru` (carve-out для тренажёра).