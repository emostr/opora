# Опора — платформа доступной психологической самопомощи

Бесплатный хаб самопомощи: клинический скрининг, игры-новеллы о психике, экстренная помощь и зашифрованный дневник КПТ.
Монолит на Rails 8.1 + Hotwire + Tailwind + SQLite, без внешних сервисов, CDN и трекеров.

## Быстрый старт

```bash
bundle install
bin/rails db:prepare db:seed   # схема + контент (методики, истории, справочники)
bin/dev                        # http://localhost:3000 — Puma сам пересобирает Tailwind, foreman не нужен
bin/rails test                 # 102 теста (Ruby)
node --test test/javascript    # 11 тестов шифрования дневника (тот же WebCrypto, что в браузере)
```

`config/master.key` расшифровывает `config/credentials.yml.enc` (ключи серверного шифрования e-mail и второго слоя дневника).
Он не попадает в git — храните его отдельно от бэкапов.

## Модули

| Модуль | Где в коде | Как работает |
|---|---|---|
| **А. Умный скрининг** | `AttemptsController`, `AnswersController`, `AssessmentScorer`, `MonthlyProgress` | PHQ-9 (депрессия), GAD-7 (тревога), OCI-R (ОКР), PSS-10 (стресс) — все в свободном доступе. Один вопрос на экране; ответ сохраняется в БД, карточка заменяется через Turbo Stream. Баллы считаются по субшкалам (обратные пункты PSS-10 — через баллы вариантов), интерпретация — из `score_bands`. Для аккаунтов — помесячная динамика (SVG). Пункт PHQ-9 о мыслях о смерти сразу показывает блок экстренной помощи. |
| **Б. Игры-новеллы** | `Playthrough#choose!`, `ChoicesController`, `db/seeds/stories/*.yml` | Граф сцен в SQLite. Выбор применяет эффекты к скрытым шкалам; выборы с `requirements` блокируются («не хватает сил»). Экран перерисовывается через Turbo Stream. В конце — разбор пути и найденные когнитивные искажения. |
| **В. «Мне плохо сейчас»** | `sos/show`, `breathing_controller.js`, `grounding_controller.js` | Квадратное дыхание (4-4-4-4 и 4-2-6-2) с вибрацией и Wake Lock; миссии заземления («найди 3 зелёных пиксельных предмета», 5-4-3-2-1, удержание опоры); телефоны из таблицы `crisis_lines`. Работает без регистрации. |
| **Г. Личный кабинет** | `DashboardController`, `JournalEntriesController`, `DiaryKeysController`, `app/javascript/lib/diary_crypto.js` | Свободные записи и КПТ-дневник мыслей (6 шагов, искажения, сила эмоции до и после). **Шифруются в браузере** ключом из пароля — см. раздел ниже. |

Дизайн: нейтральная тема (Open Sans) для всего сайта; игры живут в скоупе `.pixel-theme` (шрифт Tiny5, тёплая палитра, пиксель-арт).
Светлая и тёмная темы, мобильная нижняя навигация. Шрифты лежат локально в `app/assets/fonts`.

## Схема базы данных

```
                        ┌──────────────────── КОНТЕНТ (из db/seeds/**/*.yml) ─────────────────────┐
                        │                                                                         │
 assessments ─┬─< assessment_subscales ─┐        stories ─┬─< story_stats                       │
              ├─< assessment_questions ─┤(субшкала)        └─< story_nodes ─< story_choices ──┐   │
              │        └─< assessment_options              (target_node ─────────┘           │   │
              └─< score_bands (диапазон для общего балла или субшкалы)                       │   │
                                                cognitive_distortions >───────────────────────┘   │
 crisis_lines                                          │ (выбор «распознаёт» искажение)          │
                        └──────────────────────────────┼──────────────────────────────────────────┘
                                                       │
                        ┌──────────────── ДАННЫЕ ПОЛЬЗОВАТЕЛЕЙ ───────────────┼───────────────────┐
 users ─┬─< sessions                                    │                                       │
        ├─< assessment_attempts ─┬─< attempt_answers (вопрос + вариант + балл)                  │
        │   (или visitor_token)  └─< attempt_scale_scores (снимок баллов субшкал → графики)     │
        ├─< playthroughs ─< playthrough_steps (узел, выбор, шкалы после хода)                   │
        │   (или visitor_token)                                                                 │
        ├─< journal_entries (payload — шифротекст из браузера)                                  │
        └── diary_keys (ключ дневника, завёрнутый паролем и ключом восстановления)              │
                        └───────────────────────────────────────────────────────────────────────┘
```

### Контент

