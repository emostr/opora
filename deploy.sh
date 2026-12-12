#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
#  Опора — развёртывание на Debian (Nginx + Puma + SQLite)
#
#  sudo ./deploy.sh install     первая установка (можно запускать повторно)
#  sudo ./deploy.sh             обновить до свежей версии из git
#  sudo ./deploy.sh help        все команды
#
#  После install скрипт доступен как команда: sudo opora <команда>
# ─────────────────────────────────────────────────────────────────────────────
set -Eeuo pipefail

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"
CONF_FILE="${DEPLOY_CONF:-$SCRIPT_DIR/deploy.conf}"
TEMPLATES_DIR="$SCRIPT_DIR/deploy/templates"

# ─── Вывод ───────────────────────────────────────────────────────────────────
if [[ -t 1 ]]; then
  BOLD=$'\e[1m'; DIM=$'\e[2m'; GREEN=$'\e[32m'; YELLOW=$'\e[33m'; RED=$'\e[31m'; RESET=$'\e[0m'
else
  BOLD=""; DIM=""; GREEN=""; YELLOW=""; RED=""; RESET=""
fi
step() { printf '\n%s==> %s%s\n' "$BOLD" "$*" "$RESET"; }
info() { printf '    %s\n' "$*"; }
ok()   { printf '    %s✓ %s%s\n' "$GREEN" "$*" "$RESET"; }
warn() { printf '    %s! %s%s\n' "$YELLOW" "$*" "$RESET" >&2; }
die()  { printf '\n%s✗ %s%s\n' "$RED" "$*" "$RESET" >&2; exit 1; }
on_error() { printf '\n%s✗ Команда завершилась с ошибкой (строка %s): %s%s\n' "$RED" "$1" "$2" "$RESET" >&2; }
trap 'on_error "$LINENO" "$BASH_COMMAND"' ERR
LAST_BACKUP=""

