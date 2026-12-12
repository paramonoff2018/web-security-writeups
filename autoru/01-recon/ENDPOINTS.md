# ENDPOINTS — эндпоинты и параметры (Авто.ру)

> **Статус: ЗАПОЛНЕНО по двум выгрузкам Logger++** (seller 1115 / buyer 1466 записей).
> Источник — `01-recon/filtered/{seller,buyer}/api-map.txt` + `bodies/{seller,buyer}/_schemas.txt`.
> Слияние по каналам: `_session/_tmp/merge_api.py` → `_session/_tmp/api_merged.txt`.
> Официальной документации API **нет**; всё ниже — реально наблюдавшиеся запросы. Ничего не выдумано.
>
> **Итог по объёму:** **129 API-эндпоинтов** (не статика), запросов к ним: seller **483**, buyer **363**.
> Хостов с API — **2**: `auto.ru` (124 метода) и `auth.auto.ru` (5). `apiauto.ru` — **0**.

## 0. Как читать таблицы
- `S/B` — сколько раз метод вызван аккаунтом #1 (seller) / #2 (buyer).
- **`B/S`** (в первой колонке) — метод появился **только** в buyer-канале; в прошлой карте его не было.
- `Параметры` — ключи из реальных JSON-тел (`_schemas.txt`). `гео` = `geo_id` + `geo_radius`
  есть почти везде и в таблицах не дублируется.
- Все методы — **POST + JSON + cookie-сессия**. Bearer/JWT в запросах не встречался ни разу.

---

## 1. Авторизация — `auth.auto.ru/-/ajax/auth/` (5 методов)
| Метод | Путь | S/B | Ключевые поля | Заметка |
|---|---|---|---|---|
| POST | `publicApiAuthLoginOrRegister/` | 1/1 | `email`\|`phone`, `retpath` | `code_length` 6 (email) / 4 (phone) |
| POST | `publicApiAuthConfirm/` | 3/1 | `email`\|`phone` + `code` | ответ: `user` + `session` |
| POST | `publicApiAuthEmailRequestChangeCode/` | 2/2 | `email`, `new_email`, `retpath` | — |
| POST | `publicApiAuthEmailChange/` | 3/2 | `new_email`, `email`, `code`, `retpath` | — |
| POST | `sendUserChoice/` | 3/1 | `events[]` (телеметрия) | не бизнес-логика |

> ⚠️ Политика: «недостатки 4-символьных СМС-кодов» и «разглашение существования email/телефона» —
> **вне выплат**. Здесь только для полноты карты.

---

## 2. Каталог/поиск — `/-/ajax/desktop-search/` (50 методов, самый большой контур)

### 2.1 Выдача и счётчики
| Метод | S/B | Ключевые поля |
|---|---|---|
| `listing/` | 3/3 | `catalog_filter[].vendor`, `category`, `section`, `in_stock`, `search_tag`, `with_discount`, `output_type` |
| `search/` | 3/3 | то же + `sort`, `page_size`, `group_by` |
| `listingCount/` | 9/9 | `catalog_filter`, `group_by`, `in_stock` |
| `searchCount/` | 3/3 | + `image`, `trucks_category`, `with_delivery` |
| `listingPriceRange/` | 3/3 | `catalog_filter`, `in_stock` |
| `listingNewPremium/` | 4/0 | + `autoru_billing_service_type`, `sort`, `state_group` |
| `listingRelated/` | 1/0 | `catalog_filter`, `search_tag` |
| `getListingLocatorCountersTotalCount/` | 6/6 | `catalog_filter` |
| `equipmentFilters/` | 3/3 | `catalog_filter`, `in_stock` |
| `getBreadcrumbsWithFilters/` | 3/3 | `catalog_filter` |
| `getCrossLinks/` | 3/3 | `catalog_filter` |
| `getReviewsAndFeatures/` | 3/3 | + `page`, `sort`, `subject` |
| `suggestResetListingFilters/` | 5/0 | `catalog_filter` |
| **B/S** `listingBlockGroupOffers/` | 0/3 | `catalog_filter[].mark`, `.model`, `transmission`, `year_from`, `year_to` |
| **B/S** `getCatalogJournalTagUrlPart/` | 0/3 | `catalog_filter`, `transmission`, `year_from`, `year_to` |
| **B/S** `getCatalogTwin/` | 0/1 | `twins[].mark`, `twins[].model` |