| Таблица | Назначение | Ключевые поля |
|---|---|---|
| `assessments` | Методика (PHQ-9, GAD-7, OCI-R, PSS-10) | `slug`, `short_name`, `instructions`, `primary_scale` (`total` или `subscales` — для методик без общего балла), `published` (убранные из YAML снимаются с публикации, история прохождений сохраняется) |
| `assessment_subscales` | Клиническая субшкала | `key`, `title` (напр. «Соматические проявления») |
| `assessment_questions` | Вопрос | `position`, `prompt`, `hint`, `assessment_subscale_id`, `alert_threshold` — балл, при котором показывается экстренная помощь |
| `assessment_options` | Вариант ответа | `label`, `value` (балл) |
| `score_bands` | Интерпретация | `min_score..max_score`, `severity` 0–4, `label`, `recommendation`; `assessment_subscale_id = NULL` — для общего балла |
| `stories` | Игра-новелла | `mode` (0 — «Шаг в чужие ботинки», 1 — «Интерн»), `condition`, `start_node_key`, `content_warning` |
| `story_stats` | Скрытая шкала | `key`, `label`, `initial/min/max_value`, `polarity` (чем больше — лучше/хуже) |
| `story_nodes` | Сцена | `key`, `speaker`, `body`, `scene_image`, `insight` (психообразование), `ending_kind` (NULL — не концовка) |
| `story_choices` | Переход | `target_node_id`, `effects` JSON `{"panic": 2}`, `requirements` JSON `{"energy": {"min": 3}}`, `quality` (помогает/нейтрально/усугубляет), `feedback`, `cognitive_distortion_id` |
| `cognitive_distortions` | Справочник КПТ | `key`, `name`, `description`, `challenge_question` — общий для игр и дневника |
| `crisis_lines` | Телефоны помощи | `phone`, `hours`, `region`, `free_of_charge`, `active` |

### Данные пользователей

| Таблица | Назначение | Приватность |
|---|---|---|
| `users` | Аккаунт | `email_address` зашифрован **детерминированно** (поиск при входе работает, в файле БД — шум); `password_digest` — bcrypt |
| `sessions` | Входы | Только `user_agent`, IP **не сохраняется** |
| `assessment_attempts` | Прохождение теста | `user_id` **или** `visitor_token` (аноним); `status`, `current_position`, `total_score`, `score_band_id`, `flagged` |
| `attempt_answers` | Ответ на вопрос | уникален в паре (попытка, вопрос) — можно вернуться назад и изменить ответ |
| `attempt_scale_scores` | Балл субшкалы на момент завершения | основа графиков динамики |
| `playthroughs` | Прохождение игры | `user_id` или `visitor_token`; `current_node_id`, `stats` JSON, `status` |
| `playthrough_steps` | История ходов | для «разбора пути» в концовке |
| `journal_entries` | Запись дневника | `payload` — JSON `{"v":1,"iv","ct"}`, шифротекст AES-256-GCM **из браузера** (весь текст, искажения, сила эмоций), поверх — второй серверный слой. Открыто: `entry_on`, `kind`, `mood` (для графика) |
| `diary_keys` | Ключ дневника | `password_salt` + `password_wrapped_key` (ключ, завёрнутый ключом из пароля), `recovery_salt` + `recovery_wrapped_key` (завёрнутый ключом восстановления), `kdf_iterations` (600 000) |

Анонимы получают случайный `visitor_token` в подписанной cookie. После регистрации или входа их прохождения переходят в аккаунт (`User#claim_visitor_records!`).
Анонимные данные старше 7 дней удаляет `PurgeAnonymousDataJob` (ежедневно в 4:00, `config/recurring.yml`).
Удаление аккаунта (`/account/edit`) каскадно стирает все данные пользователя.

## Редактирование контента

Все тексты лежат в YAML: `db/seeds/assessments/*.yml`, `db/seeds/stories/*.yml`, `db/seeds/distortions.yml`, `db/seeds/crisis_lines.yml`.
После правки запустите `bin/rails db:seed`: загрузка идемпотентна, прохождения пользователей сохраняются.
Сейчас в «Опоре» 11 историй. «Шаг в чужие ботинки»: «Час пик» (паника), «Сто вкладок» (СДВГ), «Что, если…» (ГТР),
«Серое утро» (депрессия), «Чистые руки» (ОКР), «Вечеринка» (социальная тревога), «Три часа ночи» (бессонница).
«Интерн-психотерапевт»: Аня (социальная тревога), Михаил (депрессия), Катя (паническое расстройство), Лена (ОКР, мысли о вреде).

Два теста страхуют сюжеты от ошибок при правке YAML:
- `story_graph_test.rb` — все сцены достижимы, нет тупиков, есть светлая концовка;
- `story_playability_test.rb` — полный обход реальных состояний игры (сцена + шкалы) с учётом требований «не хватает сил»:
  ни в одном состоянии игрок не застревает, светлая концовка достижима, нет выборов, которые не открываются ни на одном пути
  (кроме намеренных, перечисленных в `ILLUSTRATIVE`).

Пиксель-арт генерируется кодом (`lib/pixel_art.rb`). Пересборка: `bin/rails pixel_art:build` (сцены по 6–16 КБ).

