# API.md — рабочая карта API и поверхностей Авто.ру

> **Статус: ЗАПОЛНЕНО по двум выгрузкам Logger++.** seller #1 — 1114 записей, buyer #2 — 1465.
> Выжимка: `01-recon/filtered/{seller,buyer}/` (api-map, endpoints-detail, params, headers,
> flags, reqh) + тела: `01-recon/filtered/bodies/{seller,buyer}/`. Сырьё в git не попадает.
> **Официальной документации API нет.** Пути ниже — только реально наблюдавшиеся в трафике.

## 0. Итог рекогносцировки (числа)

| Канал | Записей | `auto.ru` (apex) | `apiauto.ru` | CDN | Уник. эндпоинтов |
|---|---|---|---|---|---|
| seller #1 | 1114 | **533** | 0 | 550 | 479 |
| buyer #2 | 1465 | **385** | 0 | 1069 | 973 |

- Прошлая ошибка скоупа исправлена: apex ловится (было `apex=0`).
- **`apiauto.ru` — 0** → весь API отдаётся **с apex `auto.ru`** по путям `/-/ajax/...`.
- `X-CSRF-Token` в **100 %** POST (483/483 и 970/970) → CSRF-защита есть.
- `X-Bug-Bounty` на 98–99 % записей (seller 1102/1114, buyer 1463/1465).

## 1. Контуры (фактически наблюдаемые)
| Контур | Хосты | Что отдаёт | Приоритет |
|---|---|---|---|
| Фронт + API | `auto.ru` (apex) | SSR-страницы **и** JSON-API `/-/ajax/*` | **high** |
| Авторизация | `auth.auto.ru` | login/register/confirm/смена email | **high** |
| CDN | `avatars.avto.ru`, `photo.auto.ru`, `st.avto.ru`, `playlist.video.auto.ru` | webp/png/wasm/dash | низкий |
| Бизнес-кабинет | `business.auto.ru` | **в трафике нет** | high (не собрано) |
| Кредитный контур | `e-credit.one`, `ecredit.*`, `bankbus.ru` | **в трафике нет** | high (не собрано) |

> ⚠️ `apiauto.ru` не встретился ни разу — если существует, нужен отдельный сбор (мобильный API).
> Факт: **основная поверхность — `auto.ru/-/ajax/*`**.

## 2. Формат запросов (факт)
- Методы: **только GET и POST** (PUT/PATCH/DELETE не наблюдались).
- Тело: JSON; `geo_id` (массив, обычно `[47]`) и `geo_radius` — почти в каждом.
- Авторизация: **cookie-сессия** (`autoru_sid`, `_csrf_token`); Bearer **не встречался** (`bearer=0`).
- Заголовки фронта: `X-CSRF-Token`, `Origin`, `X-Requested-With`, `X-Retpath-Y`,
  `X-Page-Request-Id`, `X-Client-Date`, `X-Client-App-Version`, `X-Yafp` (антифрод).
- **Стек:** server `ycalb` (Yandex Cloud ALB), upstream `2a02:6b8:…`, CDN `nginx`; фронт
  **React 19.3.1** (`st.avto.ru/libs/react/19.3.1/react-with-dom.min.js`), сборка **webpack 65** +
  **@loadable/component** + **core-js 3.47.0**, роутер **susanin**, стор **redux/react-redux/reselect**,
  даты **dayjs**, ADFOX, Open Graph. **Preact и Next.js отсутствуют** (0 вхождений) — детали в `01-recon/TECH.md`.
  Backend-фреймворк по заголовкам **не раскрывается** — не выдумывать.

## 3. Карта API по блокам

### 3.1 Авторизация (`auth.auto.ru`, `/-/ajax/auth/*`)
| Метод | Путь | Ключевые поля | Ответ |
|---|---|---|---|
| POST | `publicApiAuthLoginOrRegister/` | `email`\|`phone`, `retpath` | `code_length` 6 (email) / 4 (phone) |
| POST | `publicApiAuthConfirm/` | `email`\|`phone` + `code` | user + session |
| POST | `publicApiAuthEmailRequestChangeCode/` | `email`, `new_email`, `retpath` | `{code_length:6}` |
| POST | `publicApiAuthEmailChange/` | `new_email`, `email`, `code`, `retpath` | `need_confirm:true` |
| POST | `sendUserChoice/` | `events[]` (телеметрия) | `SUCCESS` |