### 2.2 Карточка объявления
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `getCardMixedListing/` | 1/1 | `offerId`, `configurationId`, `superGenId`, `techParamId`, `rid` | **`offerId` в теле** |
| `getCatalogTechInfo/` | 1/1 | `tech_param_id` | справочник |
| `getOfferPhones/` | 1/1 | **`offerIdHash`**, `category` | **сервер отдаёт телефон** → B5 |
| `getOfferCallsStats/` | 3/2 | **`sale_id`**, `category` | статистика звонков → B6 |
| `getRichVinReport/` | 0/1 | `offerID`\|`garage_id`, `isCardPage` | VIN-отчёт → B5 |
| `getReportsBundles/` | 0/1 | — | цены, `quota_left` |
| **B/S** `getCreditProductList/` | 0/1 | `requestType` | список кредитных продуктов + ставки |

### 2.3 Избранное / сравнение / заметки
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `getFavorites/` | 2/2 | `page`, `page_size`, `with_data`, `filter_out_inactive` | в карточках отдаёт `documents.vin`, `salon.phones` |
| `addToFavorites/` | 0/2 | **`offerIdHash`** | — |
| `deleteFromFavorites/` | 1/0 | **`offerIdHash`** | — |
| **B/S** `getFavoritesCount/` | 0/2 | — | — |
| `addToCompare/` `getCompares/` `deleteFromCompare/` | 2/0 | **`cardId`** (`favorite-<offerId>-<hash>`) | ID в теле |
| `addNote/` | 1/1 | `note` + **целиком объект `offer`** | клиент присылает объект → доверие к клиенту |
| `postComplaint/` | 1/1 | **`offerIdHash`**, `reason`, `text`, `placement` | — |

### 2.4 Прочее (desktop-search)
| Метод | S/B | Ключевые поля |
|---|---|---|
| `getRecommendations/` | 2/1 | `page`, `page_size` |
| `getSubscriptionsWithCounters/` | 1/0 | — |
| `subscriptions/` | 1/0 | — |
| `getCreditApplicationActive/` | 2/1 | — |
| `getUserOffersCategoryCount/` | 4/2 | `category`, `status` |
| `getUserCreditApplicationsCounter/` | 4/2 | — |
| `chatBotPresets/` | 2/0 | `chatBotName`, `withAnalyzingCaptions` |
| **B/S** `addToSearchlineHistory/` | 0/1 | `query`, `params.catalog_filter[]`, `params.cars_params.*`, `is_plain_text` |

---

## 3. Личный кабинет — `/-/ajax/desktop-lk/` (17 методов)
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `sessionWithUser/` | 2/0 | — | **«кто я»**: `id`, `emails[]`, `phones[]`, `social_profiles[]`, `encrypted_user_id`, `hashEmail` |
| `updateProfileWithGeoNormalize/` | 2/0 | `alias`, `driving_year` | правка профиля |
| `getPrivateSalesWithCountsAndMarkModels/` | 1/0 | `category`, **`status: active\|removed`** | **снятые объявления + VIN** → B6 |
| `getUserOfferStats/` | 1/0 | **`offerId`**, `creationDate`, `category` | статистика → B6 |
| `getCarfaxOfferReportRaw/` | 1/0 | **`offer_id`**, `category` | отчёт по VIN → B5 |
| `getUserCreditApplications/` | 1/0 | `page` | кредитные заявки |
| `getUserCreditApplicationsCounter/` | 8/2 | — | — |
| `getUserOffersCategoryCount/` | 7/2 | `category`, `status` | — |
| `getAutoLoanOffers/` | 7/2 | — | — |
| `applyPromocode/` | 1/1 | **`promocode`** | ответ: `Unknown promocode alias <X>` |
| `unbindCard/` | 1/0 | **`card_id`** (`<ps>|<id>`), `payment_system_id` | платёжные данные |
| `updateNotifyControlCenterSubscriptionInput/` | 25/5 | `topicId`, `channels[].isBanned`, `.notificationType` | — |
| `sendUserChoice/` | 27/5 | телеметрия | — |

