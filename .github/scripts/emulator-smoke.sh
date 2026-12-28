#!/usr/bin/env bash
# Дымовой тест на эмуляторе Android: ставит APK, запускает приложение,
# проходит первый экран согласия и проверяет, что приложение живо.
#
# Зачем: «ядро остановлено» и «getConfig timed out» на телефоне вскрывались
# только у владельца, через ручную установку и скриншоты, по циклу на версию.
# Здесь то же видно на каждом пуше, вместе с logcat и скриншотами в
# артефактах запуска.
#
# Падает на явных отказах: APK не ставится, процесс приложения умер, в logcat
# есть FATAL EXCEPTION / UnsatisfiedLinkError / MissingPluginException / ANR,
# профиль по ссылке не
# скачан, User-Agent не FlClash…, после команды START не поднялся туннель.
# Остальное собирает как доказательства для разбора.
#
# Запуск: bash .github/scripts/emulator-smoke.sh <каталог с APK>
set -u

DIST=${1:-dist}
OUT=smoke
PKG=com.vnxmatrix.client
mkdir -p "$OUT"
fail=0

summary() { printf '%s\n' "$*" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; echo "$*"; }

APK=$(ls "$DIST"/vnxMATRIX-android-x86_64*.apk 2>/dev/null | head -1)
if [ -z "$APK" ]; then
  echo "::error::В $DIST нет x86_64 APK — эмулятору нечего ставить."
  exit 1
fi
summary "## Стенд: эмулятор Android"
summary ""
summary "- APK: \`$(basename "$APK")\`"

if ! adb install -r -g "$APK" > "$OUT/install.txt" 2>&1; then
  cat "$OUT/install.txt"
  echo "::error::APK не установился на эмулятор."
  exit 1
fi
summary "- установка: ок"

# Эмулятор после загрузки ещё минуту-другую дозапускает систему: окно
# приложения пересоздаётся, а «Pixel Launcher isn't responding» закрывает
# экран, и стенд жмёт мимо (так упали два прогона подряд). Системные окна
# «не отвечает» прячем — падения самого приложения стенд и так ищет в
# logcat (FATAL EXCEPTION, ANR in …) — и ждём, пока главный экран
# Android встанет и система затихнет.
adb shell settings put global hide_error_dialogs 1 > /dev/null 2>&1 || true
for _ in $(seq 1 30); do
  adb shell dumpsys activity activities 2>/dev/null | grep -q 'ResumedActivity.*launcher' && break
  sleep 2
done
for _ in $(seq 1 30); do
  load=$(adb shell cat /proc/loadavg 2>/dev/null | cut -d' ' -f1)
  python3 -c "import sys; sys.exit(0 if float(sys.argv[1] or 99) < 4 else 1)" "${load:-99}" 2>/dev/null && break
  sleep 3
done
summary "- система затихла: нагрузка ${load:-?}"

adb logcat -c
# Журнал пишется всё время, а не только в конце: если эмулятор отключится,
# в артефакте останется, что было перед этим.
adb logcat -v time > "$OUT/logcat-live.txt" 2>&1 &
LOGCAT_PID=$!
adb shell am start -W -n "$PKG/com.follow.clashx.MainActivity" > "$OUT/start.txt" 2>&1
sleep 15
adb exec-out screencap -p > "$OUT/01-start.png" 2>/dev/null