## Деплой на домашний Debian (Nginx + Puma)

```bash
sudo apt install nginx sqlite3 certbot python3-certbot-nginx build-essential libyaml-dev
sudo adduser --system --group --home /home/opora opora     # + rbenv с Ruby 4.0.7 для этого пользователя
sudo mkdir -p /srv/opora/shared /srv/opora/backups && sudo chown -R opora: /srv/opora
sudo -u opora git clone <репозиторий> /srv/opora/current
sudo -u opora cp /srv/opora/current/deploy/opora.env.example /srv/opora/shared/opora.env   # заполнить, chmod 600
sudo cp /srv/opora/current/deploy/systemd/opora.service /etc/systemd/system/
sudo cp /srv/opora/current/deploy/nginx/opora.conf /etc/nginx/sites-available/opora
sudo ln -s /etc/nginx/sites-available/opora /etc/nginx/sites-enabled/
sudo certbot --nginx -d oporaforyou.ru -d www.oporaforyou.ru
sudo -u opora /srv/opora/current/deploy/bin/deploy          # bundle, assets, migrate, seed, restart
```

- **Puma:** 2 процесса × 3 потока (`WEB_CONCURRENCY=2` под 4 ядра i5-2400); Solid Queue работает внутри Puma (`SOLID_QUEUE_IN_PUMA=1`), отдельный сервис не нужен.
- **Nginx** отдаёт `/assets` с вечным кешем и gzip, не пишет IP в access-лог, ограничивает частоту запросов к входу.
- **Бэкапы:** `deploy/bin/backup` делает горячий `.backup` SQLite. В cron: `30 3 * * * /srv/opora/current/deploy/bin/backup`. Храните бэкапы БД и `master.key` **в разных местах**.
- Без домена (проверка в локальной сети) поставьте `FORCE_SSL=false ASSUME_SSL=false` и добавьте IP в `APP_HOSTS`.
- Для сброса пароля по почте задайте `SMTP_*` в `opora.env`.

## Шифрование дневника в браузере

```
пароль ──PBKDF2-SHA256, 600 000 итераций, соль──► ключ из пароля ──┐
                                                                   ├─ заворачивают ─► ключ дневника (AES-256-GCM) ─► записи
ключ восстановления (160 бит) ──PBKDF2, своя соль──► ключ ─────────┘
```

- Ключ дневника создаётся в браузере (`diary_setup_controller.js`) и уходит на сервер только завёрнутым. Сервер проверяет пароль (как при входе), чтобы ключ не завернули паролем с опечаткой.
- На устройстве ключ лежит в IndexedDB как **неэкспортируемый** `CryptoKey` и стирается при выходе (`Clear-Site-Data: "storage"` + JS).
- Запись шифруется целиком (`diary_controller.js`) с привязкой к пользователю (AAD) — подменённый или чужой шифротекст не расшифруется. У текстовых полей формы **нет атрибута `name`**, поэтому открытый текст не может уйти на сервер даже при сбое JS.
- Страницы дневника отдаются с `Cache-Control: no-store` и `turbo-cache-control: no-cache` — расшифрованный текст не оседает в кеше.
- **Цена** (написана на сайте при создании ключа и на странице «О проекте»): забыт пароль и потерян ключ восстановления — записи не восстановить никому. Сброс пароля по почте возвращает аккаунт, но для старых записей нужен ключ восстановления (после него дневник перезаворачивается новым паролем).
- WebCrypto работает только в защищённом контексте: HTTPS или `localhost`. В режиме `FORCE_SSL=false` по IP в локальной сети дневник недоступен.
- Граница модели угроз: шифрование защищает от кражи сервера, базы, бэкапов и от любопытного администратора. Как и у любого веб-приложения, оно предполагает, что код, который сайт отдаёт в браузер, не подменён.

## Безопасность и приватность

- Строгая CSP: только свои скрипты (с nonce), никаких внешних источников, `frame-ancestors 'none'`.
- Тексты дневника, ответы тестов (`option_id`) и e-mail вырезаются из логов (`filter_parameter_logging.rb`).
- Rate limit на вход, регистрацию и сброс пароля (в Rails и в Nginx).
- `bin/brakeman` и `bin/bundler-audit` — без предупреждений; `bin/rubocop` — чисто.

## Что важно знать до запуска

1. **Лицензии методик.** PHQ-9 и GAD-7 — в свободном доступе (разрешение не требуется). OCI-R и PSS-10 распространяются свободно для клинического, исследовательского и некоммерческого использования — для бесплатной «Опоры» этого достаточно, но при появлении коммерческой части (платные услуги, реклама) условия стоит перепроверить.
2. **Телефоны доверия** в `db/seeds/crisis_lines.yml` нужно проверить на актуальность перед запуском.
3. Платформа — инструмент самопомощи и психопросвещения; формулировки результатов это подчёркивают. Тексты историй и интерпретаций стоит вычитать с практикующим психологом.