---

## 4. Общий каркас — `/-/ajax/desktop/` (11 методов)
| Метод | S/B | Ключевые поля | Заметка |
|---|---|---|---|
| `getRichVinReport/` | 1/0 | `garage_id` (`1149135160`), `isCardPage` | VIN по гаражу |
| `getReportsBundles/` | 1/0 | — | — |
| `getUserOffersCategoryCount/` | 4/2 | `category`, `status` | дубль с `-search`/`-lk`/`ugc` |
| `getUserCreditApplicationsCounter/` | 6/3 | — | дубль |
| `getAutoLoanOffers/` | 2/0 | — | дубль |
| `getConsentBanner/` | 1/1 | — | — |
| **B/S** `prometheus/` | 0/3 | `batch[].metricName`, `.metricType`, `.value`, `.labelValues{event,place,sourceType,statId,viewable}` | **клиентская телеметрия батчами** |
| **B/S** `searchlineSuggest/` | 0/3 | **`query`**, `category`, `section` | подсказка с клиентской строкой |
| **B/S** `getSearchlineHistory/` | 0/1 | — | история поиска пользователя |
| **B/S** `addToSearchlineHistory/` | 0/1 | `query`, `params.*` | — |
| `sendUserChoice/` | 21/10 | телеметрия | — |

---

## 5. Чат — `/-/ajax/chat/` (20 методов)

### 5.0 🤖 ИИ-бот `autoexpert` (DeepSeek) — отдельная поверхность
| Признак | Значение | Источник |
|---|---|---|
| Имя бота | **`autoexpert`** | тело `chatBotPresets/` |
| Модель | **DeepSeek** | `AUTOEXPERT_CUSTOM_PROGRAM_autoexpert-inline-suggests-deepseek` (541) |
| Стриминг | да | `AUTOEXPERT_STREAMING`, `streaming` ×408 |
| Бот + объявления | да | `AUTORUFRONT-37011_ai_chat_with_offers` |
| Анализ картинок | да | `withAnalyzingCaptions` |
| Тип комнаты бота | в трафике только `ROOM_TYPE_TECH_SUPPORT` и `ROOM_TYPE_OFFER` | `_all_bodies.txt` |

Методы, связанные с ботом: `chatBotPresets/` (пресеты), `chatOfferSuggest/` (`offer_id`, `scope` —
бот подтягивает объявление), `chatPostMessage/` (диалог). Гипотеза **excessive agency** →
`_notes/impact-candidates.md` §3.