# Flutter отдаёт подписи кнопок в content-desc, обычные виджеты — в text,
# поэтому ищем по обоим. Только кликабельные элементы и только полное
# совпадение подписи: иначе стенд жмёт в абзац «By tapping “I agree”…»
# вместо самой кнопки (так и было в первом прогоне).
tap_label() {
  local xy try
  for try in 1 2 3; do
    timeout 60 adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1 || return 1
    timeout 30 adb shell cat /sdcard/ui.xml > "$OUT/ui.xml" 2>/dev/null || return 1
    xy=$(python3 - "$OUT/ui.xml" "$1" <<'PY'
import re, sys
xml, pattern = open(sys.argv[1], encoding="utf-8", errors="replace").read(), sys.argv[2]
label = re.compile(rf"(?:{pattern})")
nodes = [dict(re.findall(r'([\w-]+)="([^"]*)"', n)) for n in re.findall(r"<node [^>]*>", xml)]
def center(attrs):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", attrs["bounds"]))
    return f"{(x1 + x2) // 2} {(y1 + y2) // 2}"
# Окно системы «… isn't responding» поверх приложения: сначала «Wait».
if re.search(r"isn(?:'|&apos;)t responding|не отвечает", xml):
    for attrs in nodes:
        if attrs.get("text", "").strip() in ("Wait", "Подождать"):
            print("ANR", center(attrs))
            sys.exit()
for attrs in nodes:
    if attrs.get("clickable") != "true" or attrs.get("enabled") == "false":
        continue
    names = [attrs.get("text", ""), attrs.get("content-desc", "")]
    if any(label.fullmatch(n.strip()) for n in names if n):
        print(center(attrs))
        break
PY
)
    case "$xy" in
      ANR*)
        # shellcheck disable=SC2086
        adb shell input tap ${xy#ANR }
        summary "- закрыто системное окно «не отвечает» (Wait)"
        sleep 3
        ;;
      "") return 1 ;;
      *)
        # shellcheck disable=SC2086
        adb shell input tap $xy
        return 0
        ;;
    esac
  done
  return 1
}

for attempt in 1 2 3; do
  if tap_label 'I agree|Agree|Accept|Согласен|Принять|Continue|Продолжить|OK'; then
    summary "- нажата кнопка первого экрана (попытка $attempt)"
    sleep 6
  fi
done

sleep 20
adb exec-out screencap -p > "$OUT/02-after.png" 2>/dev/null
# Тот же экран в тёмной теме: приложение по умолчанию следует системе.
dark_shot() {
  adb shell cmd uimode night yes > /dev/null 2>&1 || return 0
  sleep 3
  adb exec-out screencap -p > "$OUT/$1" 2>/dev/null
  adb shell cmd uimode night no > /dev/null 2>&1 || true
  sleep 2
}
dark_shot 02b-welcome-dark.png