# ─── Конфигурация ────────────────────────────────────────────────────────────
load_config() {
  [[ -f "$CONF_FILE" ]] || die "Нет файла настроек $CONF_FILE
    Создайте его:  cp $SCRIPT_DIR/deploy.conf.example $SCRIPT_DIR/deploy.conf  и заполните."

  # shellcheck source=deploy.conf.example
  source "$CONF_FILE"

  : "${REPO_URL:?Укажите REPO_URL в deploy.conf}"
  : "${BRANCH:=main}"
  : "${DOMAIN:?Укажите DOMAIN в deploy.conf}"
  : "${EXTRA_DOMAINS:=}"
  : "${USE_SSL:=true}"
  : "${LETSENCRYPT_EMAIL:=}"
  : "${MASTER_KEY_FILE:=}"
  : "${RAILS_MASTER_KEY:=}"
  : "${APP_NAME:=opora}"
  : "${APP_USER:=opora}"
  : "${APP_DIR:=/srv/opora}"
  : "${PORT:=3000}"
  : "${WEB_CONCURRENCY:=2}"
  : "${RAILS_MAX_THREADS:=3}"
  : "${KEEP_RELEASES:=5}"
  : "${BACKUP_DIR:=$APP_DIR/backups}"
  : "${BACKUP_HOUR:=3}"
  : "${BACKUP_KEEP_DAYS:=14}"
  : "${CONFIGURE_UFW:=true}"
  : "${SSH_PORT:=22}"
  : "${AUTO_SECURITY_UPDATES:=true}"

  [[ "$APP_NAME" =~ ^[a-z][a-z0-9_-]*$ ]] || die "APP_NAME может содержать только латиницу в нижнем регистре, цифры, - и _"
  [[ "$USE_SSL" == true || "$USE_SSL" == false ]] || die "USE_SSL должен быть true или false"
  [[ "$PORT" =~ ^[0-9]+$ && "$SSH_PORT" =~ ^[0-9]+$ && "$BACKUP_HOUR" =~ ^([0-9]|1[0-9]|2[0-3])$ ]] \
    || die "PORT, SSH_PORT и BACKUP_HOUR должны быть числами (BACKUP_HOUR — от 0 до 23)"
  if [[ "$USE_SSL" == true && ! "$LETSENCRYPT_EMAIL" =~ ^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$ ]]; then
    die "Для USE_SSL=true укажите настоящий LETSENCRYPT_EMAIL"
  fi
  for value in "$DOMAIN" "$EXTRA_DOMAINS"; do
    [[ "$value" != *'"'* && "$value" != *'$'* && "$value" != *'\'* ]] || die "Значения в deploy.conf не должны содержать символы \" \$ \\"
  done
  if [[ -n "$MASTER_KEY_FILE" && "$MASTER_KEY_FILE" != /* ]]; then
    MASTER_KEY_FILE="$SCRIPT_DIR/$MASTER_KEY_FILE"
  fi

  RELEASES_DIR="$APP_DIR/releases"
  SHARED_DIR="$APP_DIR/shared"
  CURRENT_LINK="$APP_DIR/current"
  ENV_FILE="$SHARED_DIR/$APP_NAME.env"
  MASTER_KEY_PATH="$SHARED_DIR/config/master.key"
  : "${RUBY_BUILD_TMPDIR:=$SHARED_DIR/tmp/ruby-build}"
  [[ "$RUBY_BUILD_TMPDIR" == /* ]] || die "RUBY_BUILD_TMPDIR должен быть абсолютным путём"
  APP_HOME="/home/$APP_USER"
  RBENV_ROOT="$APP_HOME/.rbenv"
  SERVER_NAMES="$DOMAIN${EXTRA_DOMAINS:+ $EXTRA_DOMAINS}"
  DB_FILE="$SHARED_DIR/storage/production.sqlite3"
  export APP_NAME APP_USER APP_DIR PORT DOMAIN SERVER_NAMES ENV_FILE RBENV_ROOT
}

require_root() {
  [[ $EUID -eq 0 ]] || die "Нужны права администратора: sudo $0 ${COMMAND:-}"
}

check_conf_permissions() {
  local mode
  mode=$(stat -c '%a' "$CONF_FILE" 2>/dev/null || echo 600)
  if [[ "$mode" != 600 && "$mode" != 400 ]]; then
    chmod 600 "$CONF_FILE"
    warn "deploy.conf содержит секреты — права изменены на 600"
  fi
}

# Выполнить команду от имени пользователя приложения, с rbenv и переменными окружения приложения
as_app() {
  sudo -u "$APP_USER" -H bash -c "
    set -Eeuo pipefail
    cd ~
    export RBENV_ROOT='$RBENV_ROOT'
    export PATH='$RBENV_ROOT/shims:$RBENV_ROOT/bin:/usr/local/bin:/usr/bin:/bin'
    if [ -r '$ENV_FILE' ]; then set -a; . '$ENV_FILE'; set +a; fi
    $1
  "
}

render() { # render <шаблон> <куда>
  # Подставляем только наши переменные — переменные nginx ($host, $uri…) остаются как есть
  # shellcheck disable=SC2016
  envsubst '${APP_NAME} ${APP_USER} ${APP_DIR} ${PORT} ${DOMAIN} ${SERVER_NAMES} ${ENV_FILE} ${RBENV_ROOT}' \
    < "$TEMPLATES_DIR/$1" > "$2"
}

current_release() { [[ -L "$CURRENT_LINK" ]] && readlink -f "$CURRENT_LINK" || true; }

# Релизы, которые успешно прошли проверку здоровья (помечены файлом .healthy), — новые первыми
healthy_releases() {
  local dir
  while IFS= read -r dir; do
    [[ -f "$dir/.healthy" ]] && printf '%s\n' "$dir"
  done < <(find "$RELEASES_DIR" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -r)
  return 0
}

# ─── Установка системы ───────────────────────────────────────────────────────
install_packages() {
  step "Системные пакеты"
  grep -qiE '^(ID|ID_LIKE)=.*debian' /etc/os-release || warn "Скрипт рассчитан на Debian — на этой системе возможны отличия"
  local packages=(
    git curl ca-certificates gnupg sudo cron gettext-base
    build-essential autoconf bison pkg-config rustc
    libssl-dev libyaml-dev zlib1g-dev libffi-dev libgmp-dev libreadline-dev
    sqlite3 libsqlite3-dev nginx
  )
  [[ "$USE_SSL" == true ]] && packages+=(certbot)
  [[ "$CONFIGURE_UFW" == true ]] && packages+=(ufw)
  [[ "$AUTO_SECURITY_UPDATES" == true ]] && packages+=(unattended-upgrades)
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq --no-install-recommends "${packages[@]}" >/dev/null
  ok "Установлено: ${#packages[@]} пакетов"
}

setup_user_and_dirs() {
  step "Пользователь и каталоги"
  if ! id -u "$APP_USER" >/dev/null 2>&1; then
    useradd --system --create-home --home-dir "$APP_HOME" --shell /bin/bash "$APP_USER"
    ok "Создан системный пользователь $APP_USER"
  fi
  install -d -o "$APP_USER" -g "$APP_USER" -m 750 "$APP_DIR" "$RELEASES_DIR" "$SHARED_DIR"
  install -d -o "$APP_USER" -g "$APP_USER" -m 750 \
    "$SHARED_DIR/log" "$SHARED_DIR/tmp" "$SHARED_DIR/tmp/pids" "$SHARED_DIR/tmp/cache" "$SHARED_DIR/bundle"
  # База и ключ — только для пользователя приложения (nginx в группе, но сюда не заглянет)
  install -d -o "$APP_USER" -g "$APP_USER" -m 700 "$SHARED_DIR/storage" "$SHARED_DIR/config" "$BACKUP_DIR"
  install -d -m 755 /var/www/letsencrypt
  # nginx отдаёт статику из public/ — даём ему проход по каталогам
  usermod -aG "$APP_USER" www-data
  ok "$APP_DIR готов"
}

install_master_key() {
  step "Ключ шифрования (master.key)"
  local key=""
  if [[ -n "$RAILS_MASTER_KEY" ]]; then
    key="$RAILS_MASTER_KEY"
  elif [[ -n "$MASTER_KEY_FILE" && -f "$MASTER_KEY_FILE" ]]; then
    key="$(tr -d '[:space:]' < "$MASTER_KEY_FILE")"
  elif [[ -f "$MASTER_KEY_PATH" ]]; then
    ok "Уже установлен"
    return
  else
    die "Не найден master.key.
    Скопируйте его с компьютера разработки:  scp config/master.key <сервер>:$SCRIPT_DIR/master.key
    или вставьте содержимое в RAILS_MASTER_KEY в deploy.conf."
  fi
  [[ "$key" =~ ^[0-9a-f]{32}$ ]] || die "master.key должен состоять из 32 шестнадцатеричных символов"
  printf '%s' "$key" > "$MASTER_KEY_PATH"
  chown "$APP_USER:$APP_USER" "$MASTER_KEY_PATH"
  chmod 600 "$MASTER_KEY_PATH"
  ok "Сохранён в $MASTER_KEY_PATH (права 600)"
  if [[ -n "$MASTER_KEY_FILE" && -f "$MASTER_KEY_FILE" ]]; then
    info "${DIM}Исходный файл $MASTER_KEY_FILE больше не нужен — можно удалить. Храните копию в надёжном месте.${RESET}"
  fi
}

write_env_file() {
  local hosts="$DOMAIN" name
  for name in $EXTRA_DOMAINS; do hosts+=",$name"; done
  cat > "$ENV_FILE" <<EOF
# Сгенерировано deploy.sh из deploy.conf — правьте deploy.conf и запустите sudo ./deploy.sh config
RAILS_ENV=production
RAILS_LOG_LEVEL=info
PORT=$PORT
BIND_HOST=127.0.0.1
WEB_CONCURRENCY=$WEB_CONCURRENCY
RAILS_MAX_THREADS=$RAILS_MAX_THREADS
SOLID_QUEUE_IN_PUMA=1
APP_HOSTS=$hosts
FORCE_SSL=$USE_SSL
ASSUME_SSL=$USE_SSL
EOF
  chown "root:$APP_USER" "$ENV_FILE"
  chmod 640 "$ENV_FILE"
}

install_ruby_toolchain() {
  step "rbenv и ruby-build"
  if [[ ! -d "$RBENV_ROOT" ]]; then
    as_app "git clone --quiet --depth 1 https://github.com/rbenv/rbenv.git '$RBENV_ROOT'
            git clone --quiet --depth 1 https://github.com/rbenv/ruby-build.git '$RBENV_ROOT/plugins/ruby-build'"
    ok "Установлены в $RBENV_ROOT"
  else
    # Свежий ruby-build знает о новых версиях Ruby
    as_app "git -C '$RBENV_ROOT/plugins/ruby-build' pull --quiet --ff-only" || warn "Не удалось обновить ruby-build"
    ok "Уже установлены"
  fi
}

ensure_ruby() { # ensure_ruby <версия>
  local version="$1"
  local log="$SHARED_DIR/log/ruby-build.log"
  local version_arg tmpdir_arg log_arg
  printf -v version_arg '%q' "$version"
  printf -v tmpdir_arg '%q' "$RUBY_BUILD_TMPDIR"
  printf -v log_arg '%q' "$log"

  if as_app "rbenv versions --bare | grep -Fxq -- $version_arg"; then
    return
  fi
  step "Компиляция Ruby $version"
  info "Это займёт 5–15 минут — один раз на каждую новую версию Ruby."
  info "Каталог сборки: $RUBY_BUILD_TMPDIR"
  as_app "umask 077; mkdir -p -- $tmpdir_arg && test -w $tmpdir_arg" \
    || die "Пользователь $APP_USER не может писать в каталог сборки $RUBY_BUILD_TMPDIR"
  if ! as_app "umask 077
               TMPDIR=$tmpdir_arg MAKE_OPTS='-j$(nproc)' RUBY_CONFIGURE_OPTS='--disable-install-doc' \
                 rbenv install $version_arg > $log_arg 2>&1"; then
    as_app "tail -n 40 -- $log_arg" >&2 || true
    warn "Свободное место и inode в каталогах сборки и установки:"
    df -h -- "$RUBY_BUILD_TMPDIR" "$RBENV_ROOT" >&2 || true
    df -i -- "$RUBY_BUILD_TMPDIR" "$RBENV_ROOT" >&2 || true
    die "Не удалось собрать Ruby $version. Полный журнал: $log"
  fi
  ok "Ruby $version установлен"
}

install_service() {
  step "Сервис systemd"
  render app.service.tmpl "/etc/systemd/system/$APP_NAME.service"
  systemctl daemon-reload
  systemctl enable --quiet "$APP_NAME"
  ok "/etc/systemd/system/$APP_NAME.service"
}

install_nginx() {
  step "Nginx"
  render nginx-app.conf.tmpl "/etc/nginx/snippets/$APP_NAME-app.conf"
  local site="/etc/nginx/sites-available/$APP_NAME"
  if [[ "$USE_SSL" == true && -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]]; then
    render nginx-https.conf.tmpl "$site"
    ok "Режим HTTPS"
  else
    render nginx-http.conf.tmpl "$site"
    ok "Режим HTTP"
  fi
  ln -sfn "$site" "/etc/nginx/sites-enabled/$APP_NAME"
  # Стандартная заглушка nginx перехватила бы запросы
  if [[ -L /etc/nginx/sites-enabled/default ]]; then
    rm /etc/nginx/sites-enabled/default
    info "Отключена стандартная страница nginx"
  fi
  nginx -t -q || die "Конфигурация nginx не прошла проверку (см. вывод выше)"
  systemctl enable --quiet nginx
  systemctl reload nginx 2>/dev/null || systemctl restart nginx
}

obtain_certificate() {
  [[ "$USE_SSL" == true ]] || return 0
  step "HTTPS-сертификат Let's Encrypt"
  if [[ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]]; then
    ok "Сертификат уже есть — продление автоматическое (certbot.timer)"
    return
  fi
  local args=(certonly --webroot -w /var/www/letsencrypt --non-interactive --agree-tos
              --email "$LETSENCRYPT_EMAIL" --cert-name "$DOMAIN"
              --deploy-hook "systemctl reload nginx" -d "$DOMAIN")
  local name
  for name in $EXTRA_DOMAINS; do args+=(-d "$name"); done
  if ! certbot "${args[@]}"; then
    die "Не удалось получить сертификат. Проверьте:
    • домен $DOMAIN указывает на внешний IP вашего роутера (dig +short $DOMAIN);
    • на роутере проброшены порты 80 и 443 на этот компьютер;
    • провайдер не блокирует входящие соединения (иногда нужен «белый» IP).
    Затем повторите: sudo $0 ssl"
  fi
  ok "Сертификат получен"
  install_nginx
}

configure_firewall() {
  [[ "$CONFIGURE_UFW" == true ]] || return 0
  step "Файрвол ufw"
  ufw allow "$SSH_PORT/tcp" comment 'SSH' >/dev/null
  ufw allow 80/tcp comment 'HTTP' >/dev/null
  ufw allow 443/tcp comment 'HTTPS' >/dev/null
  ufw --force enable >/dev/null
  ok "Открыты только порты $SSH_PORT (SSH), 80 и 443"
}

configure_security_updates() {
  [[ "$AUTO_SECURITY_UPDATES" == true ]] || return 0
  cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
  ok "Автоматические обновления безопасности Debian включены"
}

install_cron_and_command() {
  step "Ежедневные бэкапы и команда «$APP_NAME»"
  cat > "/etc/cron.d/$APP_NAME-backup" <<EOF
# Сгенерировано deploy.sh — ежедневный бэкап базы «Опоры»
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
0 $BACKUP_HOUR * * * root DEPLOY_CONF='$CONF_FILE' '$SCRIPT_PATH' backup daily >> /var/log/$APP_NAME-backup.log 2>&1
EOF
  chmod 644 "/etc/cron.d/$APP_NAME-backup"
  ln -sfn "$SCRIPT_PATH" "/usr/local/bin/$APP_NAME"
  ok "Бэкап каждый день в $BACKUP_HOUR:00 → $BACKUP_DIR"
  ok "Команда: sudo $APP_NAME <команда> (не перемещайте папку $SCRIPT_DIR)"
}

# ─── Бэкапы ──────────────────────────────────────────────────────────────────
backup_db() { # backup_db <метка>
  local label="${1:-manual}"
  if [[ ! -f "$DB_FILE" ]]; then
    info "Базы ещё нет — бэкап не нужен"
    LAST_BACKUP=""
    return 0
  fi
  local dest
  dest="$BACKUP_DIR/production-$(date +%Y-%m-%d_%H%M%S)-$label.sqlite3"
  # От имени приложения: sqlite не должен создать служебные файлы БД с владельцем root
  as_app "sqlite3 '$DB_FILE' \".backup '$dest'\"
          [ \"\$(sqlite3 '$dest' 'PRAGMA integrity_check')\" = ok ]
          gzip -9 '$dest'
          find '$BACKUP_DIR' -name 'production-*.sqlite3.gz' -mtime +$BACKUP_KEEP_DAYS -delete"
  LAST_BACKUP="$dest.gz"
  ok "Бэкап: $LAST_BACKUP ($(du -h "$LAST_BACKUP" | cut -f1))"
}

# ─── Выкладка ────────────────────────────────────────────────────────────────
health_check() {
  for _ in $(seq 1 45); do
    if curl -fs -o /dev/null --max-time 3 "http://127.0.0.1:$PORT/up"; then
      return 0
    fi
    # systemd исчерпал попытки перезапуска — ждать дальше бессмысленно
    systemctl is-failed --quiet "$APP_NAME" && return 1
    sleep 2
  done
  return 1
}

# Перезапуск с обнулением счётчика неудач: иначе после падения новой версии
# systemd откажется запускать даже исправную («Start request repeated too quickly»)
restart_app() {
  systemctl reset-failed "$APP_NAME" 2>/dev/null || true
  systemctl restart "$APP_NAME"
}

switch_to() { # атомарно переключить current на релиз
  ln -sfn "$1" "$APP_DIR/.current.tmp"
  chown -h "$APP_USER:$APP_USER" "$APP_DIR/.current.tmp"
  mv -Tf "$APP_DIR/.current.tmp" "$CURRENT_LINK"
}

deploy_release() {
  [[ -f "$MASTER_KEY_PATH" ]] || die "Нет $MASTER_KEY_PATH — сначала выполните: sudo $0 install"
  local previous release revision ruby_version bundler_version started=$SECONDS
  previous="$(current_release)"
  release="$RELEASES_DIR/$(date +%Y%m%d%H%M%S)"

  step "Код: $REPO_URL ($BRANCH)"
  as_app "git clone --quiet --depth 1 --branch '$BRANCH' '$REPO_URL' '$release'"
  revision="$(as_app "git -C '$release' log -1 --format='%h %s'")"
  ok "$revision"

  as_app "cd '$release'
          rm -rf storage log tmp .git
          ln -s '$SHARED_DIR/storage' storage
          ln -s '$SHARED_DIR/log' log
          ln -s '$SHARED_DIR/tmp' tmp
          ln -sfn '$MASTER_KEY_PATH' config/master.key"
  printf '%s\n' "$revision" > "$release/REVISION"
  chown "$APP_USER:$APP_USER" "$release/REVISION"

  ruby_version="$(tr -d '[:space:]' < "$release/.ruby-version")"
  ruby_version="${ruby_version#ruby-}"
  ensure_ruby "$ruby_version"

  step "Гемы"
  bundler_version="$(awk '/^BUNDLED WITH/{getline; print $1}' "$release/Gemfile.lock")"
  as_app "cd '$release'
          gem list -i bundler -v '$bundler_version' >/dev/null || gem install bundler -v '$bundler_version' --no-document --silent
          bundle config set --local deployment true
          bundle config set --local without 'development test'
          bundle config set --local path '$SHARED_DIR/bundle'
          bundle install --jobs '$(nproc)' --quiet"
  ok "Установлены"

  step "Ассеты (Tailwind, пиксель-арт, шрифты)"
  local assets_log="$SHARED_DIR/log/assets-precompile.log"
  if ! as_app "cd '$release' && bin/rails assets:precompile" > "$assets_log" 2>&1; then
    tail -n 30 "$assets_log" >&2
    die "Сборка ассетов не удалась. Полный журнал: $assets_log"
  fi
  ok "Собраны"

  step "База данных"
  if [[ -f "$DB_FILE" ]]; then
    backup_db "before-deploy"
    as_app "cd '$release' && bin/rails db:prepare && bin/rails db:seed"
    ok "Миграции применены, контент обновлён"
  else
    # На новой базе db:prepare сам создаёт схему и загружает контент
    as_app "cd '$release' && bin/rails db:prepare"
    ok "База создана, контент загружен"
  fi

  step "Переключение на новую версию"
  local switched_at
  switched_at="$(date '+%Y-%m-%d %H:%M:%S')"
  switch_to "$release"
  if restart_app && health_check; then
    touch "$release/.healthy"
    ok "Сайт отвечает: http://127.0.0.1:$PORT/up"
  else
    warn "Новая версия не запустилась. Ошибки из журнала:"
    # Строки исключений Ruby выглядят как «…: сообщение (RuntimeError)»
    journalctl -u "$APP_NAME" --since "$switched_at" --no-pager -o cat 2>/dev/null \
      | grep -E '(Error|Exception)\)$' | grep -v 'bundler/vendor' | sort -u | tail -n 5 \
      | sed 's/^/      /' >&2 || true
    if [[ -n "$previous" && -d "$previous" ]]; then
      warn "Откатываюсь на $(basename "$previous")"
      switch_to "$previous"
      if restart_app && health_check; then
        warn "Предыдущая версия снова работает — сайт доступен"
      else
        warn "Предыдущая версия тоже не отвечает — проверьте: sudo $0 logs"
      fi
      [[ -n "${LAST_BACKUP:-}" ]] && warn "Если новая версия успела изменить схему БД: sudo $0 restore $LAST_BACKUP"
    fi
    rm -rf -- "$release"
    die "Выкладка не удалась, неудачная версия удалена. Подробнее: sudo $0 logs"
  fi

  cleanup_releases
  step "Готово за $(( (SECONDS - started) / 60 )) мин $(( (SECONDS - started) % 60 )) с"
  info "Версия: $revision"
  info "Сайт:   $( [[ "$USE_SSL" == true ]] && echo https || echo http )://$DOMAIN"
}

cleanup_releases() {
  local current dir removed=0 kept=0
  current="$(current_release)"
  while IFS= read -r dir; do
    [[ "$dir" == "$current" ]] && { kept=$((kept + 1)); continue; }
    if [[ -f "$dir/.healthy" && $kept -lt $KEEP_RELEASES ]]; then
      kept=$((kept + 1))
    else
      rm -rf -- "$dir"   # лишние старые и недоделанные/неудачные версии
      removed=$((removed + 1))
    fi
  done < <(find "$RELEASES_DIR" -mindepth 1 -maxdepth 1 -type d | sort -r)
  [[ $removed -gt 0 ]] && info "Удалено старых версий: $removed"
  return 0
}

# ─── Команды ─────────────────────────────────────────────────────────────────
cmd_install() {
  require_root
  check_conf_permissions
  printf '%sУстановка «Опоры»%s на %s → %s://%s\n' "$BOLD" "$RESET" "$(hostname)" \
    "$( [[ "$USE_SSL" == true ]] && echo https || echo http )" "$DOMAIN"
  install_packages
  setup_user_and_dirs
  install_master_key
  write_env_file
  install_ruby_toolchain
  install_service
  install_nginx
  configure_firewall
  configure_security_updates
  install_cron_and_command
  deploy_release
  obtain_certificate
  printf '\n%s✓ «Опора» установлена.%s\n' "$GREEN" "$RESET"
  info "Обновление:   sudo $APP_NAME deploy"
  info "Состояние:    sudo $APP_NAME status"
  info "Все команды:  sudo $APP_NAME help"
  [[ "$USE_SSL" == false ]] && warn "USE_SSL=false: без HTTPS браузеры не дадут шифровать дневник."
  return 0
}

cmd_deploy() {
  require_root
  check_conf_permissions
  [[ -d "$RELEASES_DIR" && -f "/etc/systemd/system/$APP_NAME.service" ]] \
    || die "«Опора» ещё не установлена. Выполните: sudo $0 install"
  install_ruby_toolchain
  deploy_release
}

cmd_config() {
  require_root
  step "Применяю deploy.conf"
  install_master_key
  write_env_file
  install_service
  install_nginx
  obtain_certificate
  configure_firewall
  install_cron_and_command
  restart_app
  health_check && ok "Перезапущено с новыми настройками" || die "Сайт не отвечает после перезапуска: sudo $0 logs"
}

cmd_rollback() {
  require_root
  local current previous
  current="$(current_release)"
  previous="$(healthy_releases | grep -vx "$current" | head -n 1 || true)"
  [[ -n "$previous" ]] || die "Нет предыдущей рабочей версии для отката"
  step "Откат: $(basename "$current") → $(basename "$previous")"
  info "Версия: $(cat "$previous/REVISION" 2>/dev/null || echo '?')"
  switch_to "$previous"
  restart_app
  health_check && ok "Готово" || die "Предыдущая версия не отвечает: sudo $0 logs"
  warn "Схема базы не откатывается. Если она менялась — восстановите бэкап до обновления:"
  ls -1t "$BACKUP_DIR"/*before-deploy*.gz 2>/dev/null | head -3 | sed 's/^/      /' >&2 || true
  # Откатанную версию убираем, чтобы следующий rollback не вернул её обратно
  rm -rf -- "$current"
}

cmd_backup() {
  require_root
  step "Бэкап базы данных"
  backup_db "${1:-manual}"
}

cmd_restore() {
  require_root
  local file="${1:-}"
  [[ -n "$file" && -f "$file" ]] || die "Укажите файл бэкапа: sudo $0 restore $BACKUP_DIR/production-….sqlite3.gz
    Доступные:
$(ls -1t "$BACKUP_DIR"/*.gz 2>/dev/null | head -10 | sed 's/^/      /')"
  step "Восстановление из $(basename "$file")"
  local tmp="$SHARED_DIR/storage/.restore.sqlite3"
  if [[ "$file" == *.gz ]]; then gunzip -c "$file" > "$tmp"; else cp "$file" "$tmp"; fi
  [[ "$(sqlite3 "$tmp" 'PRAGMA integrity_check')" == ok ]] || { rm -f "$tmp"; die "Файл бэкапа повреждён"; }
  read -r -p "    Текущая база будет заменена (её копия сохранится). Продолжить? [y/N] " answer
  [[ "$answer" =~ ^[yYдД]$ ]] || { rm -f "$tmp"; die "Отменено"; }
  backup_db "before-restore"
  systemctl stop "$APP_NAME"
  rm -f "$DB_FILE-wal" "$DB_FILE-shm"
  mv -f "$tmp" "$DB_FILE"
  chown "$APP_USER:$APP_USER" "$DB_FILE"
  chmod 640 "$DB_FILE"
  systemctl reset-failed "$APP_NAME" 2>/dev/null || true
  systemctl start "$APP_NAME"
  health_check && ok "База восстановлена, сайт работает" || die "Сайт не отвечает: sudo $0 logs"
}

cmd_status() {
  local current
  current="$(current_release)"
  printf '%s«Опора» на %s%s\n' "$BOLD" "$(hostname)" "$RESET"
  printf '  Сервис:      %s\n' "$(systemctl is-active "$APP_NAME" 2>/dev/null || true)"
  if curl -fsS -o /dev/null --max-time 3 "http://127.0.0.1:$PORT/up" 2>/dev/null; then
    printf '  Здоровье:    %sотвечает%s\n' "$GREEN" "$RESET"
  else
    printf '  Здоровье:    %sне отвечает%s\n' "$RED" "$RESET"
  fi
  printf '  Версия:      %s\n' "$( [[ -n "$current" ]] && cat "$current/REVISION" 2>/dev/null || echo 'не установлена')"
  printf '  Рабочих версий: %s (храним %s)\n' "$(healthy_releases | wc -l)" "$KEEP_RELEASES"
  [[ -f "$DB_FILE" ]] && printf '  База:        %s\n' "$(du -h "$DB_FILE" | cut -f1)"
  printf '  Последний бэкап: %s\n' "$(ls -1t "$BACKUP_DIR"/*.gz 2>/dev/null | head -1 || echo нет)"
  if [[ -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]]; then
    printf '  Сертификат:  до %s\n' "$(openssl x509 -enddate -noout -in "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" | cut -d= -f2)"
  fi
  printf '  Диск:        свободно %s\n' "$(df -h "$APP_DIR" 2>/dev/null | awk 'NR==2{print $4}')"
  printf '  Память:      %s\n' "$(systemctl show "$APP_NAME" -p MemoryCurrent --value 2>/dev/null | awk '{ if ($1 ~ /^[0-9]+$/) printf "%.0f МБ", $1/1048576; else print "—" }')"
}

cmd_logs() { journalctl -u "$APP_NAME" -n 100 -f; }

cmd_console() {
  require_root
  as_app "cd '$CURRENT_LINK' && bin/rails console"
}

cmd_deploy_key() {
  require_root
  id -u "$APP_USER" >/dev/null 2>&1 || setup_user_and_dirs
  as_app "mkdir -p ~/.ssh && chmod 700 ~/.ssh
          [ -f ~/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N '' -C '$APP_NAME@$(hostname)' -f ~/.ssh/id_ed25519
          ssh-keyscan -t ed25519 github.com >> ~/.ssh/known_hosts 2>/dev/null
          sort -u -o ~/.ssh/known_hosts ~/.ssh/known_hosts"
  step "Публичный ключ для приватного репозитория"
  info "Добавьте его в GitHub → репозиторий → Settings → Deploy keys (только чтение):"
  printf '\n%s\n\n' "$(cat "$APP_HOME/.ssh/id_ed25519.pub")"
  info "И укажите в deploy.conf SSH-адрес: REPO_URL=\"git@github.com:<владелец>/<репозиторий>.git\""
}

cmd_check() {
  printf '%sНастройки из %s%s\n' "$BOLD" "$CONF_FILE" "$RESET"
  printf '  Репозиторий: %s (%s)\n' "$REPO_URL" "$BRANCH"
  printf '  Сайт:        %s://%s %s\n' "$( [[ "$USE_SSL" == true ]] && echo https || echo http )" "$DOMAIN" "${EXTRA_DOMAINS:+(+ $EXTRA_DOMAINS)}"
  printf '  Каталог:     %s, пользователь %s, порт 127.0.0.1:%s\n' "$APP_DIR" "$APP_USER" "$PORT"
  printf '  Puma:        %s процесса × %s потока\n' "$WEB_CONCURRENCY" "$RAILS_MAX_THREADS"
  printf '  Сборка Ruby: %s\n' "$RUBY_BUILD_TMPDIR"
  printf '  Бэкапы:      %s, ежедневно в %s:00, храним %s дней\n' "$BACKUP_DIR" "$BACKUP_HOUR" "$BACKUP_KEEP_DAYS"
  if [[ -n "$RAILS_MASTER_KEY" || ( -n "$MASTER_KEY_FILE" && -f "$MASTER_KEY_FILE" ) || -f "$MASTER_KEY_PATH" ]]; then
    printf '  master.key:  %sнайден%s\n' "$GREEN" "$RESET"
  else
    printf '  master.key:  %sне найден%s — см. MASTER_KEY_FILE в deploy.conf\n' "$RED" "$RESET"
  fi
  if git ls-remote --exit-code --heads "$REPO_URL" "$BRANCH" >/dev/null 2>&1; then
    printf '  Git:         %sветка %s доступна%s\n' "$GREEN" "$BRANCH" "$RESET"
  else
    printf '  Git:         %sветка недоступна%s (приватный репозиторий? sudo %s deploy-key)\n' "$YELLOW" "$RESET" "$0"
  fi
}

cmd_help() {
  cat <<EOF
${BOLD}Опора — развёртывание на Debian${RESET}

  sudo $0 install          первая установка: пакеты, Ruby, Nginx, HTTPS, сервис, бэкапы, файрвол
  sudo $0 [deploy]         выложить свежую версию из git (с бэкапом, проверкой и автооткатом)
  sudo $0 rollback         вернуть предыдущую версию кода
  sudo $0 status           состояние: сервис, версия, бэкапы, сертификат, диск
  sudo $0 logs             журнал приложения в реальном времени
  sudo $0 backup           бэкап базы прямо сейчас
  sudo $0 restore <файл>   восстановить базу из бэкапа
  sudo $0 config           применить изменения deploy.conf без выкладки кода
  sudo $0 ssl              получить HTTPS-сертификат (если не получился при установке)
  sudo $0 console          консоль Rails
  sudo $0 deploy-key       SSH-ключ для приватного репозитория
       $0 check            проверить deploy.conf

Настройки: $CONF_FILE
EOF
}

# ─── Точка входа ─────────────────────────────────────────────────────────────
main() {
  COMMAND="${1:-deploy}"
  shift || true
  case "$COMMAND" in
    help|-h|--help) cmd_help; return ;;
  esac
  load_config
  case "$COMMAND" in
    install)    cmd_install ;;
    deploy)     cmd_deploy ;;
    rollback)   cmd_rollback ;;
    status)     cmd_status ;;
    logs)       cmd_logs ;;
    backup)     cmd_backup "$@" ;;
    restore)    cmd_restore "$@" ;;
    config)     cmd_config ;;
    ssl)        require_root; obtain_certificate ;;
    console)    cmd_console ;;
    deploy-key) cmd_deploy_key ;;
    check)      cmd_check ;;
    *)          cmd_help; die "Неизвестная команда: $COMMAND" ;;
  esac
}

main "$@"