### 5.1 Методы чата
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `chatBootstrap/` | 21/10 | `session` (uuid) | большой ответ с экспериментами |
| `chatListLight/` | 11/0 | — | список своих комнат |
| `chatListByIds/` | 11/0 | **`id: [room_id,…]`** | **массив ID приходит с клиента** → B4 |
| `chatMessages/` | 4/0 | **`room_id`**, `from`, `count`, `asc` | **чтение переписки** → B4 |
| `chatOpenRoom/` | 3/0 | **`room_id`** | — |
| `chatPostMessage/` | 1/0 | **`room_id`**, `text`, `provided_id` | **запись в комнату** → B4 (запись) |
| `chatRead/` | 1/0 | **`room_id`** | — |
| `chatBlock/` `chatUnblock/` `chatExit/` | 1/0 | **`room_id`** | действия над чужой комнатой? |
| `chatComplain/` | 1/0 | **`roomId`**, `reason` | — |
| `createChatForOffer/` | 1/0 | `offer_id`, `offer_category` | чат по чужому объявлению |
| `chatOfferSuggest/` | 1/0 | `offer_id`, `scope` | — |
| `chatUserDealerRatingGql/` | 1/0 | **`clientId`** (`50292`) | «Gql» в имени, но POST+JSON |
| `chatBotPresets/` | 2/0 | `chatBotName`, `withAnalyzingCaptions` | — |
| `getFavorites/` | 2/0 | `category`, `page`, `page_size`, `with_data` | дубль логики из `-search` |
| `getFavoritesCount/` | 2/0 | — | — |
| `subscriptions/` | 2/0 | — | — |

---

## 6. Объявления/мастер — `/-/ajax/poffer/` (8 методов)
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `saveDraftFormsToPublicApi/` | 3/6 | `draft{car_info, seller{name,phones[],location,chats_enabled,redirect_phones}, documents{vin,pts,owners_number,year}, state{condition,mileage,image_urls[],interior_panorama}, price_info}`, **`offer_id`**, **`fingerprint`** | **объект целиком с клиента**, включая `vin` и `phones` → B7 |
| `publishDraftPublicApi/` | 1/0 | **`offer_id`**, `parent_category`, **`fingerprint`** | антифрод-хэш с клиента → B7 |
| `offerCanCreateRedirect/` | 1/1 | **`phones[]`**, `geo` | лимит объявлений по телефону |
| `getAkinatorPredictionTask/` | 4/0 | `draftId`, `category` | ML-оценка |
| `eventsFingerprint/` | 1/1 | `features{canvas,fonts,audio,screenResolution,timezone,plugins,…}` | **полный отпечаток браузера в теле** |
| `sendUserChoice/` | 4/1 | телеметрия ваз-услуг (`base_price`/`effective_price`) | — |
| **B/S** `catalogSuggest/` | 0/7 | `mark`, `model`, `year`, `body_type`, `super_gen`, `engine_type`, `gear_type`, `transmission`, `tech_param_id` | ответ до **358 973** байт → инъекция в строковые поля |
| **B/S** `prometheus/` | 0/4 | `metricType`, `metricName`, `labelValues{stepOrder,stepName}`, `time` | телеметрия |

---

## 7. UGC / логбук — `/-/ajax/ugc/` (25 методов)
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `sendUserChoice/` | 30/90 | телеметрия | самый частый метод у buyer |
| `getLogbookDiscussedNow/` | 22/53 | — | — |
| `setReactions/` | 3/1 | `objectId`, `objectType`, **`userId`**, `reactions[].emoji.value` | **`userId` в теле** → B1 |
| `getObjectReactionsListing/` | 2/0 | `objectId`, `objectType`, `reactionType`, `paging` | — |
| `createComment/` | 2/0 | `bucket`, **`entityId`**, `text` | комментарий к чужому объекту? |
| `logbookSubscribers/` | 4/1 | **`authorId`** (`user:<id>`), `pageParam` | **ID из тела** → B2 |
| `logbookSubscriptions/` | 3/1 | **`subscriberId`** (`user:<id>`), `subscriptionTypeEnum` | **ID из тела** → B2 |
| `logbookUnsubscribeGQL/` | 1/0 | **`subscriptionId`**, `mark`, `model`, `superGenId` | отписка по чужому ID? |
| `logbookSetVisibilityForUser/` | 1/8 | `action: HIDE\|SHOW`, **`logbookId`** | скрытие чужой ленты |
| `ugcUpdateRecordPrivacy/` | 1/0 | **`id`**, `value: PRIVATE\|PUBLIC` | приватность чужой записи → B3 |
| `deleteLogbookEntityGQL/` | 1/0 | **`publishedId`** | удаление чужой записи → B3 |
| `createLogbookDraft/` | 1/0 | `draft.content{title,contentEntries[],tags}`, `draft.metaInfo{recordType,contentIntention,contentType}` | — |
| `createAndPublishLogbookDraft/` | 1/0 | то же | — |
| `getLogbookProfileEntities/` | 2/0 | `page`, `page_size` | — |
| `getLogbookTags/` | 1/0 | — | — |
| **B/S** `ugcGetLogbookFeedPage/` | 0/8 | `lentaSessionId`, `searchParams{logbook_tag,page,page_size}` | **`lentaSessionId` с клиента** |
| **B/S** `getTopicsGql/` | 0/4 | — | «Gql» в имени |
| **B/S** `getLogbookDiscussions/` | 0/1 | `category`, `tab` | — |
| `getAutoLoanOffers/` `getUserCreditApplicationsCounter/` `getUserOffersCategoryCount/` | 4/3 | — | тройной дубль из других приложений |
| **B/S** `getCommentImageUploadUrl/` | 2/2 | — | **выдаёт URL загрузки картинки** (ответ `-1` — запрос не состоялся) |