# --- Ядро: профиль по ссылке, VPN, туннель ---------------------------------
# На телефоне ломалось именно это: профиль скачан, а ядро не стартует
# («Перезапустить ядро — Остановлено»). Профиль синтетический, с локального
# сервера, без наших узлов: стенд проверяет приложение, а не панель.
# Настоящая подписка (секрет SMOKE_SUB_URL) — если задана, стенд проверяет
# ещё и главное: трафик идёт через наш сервер. Она импортируется первой, чтобы
# стать текущим профилем; синтетический профиль после неё нужен только для
# проверки User-Agent. Каждый прогон занимает в подписке одно устройство (HWID).
# Адрес подписки нигде не печатается, а файлы стенда перед выгрузкой
# вычищаются от него (scrub ниже): репозиторий публичный.
REAL=${SMOKE_SUB_URL:-}
REAL_ENC=""
[ -n "$REAL" ] && REAL_ENC=$(python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$REAL")

scrub() {
  [ -n "$REAL" ] || return 0
  python3 - "$OUT" "$REAL" "$REAL_ENC" <<'PY'
import pathlib, sys
out, *secrets = sys.argv[1:]
token = secrets[0].rstrip("/").rsplit("/", 1)[-1]
needles = [s for s in secrets + [token] if len(s) >= 8]
for f in pathlib.Path(out).rglob("*"):
    if f.is_file() and f.suffix in {".txt", ".xml", ".log", ".json"}:
        text = f.read_text(errors="replace")
        for n in needles:
            text = text.replace(n, "***")
        f.write_text(text)
PY
}

# Внешний IP, как его видит интернет. toybox nc есть в образах Android 10+.
public_ip() {
  adb shell "printf 'GET / HTTP/1.0\r\nHost: api.ipify.org\r\n\r\n' | nc -w 10 api.ipify.org 80" 2>/dev/null \
    | tr -d '\r' | tail -1 | grep -oE '^[0-9]+(\.[0-9]+){3}$'
}
mask_ip() { printf '%s' "$1" | sed -E 's/^([0-9]+)\..*/\1.x.x.x/'; }

ip_before=""
if [ -n "$REAL" ]; then
  ip_before=$(public_ip)
  adb shell "am start -a android.intent.action.VIEW -d 'vnxmatrix://install-config?url=$REAL_ENC' $PKG" > /dev/null 2>&1
  # Скачивание идёт через панель; дать ему время.
  sleep 30
fi

PORT=8765
: > "$OUT/http.log"
python3 "$(dirname "$0")/smoke-profile-server.py" "$PORT" "$OUT/http.log" &
SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT
adb reverse tcp:$PORT tcp:$PORT > /dev/null
# Ссылку — только когда сервер уже слушает: 27.12 приложение постучалось
# через 15 мс после запуска сервера и получило отказ в соединении.
# Проверка — голое TCP-соединение без запроса, в журнал оно не попадает.
for _ in $(seq 1 20); do
  python3 -c "import socket,sys; socket.create_connection(('127.0.0.1', $PORT), 1)" 2>/dev/null && break
  sleep 0.5
done
send_link() {
  adb shell "am start -a android.intent.action.VIEW -d 'vnxmatrix://install-config?url=http%3A%2F%2F127.0.0.1%3A$PORT%2Fsub' $PKG" \
    >> "$OUT/link.txt" 2>&1
}
: > "$OUT/link.txt"
send_link
for _ in $(seq 1 15); do [ -s "$OUT/http.log" ] && break; sleep 2; done
# Не дошло — ещё одна попытка, как человек нажал бы ссылку снова.
if [ ! -s "$OUT/http.log" ]; then
  send_link
  for _ in $(seq 1 15); do [ -s "$OUT/http.log" ] && break; sleep 2; done
fi
summary ""
summary "### Ядро"
if [ -s "$OUT/http.log" ]; then
  # Имена заголовков без учёта регистра: Dart шлёт их строчными (user-agent).
  ua=$(python3 -c 'import json,sys; h={k.lower(): v for k, v in json.loads(open(sys.argv[1]).readline())["headers"].items()}; print(h.get("user-agent",""))' "$OUT/http.log")
  hdrs=$(python3 -c 'import json,sys; h=json.loads(open(sys.argv[1]).readline())["headers"]; print(", ".join(sorted(k.lower() for k in h if k.lower().startswith("x-"))))' "$OUT/http.log")
  summary "- профиль скачан, User-Agent: \`$ua\`"
  summary "- заголовки устройства: ${hdrs:-нет}"
  # Панель выбирает формат по началу User-Agent (правило ^flclash → MIHOMO).
  if ! printf '%s' "$ua" | grep -qi '^flclash'; then
    echo "::error::User-Agent не начинается с FlClash: панель отдаст base64 вместо YAML."
    fail=1
  fi
else
  echo "::error::Приложение не скачало профиль по ссылке install-config."
  summary "- профиль по ссылке не скачан"
  fail=1
fi
sleep 5
adb exec-out screencap -p > "$OUT/03-profile.png" 2>/dev/null
dark_shot 03b-profile-dark.png

# Разрешение на VPN выдаём сами: системный диалог на эмуляторе нажать некому.
adb shell appops set "$PKG" ACTIVATE_VPN allow
adb shell am start -n "$PKG/com.follow.clashx.QuickActionActivity" -a "$PKG.action.START" \
  > "$OUT/vpn-start.txt" 2>&1
tun=""
for _ in $(seq 1 30); do
  tun=$(adb shell ip -o link 2>/dev/null | grep -oE 'tun[0-9]+' | head -1)
  [ -n "$tun" ] && break
  sleep 2
done
adb shell ip addr > "$OUT/ip-addr.txt" 2>&1
adb shell dumpsys connectivity > "$OUT/connectivity.txt" 2>&1
sleep 3
adb exec-out screencap -p > "$OUT/04-vpn.png" 2>/dev/null
dark_shot 04b-vpn-dark.png
if [ -n "$tun" ]; then
  summary "- VPN включён, туннель \`$tun\` поднят: ядро стартовало"
else
  echo "::error::После команды START туннель не появился: ядро или VpnService не стартовали."
  summary "- туннель не поднялся за минуту"
  fail=1
fi
sleep 10

if [ -n "$REAL" ]; then
  ip_after=$(public_ip)
  adb exec-out screencap -p > "$OUT/05-real-vpn.png" 2>/dev/null
  if [ -z "$ip_before" ] && [ -z "$ip_after" ]; then
    echo "::warning::Не удалось узнать внешний IP (нет nc или нет сети): проверка трафика пропущена."
    summary "- проверка трафика через наш сервер пропущена: внешний IP недоступен"
  elif [ -n "$ip_after" ] && [ "$ip_after" != "$ip_before" ]; then
    summary "- **трафик идёт через наш сервер**: внешний IP сменился ($(mask_ip "$ip_before") → $(mask_ip "$ip_after"))"
  else
    echo "::error::С настоящей подпиской внешний IP не сменился: трафик не идёт через наш сервер (или подписка не загрузилась)."
    summary "- внешний IP не сменился после включения VPN ($(mask_ip "$ip_before") → $(mask_ip "${ip_after:-нет ответа}"))"
    fail=1
  fi
else
  summary "- настоящая подписка не задана (секрет SMOKE_SUB_URL): проверен только запуск ядра"
fi
# --- Настройки: шестерёнка на главной открывает наш экран ---------------
# Не валит прогон: снимки для глаз владельца, а промах стенда по кнопке
# (uiautomator иногда отдаёт пустой дамп) — не поломка приложения.
summary ""
summary "### Настройки"
if tap_label 'Settings|Настройки'; then
  sleep 3
  adb exec-out screencap -p > "$OUT/06-settings.png" 2>/dev/null
  dark_shot 06b-settings-dark.png
  adb shell input swipe 160 520 160 120 400 > /dev/null 2>&1
  sleep 1
  # Подпись строки — заголовок и описание через перевод строки.
  if tap_label '(For experienced users|Для опытных)[\s\S]*'; then
    sleep 2
    adb shell input swipe 160 520 160 120 400 > /dev/null 2>&1
    sleep 1
    adb exec-out screencap -p > "$OUT/06c-settings-more.png" 2>/dev/null
    summary "- настройки открыты, раздел «Для опытных» раскрыт"
  else
    echo "::warning::В настройках не нашлась строка «Для опытных»."
    summary "- настройки открыты, строка «Для опытных» не нашлась"
  fi
  adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
  sleep 2
else
  echo "::warning::Стенд не нашёл шестерёнку настроек на главной."
  summary "- шестерёнка настроек не нашлась"
fi

# --- Меню ключа: плюс на главной ------------------------------------------
summary ""
summary "### Меню ключа"
if tap_label 'Add a key|Добавить ключ'; then
  sleep 3
  adb exec-out screencap -p > "$OUT/07-add-key.png" 2>/dev/null
  dark_shot 07b-add-key-dark.png
  summary "- меню «Добавить ключ» открыто"
  adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
  sleep 2
else
  echo "::warning::Стенд не нашёл плюс «Добавить ключ» на главной."
  summary "- плюс «Добавить ключ» не нашёлся"
fi

# --- Подписка подробно: ссылка под серверами на карточке ------------------
# Только смотрим: ни QR-кода, ни копирования ссылки, ни правки — ссылка
# подписки не должна попасть ни в снимки, ни в дампы экрана.
summary ""
summary "### Подписка подробно"
# Без лишних свайпов: если страница короче экрана, свайп по ней — это
# «растяжение» края, которое Flutter рисует шейдером поверх всего экрана, и
# программная графика эмулятора на нём падала вместе с эмулятором (три
# сборки подряд). На телефоне это обычный эффект. Поэтому свайп — только
# если ссылки не видно, и короткий.
timeout 30 adb exec-out screencap -p > "$OUT/08a-home.png" 2>/dev/null
found=0
if tap_label 'Subscription details|О подписке'; then
  found=1
else
  adb shell input swipe 160 460 160 300 300 > /dev/null 2>&1
  sleep 2
  tap_label 'Subscription details|О подписке' && found=1
fi
if [ "$found" = 1 ]; then
  sleep 3
  adb exec-out screencap -p > "$OUT/08-subscription.png" 2>/dev/null
  dark_shot 08b-subscription-dark.png
  summary "- страница «О подписке» открыта"
  adb shell input keyevent KEYCODE_BACK > /dev/null 2>&1
  sleep 2
else
  echo "::warning::Стенд не нашёл «О подписке» на карточке подписки."
  summary "- «О подписке» на карточке не нашлась"
fi

# Эмулятор раннера иногда отключается посреди проверки («device offline»),
# и `adb logcat` тогда ждёт его вечно — задача висела до таймаута. Теперь
# стенд говорит об этом прямо и не ждёт.
if [ "$(timeout 10 adb get-state 2>/dev/null)" != device ]; then
  kill "$LOGCAT_PID" 2>/dev/null || true
  echo "::error::Эмулятор отключился посреди проверки (adb: device offline). Чаще всего это падение графики эмулятора; что было перед этим — в logcat-live.txt артефакта."
  summary ""
  summary "### Эмулятор отключился"
  summary "- adb потерял устройство; снимки и дамп экрана до этого — в артефакте"
  scrub
  # Последнее, что успело попасть в журнал: падения и нехватка памяти.
  last=$(grep -nE "FATAL EXCEPTION|Fatal signal|ANR in|lowmemorykiller|Out of memory|am_kill|beginning of crash" "$OUT/logcat-live.txt" | tail -15)
  summary '```'
  summary "${last:-(в журнале ни падений, ни нехватки памяти)}"
  summary '```'
  exit 1
fi
timeout 60 adb shell ps -A -o PID,NAME > "$OUT/ps.txt" 2>&1
timeout 60 adb shell dumpsys activity services "$PKG" > "$OUT/services.txt" 2>&1
timeout 120 adb logcat -d -v time > "$OUT/logcat.txt" 2>&1
kill "$LOGCAT_PID" 2>/dev/null || true
scrub

summary ""
summary "### Процессы приложения"
summary '```'
grep -i "$PKG" "$OUT/ps.txt" >> "${GITHUB_STEP_SUMMARY:-/dev/null}" || summary "(нет)"
grep -i "$PKG" "$OUT/ps.txt" || true
summary '```'

if ! grep -qi "$PKG" "$OUT/ps.txt"; then
  echo "::error::Процесс приложения не жив через минуту после запуска."
  fail=1
fi

crashes=$(grep -nE "FATAL EXCEPTION|UnsatisfiedLinkError|MissingPluginException|ANR in $PKG|Fatal signal" "$OUT/logcat.txt" | head -20)
if [ -n "$crashes" ]; then
  echo "::error::В logcat есть падения приложения."
  summary ""
  summary "### Падения"
  summary '```'
  summary "$crashes"
  summary '```'
  fail=1
fi

summary ""
summary "### Ядро и служба: последние строки logcat"
summary '```'
grep -iE "clash|mihomo|core|vpn|flutter" "$OUT/logcat.txt" | grep -i -E "$PKG|flutter|clash|mihomo" | tail -40 \
  >> "${GITHUB_STEP_SUMMARY:-/dev/null}" || true
summary '```'
summary ""
summary "Полный logcat, скриншоты и дамп экрана — в артефакте smoke-…"

scrub
exit $fail
