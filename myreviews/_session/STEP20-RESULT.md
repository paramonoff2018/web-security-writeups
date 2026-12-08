# STEP 20 — Остаток статикой: `idea/*`, `log/create`, SSRF через `firm/add-service`: ЗАКРЫТ

**Дата:** 08.12.2026, 14:27–14:37 (VM time, `-05:00`)
**Скрипты:** `_tools/static_lookup.py`, `_tools/static_slice.py`, `_tools/step20_add_service.py`,
`_tools/step20b_patterns.py`, `_tools/step20c_regex_bypass.py`
**Логи:** `_session/_tmp/step20_static_ideas.txt`, `step20_static2.txt`, `slice_idea.txt`,
`slice_log1..4.txt`, `step20_addservice.txt`, `step20_add_service.txt`, `step20b_patterns.txt`,
`step20c_regex_bypass.txt`
**Запросов:** 12 статических срезов (0 к цели) + 14 к цели (7 GET `firm/view`, 6 POST `add-service`,
1 POST `delete-service`) · **изменяющих: 0** (все отклонены 400, откат не потребовался)

---

## 20.1 — `idea/*`: ownership есть, но объект публичный

Namespace идей — `idea/` (не `idea/*` как в плане). Полный клиент из бандла:

```js
n4 = { path:"idea/", getHeaders:()=>({headers:{Authorization:`Bearer ${uf.getUserToken()}`}}),
  getAll({sort,theme,statusId,tagId,currentPage})  // GET idea/?IdeaSearch[theme|content|status|tagId]
  get(id)          // GET  idea/view?id=
  getComments(id)  // GET  idea/comments?idea_id=&page=
  getTags()        // GET  idea/tags
  getStatuses()    // GET  idea/statuses
  createIdea(e)    // POST idea/create
  like(id)         // POST idea/like?id=
  unLike(id)       // POST idea/unlike?id=
  addComment(idea_id, content, reply_to)  // POST idea/comment
  getNotViewCount()// GET  idea/not-view-count
}
```

**Вывод:** идеи — **публичный UGC-раздел** («Есть вопрос» → идеи/новости кабинета). `like`/`unlike`
на чужой идее — ожидаемая механика голосования, `view`/`comments` публичны. BOLA-поверхности
с последствием из раздела 3 нет. `createIdea` принимает произвольный объект, но это создание
**своего** объекта в публичном разделе.

**Вердикт: не проверяем запросами** — по разделу 7 публичные объекты не считаются IDOR,
а «создал свою идею» последствия не даёт. В отчёт не идёт.

## 20.2 — `log/create`: канал записи без чтения → impact недоказуем

Контракт (два клиента в бандле):

```js
// 1) телеметрия действий
add(event, user_id, extra){
  FormData: LogCreateForm[event], [user_id], [firm_id], [firm_uuid],
            [data][<key>] = JSON.stringify(value)
  POST log/create                                   // ← без Authorization
}
// 2) документация кабинета (второй клиент)
Bee = { path:"log/",
  add(event, url, data, firm_uuid, firm_id){
    FormData: LogCreateForm[event], [url], [firm_uuid] | [firm_id], [data][<key>]
    POST log/create
  }}
// 3) отписка от подписки
addRenewal(data, user_id) -> event="unsubscribe_recurrent_reason"
```

**Что важно:** `firm_id`, `firm_uuid`, `user_id` приходят **с клиента** и подставляются в запись
как есть. Это канал «клиент говорит, к какой фирме отнести событие».

**Почему не находка:**
- **Канала чтения логов в бандле нет:** `log/index`, `log/list`, `log/get`, `LogSearch` → **0 вхождений**.
  Если записи никто не читает в интерфейсе — последствия нет (раздел 7: «200 OK без серверного эффекта»).
- Ценность была бы в «записать событие в дашборд чужой фирмы» (BOLA-write). Без чтения это
  недоказуемо, а гадать «наверное, читают в админке» — противоречит правилу «без галлюцинаций».

**Вердикт: не в отчёт.** Наблюдение для письма: канал записи принимает `firm_id`/`firm_uuid`/`user_id`
от клиента — если у команды есть внутренний просмотр логов, стоит проверить скоупинг на их стороне.

## 20.3 — SSRF через `firm/add-service?url=` — гейт формата держит

Контракт:

```js
addService(firm_id, service, url)  // POST firm/add-service?id=<firm_id>  {"service":N,"url":"..."}
removeService(firm_id, service)    // POST firm/delete-service?id=<firm_id>  {"service":N}
addServiceAnswer(firm_id, service, login, password)  // start-service-answer-request
```

Объект услуги в `firm/view.services[<service>]` содержит `url`, **`url_private`**, `status`,
`date_parse`, `count` → сервер **парсит** ссылку (исходящий запрос существует).

### Что пробовали (только своя фирма 96978)

| # | Вход | HTTP | Ответ |
|---|---|---|---|
| A0 | baseline `firm/view` | 200 | `services[6]`: `url='enabled'`, `status=2`, `count=5`, `date_parse='05.12.2026 10:32:04 MSK'` |
| A1 | `service=1`, `url=http://192.168.4.72:8000/` | **400** | «Ссылка не соответствует формату!» |
| A3 | + `url_private` в JSON (mass assignment) | **400** | тот же отказ |
| A3b | + `url_private` form-urlencoded | **400** | тот же отказ |
| P1 | `service=1`, `url=https://yandex.ru@192.168.4.72:8000/` | **400** | формат не прошёл |
| P1 | `service=2` 2gis / `service=3` google / `service=4` otzovik (тот же userinfo-трюк) | **400** | формат не прошёл |
| B1 | `service=11`, `url=https://192.168.4.72:8000/hostings.info` (обход «точка-джокер» [11]) | **400** | формат не прошёл |
| B2 | `service=11`, `url=https://192.168.4.72:8000/xhostingsYinfo` (контроль той же дыры) | **400** | формат не прошёл |

Состояние после: `services` = `['6']`, `url='enabled'`, `status=2`, `count=5` — **как в baseline**,
откат не потребовался (ни одна попытка не создала запись).

### Регэкспы известны заранее — и всё равно не обходятся

`firm/patterns` (публичный, 2062 б) отдаёт 20 шаблонов. Они действительно написаны небрежно —
точки не экранированы, хвосты не заякорены:

```
[1]  ^https:\/\/yandex.(ru|kz|by|com)\/maps\/org\/(.+?)\/(.+?)\/reviews     <- "yandex." — джокер
[4]  ^https:\/\/(.+?\.)?zoon\.(ru|uz|kz|by|az)\/(.+?)\/(.+?)                <- хвост не заякорен
[11] ^https:\/\/.+?.hostings.info.+?                                        <- точки-джокеры
```

Строка `https://192.168.4.72:8000/hostings.info` **формально проходит** шаблон `[11]`
(`.+?` = `192.168.4.72:8000`, `.` = `/`, `.+?` = пусто). Но сервер её **отклонил** ->
значит проверка не сводится к `preg_match` по этому списку: есть дополнительное условие
(например, сверка хоста с доменом площадки). Гейт **строже**, чем опубликованные регэкспы.

**Вердикт: SSRF через `add-service.url` не подтверждён.** Внутренний адрес в поле `url`
не принимается ни в одной из шести форм. `url_private` через масс-ассайнмент не задаётся.

---

## Итог по шагу

| Вектор | Вердикт |
|---|---|
| `idea/*` (ownership) | публичный UGC; `like`/`comment` на чужой — ожидаемо; не IDOR |
| `log/create` (`firm_id`/`firm_uuid`/`user_id` с клиента) | канала чтения нет -> impact недоказуем, не в отчёт |
| SSRF `firm/iplocate-address` (шаг 18) | геолокатор, не фетчер — закрыт |
| SSRF `firm/add-service.url` | гейт формата строже опубликованных регэкспов — закрыт |

**Подтверждённых уязвимостей: 0. Отчётов: 0.**

## Побочное наблюдение (hardening, для письма)

1. `firm/patterns` — **публичный** эндпоинт без JWT, отдаёт полный список регэкспов валидации
   ссылок. Сам по себе не уязвимость, но это готовая карта для обхода валидации.
2. Регэкспы в `firm/patterns` написаны с незаэкранированными точками и без `$` в конце
   (`yandex.` вместо `yandex\.`, хвост `(.+?)` не заякорен). Сейчас гейт их «перекрывает»
   дополнительной проверкой, но при рефакторинге это станет дырой. Стоит упомянуть.
3. `log/create` принимает `firm_id`/`firm_uuid`/`user_id` из тела запроса без видимого гейта —
   если логи читаются в админке, нужен серверный скоупинг.