### 3.2 Объявления / мастер (`poffer`)
| Метод | Путь | Ключевые поля |
|---|---|---|
| POST | `poffer/saveDraftFormsToPublicApi/` | `draft{car_info, seller{phones,location}, documents, state, price_info}`, `offer_id` |
| POST | `poffer/publishDraftPublicApi/` | `offer_id`, `parent_category`, **`fingerprint`** |
| POST | `poffer/offerCanCreateRedirect/` | `phones[]`, `geo` → лимит объявлений по телефону |
| POST | `poffer/getAkinatorPredictionTask/` | `draftId`, `category` (ML-оценка) |
| POST | `poffer/eventsFingerprint/` | `features{canvas,fonts,audio,…}` |
| POST | `poffer/catalogSuggest/` | `mark`, `model`, `year`, `tech_param_id` |

### 3.3 Кабинет (`desktop-lk`)
| Метод | Путь | Ключевые поля | Заметка |
|---|---|---|---|
| POST | `desktop-lk/sessionWithUser/` | — | **кто я**: `id`, `emails[].confirmed`, `phones[]`, `social_profiles` |
| POST | `desktop-lk/updateProfileWithGeoNormalize/` | `alias`, `driving_year` | правка профиля |
| POST | `desktop-lk/getPrivateSalesWithCountsAndMarkModels/` | `status: active\|removed` | **снятые объявления** + VIN |
| POST | `desktop-lk/getUserOfferStats/` | `offerId`, `creationDate` | статистика объявления |
| POST | `desktop-lk/getCarfaxOfferReportRaw/` | `offer_id`, `category` | отчёт по VIN |
| POST | `desktop-lk/getUserCreditApplications/` | `page` | кредитные заявки |
| POST | `desktop-lk/applyPromocode/` | `promocode` | деньги |
| POST | `desktop-lk/unbindCard/` | `card_id`, `payment_system_id` | платёжные данные |
| POST | `desktop-lk/updateNotifyControlCenterSubscriptionInput/` | `topicId`, `channels[]` | подписки |

### 3.4 Поиск / каталог / карточка (`desktop-search`)
`listing/`, `search/`, `listingCount/`, `listingNewPremium/`, `listingRelated/`,
`listingPriceRange/`, `searchCount/`, `equipmentFilters/`, `getCardMixedListing/`,
`getCatalogTechInfo/`, `getCatalogTwin/`, `getCrossLinks/`, `getRecommendations/`.

| Метод | Путь | Ключевые поля | Заметка |
|---|---|---|---|
| POST | `desktop-search/getOfferPhones/` | `offerIdHash`, `category` | **телефон + `redirect_phones`** |
| POST | `desktop-search/getOfferCallsStats/` | `sale_id` | звонки/просмотры |
| POST | `desktop-search/getRichVinReport/` | `offerID` \| `garage_id`, `isCardPage` | VIN-отчёт |
| POST | `desktop-search/addToFavorites` / `deleteFromFavorites` | `offerIdHash` | избранное |
| POST | `desktop-search/addNote/` | `note` + **целиком объект `offer`** | объект приходит с клиента |
| POST | `desktop-search/postComplaint/` | `offerIdHash`, `reason`, `text` | жалоба |
| POST | `desktop-search/getReportsBundles/` | — | цены и `quota_left` |

### 3.5 Чат (`chat`, 24 метода)
`chatBootstrap`, `chatListLight`, `chatListByIds`, `chatOpenRoom`, `chatMessages`,
`chatPostMessage`, `chatRead`, `chatBlock`, `chatUnblock`, `chatExit`, `chatComplain`,
`createChatForOffer`, `chatOfferSuggest`, `chatUserDealerRatingGql`, `getFavorites`.

| Метод | Путь | Ключевые поля | Заметка |
|---|---|---|---|
| POST | `chat/chatListByIds/` | `id: [room_id, …]` | **массив ID комнат на клиенте** |
| POST | `chat/chatMessages/` | `room_id`, `from`, `count` | история переписки |
| POST | `chat/chatPostMessage/` | `room_id`, `text`, `provided_id` | отправка |
| POST | `chat/createChatForOffer/` | `offer_id`, `offer_category` | чат по объявлению |
| POST | `chat/chatBlock` / `chatExit` / `chatComplain` | `room_id` | действия над комнатой |

### 3.6 UGC / логбук (`ugc`, 28 методов)
`ugcGetLogbookFeedPage`, `getLogbookDiscussedNow`, `getTopicsGql`, `getLogbookTags`,
`getLogbookProfileEntities`, `getLogbookDiscussions`, `createLogbookDraft`,
`createAndPublishLogbookDraft`, `createComment`, `getObjectReactionsListing`, `setReactions`,
`logbookSubscribers`, `logbookSubscriptions`, `logbookUnsubscribeGQL`,
`logbookSetVisibilityForUser`, `ugcUpdateRecordPrivacy`, `deleteLogbookEntityGQL`.

