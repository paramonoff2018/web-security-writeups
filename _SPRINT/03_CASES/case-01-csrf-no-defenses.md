# CASE-01: CSRF без защиты (смена email)

**Тип:** lab (PortSwigger Web Security Academy)
**Категория:** web / CSRF (CWE-352, OWASP A01:2021)
**Источник:** PortSwigger Academy — «CSRF vulnerability with no defenses» (Apprentice)
**Дата:** 2026-12-14
**Статус:** готов (кейс с фиксом; полный отчёт-пример — `01_PROFILE/EXAMPLE_REPORT.md`)

## Контекст

Форма смены email в `/my-account/change-email`. Стек: стандартное веб-приложение,
сессия в cookie. Аутентификация — обычная сессионная кука.

## Уязвимость

Сервер принимает `POST /my-account/change-email` с телом `email=...` **без CSRF-токена**
и **без проверки Origin/Referer**. Браузер жертвы автоматически прикладывает сессионную
куку → чужой сайт может отправить запрос от её имени.

## Шаги воспроизведения

1. Залогиниться как `wiener:peter`, отправить форму смены email.
2. В Burp HTTP history — запрос `POST /my-account/change-email`, тело `email=...`.
3. Убедиться: CSRF-токена и проверки Origin/Referer нет.
4. Разместить на своём сайте авто-отправляющуюся форму:

```html
<form method="POST" action="https://YOUR-LAB-ID.web-security-academy.net/my-account/change-email">
    <input type="hidden" name="email" value="pwned@evil-user.net">
</form>
<script>
    document.forms[0].submit();
</script>
```

5. Жертва открывает страницу → email меняется без её ведома.

## Impact

- Смена email жертвы → захват аккаунта через `forgot-password` (письмо уходит на email атакующего).
- Аналогично — любые чувствительные действия (перевод, смена пароля, привязка карты).

## Почему сработало

- Браузер сам прикладывает куку к запросу на домен лабы (SameSite не мешает).
- Сервер не отличает запрос с чужого origin от легитимного (нет токена/проверки).

## Фикс (код/конфиг)

**1. CSRF-токен (синхронизация с сессией):**
```python
# при рендере формы
token = secrets.token_urlsafe(32)
session['csrf'] = token
# <input type="hidden" name="csrf" value="{{ token }}">

# при обработке POST
def change_email(request):
    if request.form.get('csrf') != session.get('csrf'):
        abort(403)          # токен обязателен и совпадает
    ...
```

**2. Проверка Origin/Referer** для state-changing запросов:
```python
if request.headers.get('Origin') not in ALLOWED_ORIGINS:
    abort(403)
```

**3. Cookie с флагом SameSite:**
```
Set-Cookie: session=...; Secure; HttpOnly; SameSite=Lax
```
`Lax` пропускает top-level GET-переходы, но блокирует cross-site POST.

## Чему научился

- Браузер — «неявный помощник»: куки уходят автоматически, поэтому любое
  state-changing действие без токена = CSRF.
- Защита в 3 слоя: токен + Origin/Referer + SameSite. Токен — главный.
- Дальше (самостоятельно): SameSite не панацея (поддомены, старые браузеры) →
  токен всё равно нужен.