---

## 8. Сравнение — `/-/ajax/desktop-compare/` (8 методов)
| Метод | S/B | Ключевые поля |
|---|---|---|
| `getComparableOffers/` | 3/0 | — |
| `getComparableModels/` | 1/0 | — |
| `getCompares/` | 2/0 | `category` |
| `deleteFromCompare/` | 2/0 | **`cardId`**, `category` |
| `getAutoLoanOffers/` `getUserCreditApplicationsCounter/` `getUserOffersCategoryCount/` | 4/0 | те же дубли |
| `sendUserChoice/` | 6/0 | телеметрия |

---

## 9. Биллинг — `/-/ajax/billing/` (3 метода)
| Метод | S/B | Ключевые поля | Почему важно |
|---|---|---|---|
| `fetchPaymentStatus/` | 18/0 | **`ticket_id`** (`banker:<hash>:PS`) | **ID платежа в теле** → B8 |
| `processPayment/` | 1/0 | `paymentParams` — **строка JSON**: `{account_refill:{ticket_id, ps_id, ps_method_id, amount, pay_gate_context:{yandex_kassa_context:{payment_token, save}}}}` | **`amount` в теле** → B9 |
| `sendUserChoice/` | 13/0 | телеметрия платежей | — |

---

## 10. Объектные страницы (не `/-/ajax/`, но с параметрами)
| Метод | Путь | S/B | Параметры |
|---|---|---|---|
| GET | `/cars/used/sale/<mark>/<model>/<offerId>/` | 1/1 | `page_from` |
| GET | `/profile/<enc_id>/` | 3/2 | `source=logbook`, `profileContextPage`, `profileContextBlock` |
| GET | `/profile/{int}/` | 1/0 | 204, те же параметры |
| GET | `/garage/{int}/` | 1/0 | `metrika` |
| GET | `/georedir/` | 1/0 | **`_csrf_token` в URL**, `geo`, **`url`** → кандидат open redirect |
| GET | `/login/`, `/logout/`, `/email/change/` | 1/4 | `r=<retpath>` |
| GET | `/billing/`, `/billing/card-pay/` | 2/2 | `paymentUUID`, `product`, `timestamp`, **`amount`** |
| GET | `/my/wallet/`, `/my/subscriptions/`, `/my/profile/`, `/history/` | 2/1 | — |

---