| Метод | Путь | Ключевые поля | Заметка |
|---|---|---|---|
| POST | `ugc/setReactions/` | `objectId`, `objectType`, **`userId`** | **userId в теле** |
| POST | `ugc/getObjectReactionsListing/` | `objectId`, `objectType`, `reactionType` | реакции объекта |
| POST | `ugc/logbookSubscribers/` | **`authorId`** (`user:ID`) | подписчики профиля |
| POST | `ugc/logbookSubscriptions/` | **`subscriberId`** (`user:ID`) | подписки профиля |
| POST | `ugc/ugcUpdateRecordPrivacy/` | **`id`**, `value: PRIVATE\|PUBLIC` | приватность записи |
| POST | `ugc/deleteLogbookEntityGQL/` | **`publishedId`** | удаление записи |
| POST | `ugc/logbookSetVisibilityForUser/` | `action: HIDE\|SHOW`, `logbookId` | скрытие ленты |

### 3.7 Биллинг (`billing`)
| Метод | Путь | Ключевые поля | Заметка |
|---|---|---|---|
| POST | `billing/processPayment/` | `paymentParams` (строка JSON: `amount`, `ps_id`, `payment_token`) | **сумма в теле** |
| POST | `billing/fetchPaymentStatus/` | **`ticket_id`** (`banker:<hash>:PS`) | статус платежа |

## 4. Идентификаторы объектов (факт)
| Объект | Формат | Пример вида | Где |
|---|---|---|---|
| объявление | `<int>-<hex8>` | `1161190796-f6e628d2` | карточка, кабинет, API |
| черновик | uuid/hex | `e90c04c7-…` | `offer_id` у poffer |
| пользователь | int | `31715121`, `168024786` | `userId`, `user_ref="user:<id>"` |
| пользователь (enc) | base64url | `ay-X_XqdkmeXo_TKLd9-Ig` | `/profile/<enc>/` |
| дилер | `dealer:<int>` | `dealer:50292` | `user_ref`, `clientId` |
| чат-комната | hex32 | `0d114d2b32c89197ec82cf9a4ec9ff6c` | chat API |
| сообщение | hex32 | `11f1f59185dfb650b949292849a0e4e1` | chatMessages |
| логбук-запись | uuid | `b8872931-5a25-49cd-9e9e-69e8d937721d` | ugc |
| гараж | int | `1149135160` | `garage_id` |
| карта | `<ps>\|<id>` | `220424\|1474` | `unbindCard` |
| платёж | uuid / `banker:<hash>:PS` | `0de43b54-…` | billing |
| регион | int | `47` | `geo_id` |

## 5. Гипотезы из карты (порядок = приоритет по impact)
| # | Гипотеза | Где | Почему верим |
|---|---|---|---|
| **B4** | Чужой `room_id` → чтение чужой переписки | `chat/chatListByIds`, `chatMessages` | массив ID на клиенте, ПДн в сообщениях |
| **B5** | Чужой `offerIdHash` → телефон/VIN владельца | `desktop-search/getOfferPhones`, `getRichVinReport` | сервер возвращает телефон |
| **B6** | Чужой `offerId` → статистика/снятые объявления | `desktop-lk/getUserOfferStats`, `getPrivateSales…` | ID в теле |
| **B1** | `userId` в теле → реакция от чужого имени | `ugc/setReactions` | `userId` явно в теле |
| **B2** | `authorId`/`subscriberId` → чужие подписки | `ugc/logbookSubscribers`, `logbookSubscriptions` | ID не из сессии |
| **B3** | `id`/`publishedId` → приватность/удаление чужой записи | `ugc/ugcUpdateRecordPrivacy`, `deleteLogbookEntityGQL` | ID объекта в теле |
| **B8** | `ticket_id` → чужие платёжные статусы | `billing/fetchPaymentStatus` | ID в теле |
| **B9** | `amount` в теле → манипуляция суммой | `billing/processPayment` | сумма в теле |
| **B7** | `fingerprint` с клиента → обход антифрода публикации | `poffer/publishDraftPublicApi` | хэш приходит с клиента |

## 6. Что НЕ проверять (напоминание)
- Не массово перебирать ID/email/логины/объявления.
- Не публиковать тестовые payload в карточках чужих/реальных объявлений.
- Не трогать оплату/квоты без подтверждённого чужого impact.
- Не считать публичную карточку/каталог уязвимостью.