## 11. Кандидаты на проверку (по типам) — приоритет
| Параметр | Где | Тип | Кандидат на | Приоритет |
|---|---|---|---|---|
| **текст/описание объявления** | `chatBotPresets` + `chatOfferSuggest` + бот `autoexpert` (DeepSeek) | строка | **stored prompt injection / excessive agency** | **0 (новое)** |
| `room_id` | `chat/chatMessages`, `chatOpenRoom`, `chatPostMessage`, `chatRead`, `chatBlock` | hex32 | BOLA: чтение **и запись** в чужую переписку | **1** |
| `id: [room_id]` | `chat/chatListByIds` | hex32[] | массовое чтение чужих комнат | **1** |
| `offerIdHash` | `getOfferPhones`, `getRichVinReport`, `addToFavorites` | `<int>-<hex8>` | телефон/VIN владельца | **1** |
| дублирование | 5 приложений × `getUserOffersCategoryCount`/`getAutoLoanOffers`/`getUserCreditApplicationsCounter` | — | проверка прав забыта в одном из 5 | **1** |
| `userId` | `ugc/setReactions` | int | реакция от чужого имени | 2 |
| `authorId` / `subscriberId` | `ugc/logbookSubscribers`, `logbookSubscriptions` | `user:<int>` | чужие подписки/подписчики | 2 |
| `publishedId` / `id` | `deleteLogbookEntityGQL`, `ugcUpdateRecordPrivacy` | uuid | удаление/приватность чужой записи | 2 |
| `offerId`, `offer_id`, `sale_id` | `desktop-lk/*`, `desktop-search/getOfferCallsStats` | int | статистика/снятые объявления | 2 |
| `ticket_id` | `billing/fetchPaymentStatus` | `banker:<hash>:PS` | чужой статус платежа | 2 |
| `amount` | `billing/processPayment` | JSON-строка | манипуляция суммой | 3 (вне scope без чужого impact) |
| `query` | `desktop/searchlineSuggest`, `addToSearchlineHistory` | строка | инъекция/XSS в подсказке | 3 |
| `fingerprint` | `poffer/publishDraftPublicApi` | hex32 | подделка антифрода публикации | 3 |
| `url` | `georedir` | URL | open redirect (награда только с цепочкой) | 3 |

## 12. Идентификаторы объектов (факт из тел)
| Объект | Формат | Пример вида | Где |
|---|---|---|---|
| объявление | `<int>-<hex8>` | `1161190796-f6e628d2` | карточка, `offerIdHash`, `sale_id` |
| черновик | `<int>-<hex7>` | `…cc5b1` | `poffer` `offer_id` |
| пользователь | int | `31715121` | `userId`, `user_ref` |
| пользователь (enc) | base64url 22 симв. | `ay-X_XqdkmeXo_TKLd9-Ig` | `/profile/<enc>/` |
| дилер | `dealer:<int>` | `dealer:50292` | `user_ref`, `clientId` |
| чат-комната | hex32 | `0d114d2b32c89197ec82cf9a4ec9ff6c` | chat API |
| сообщение | hex32 | `11f1f59185dfb650b949292849a0e4e1` | `chatMessages` |
| логбук-запись | uuid | `b8872931-5a25-49cd-9e9e-69e8d937721d` | ugc |
| гараж | int | `1149135160` | `garage_id` |
| карта | `<ps>\|<id>` | `220424\|1474` | `unbindCard` |
| платёж | uuid / `banker:<hash>:PS` | `0de43b54-…` | billing |
| подписка в логбуке | int | `6862160` | `logbookSubscriptions` |
| регион | int | `47` | `geo_id` |

## 13. CDN/статика (агрегировано, пути не нужны)
| Хост | Запросов | Что |
|---|---|---|
| `avatars.avto.ru` | 1370 | фото объявлений/юзеров/дилеров, `cache-status: HIT` |
| `st.avto.ru` | 168 | бандлы `.js`, `.webp`, `.wasm` |
| `auto.ru` (статика) | 92 | `/static/yafp.html` и пр. |
| `playlist.video.auto.ru` | 44 | DASH-манифесты |
| `photo.auto.ru` | 36 | фото |
| `auth.auto.ru` | 9 | статические ресурсы |
