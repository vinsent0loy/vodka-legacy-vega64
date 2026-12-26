#!/usr/bin/env bash
set -euo pipefail

VODKA_DIR="/mnt/data/Vodka-Legacy"
LOCK_FILE="/tmp/gta6-prepare-shaders.lock"

notify_send_sticky() {
    local id="${1:-0}"
    local icon="$2"
    local title="$3"
    local body="$4"
    local pct="${5:-}"
    if ! command -v notify-send >/dev/null 2>&1; then
        echo "0"
        return 0
    fi
    local args=(-a "GTA VI Prepare" -u critical -i "$icon" -p)
    if [ "$id" -gt 0 ] 2>/dev/null; then
        args+=(-r "$id")
    fi
    if [ -n "$pct" ]; then
        args+=(-h "int:value:${pct}")
    fi
    notify-send "${args[@]}" "$title" "$body" 2>/dev/null || echo "$id"
}

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    notify_send_sticky 0 "dialog-warning" "GTA VI — Прогрев шейдеров" "Прогрев шейдеров уже выполняется." >/dev/null
    exit 1
fi

if ps -eo comm | grep -qx "vodka.exe"; then
    notify_send_sticky 0 "dialog-warning" "GTA VI — Прогрев шейдеров" "Сначала закрой запущенную GTA VI (vodka.exe)." >/dev/null
    exit 1
fi

start_ts=$(date +%s)
notif_id=$(notify_send_sticky 0 "view-refresh" "GTA VI — Прогрев шейдеров (0%)" "Прогрев запущен. Сканирование файлов..." "0")
notif_id="${notif_id:-0}"

rm -f "$VODKA_DIR/logs/prepare.log"

last_bucket=0
summary_line=""

set +e
while IFS= read -r line; do
    if [[ "$line" =~ PROGRESS[[:space:]]+([0-9]+)/([0-9]+) ]]; then
        done_cnt="${BASH_REMATCH[1]}"
        total_cnt="${BASH_REMATCH[2]}"
        if [ "$total_cnt" -gt 0 ]; then
            pct=$(( done_cnt * 100 / total_cnt ))
            bucket=$(( (pct / 5) * 5 ))
            if [ "$bucket" -ge 5 ] && [ "$bucket" -lt 100 ] && [ "$bucket" -gt "$last_bucket" ]; then
                last_bucket="$bucket"
                notif_id=$(notify_send_sticky "$notif_id" "view-refresh" \
                    "GTA VI — Прогрев шейдеров (${pct}%)" \
                    "Обработано ${done_cnt} из ${total_cnt} шейдеров..." \
                    "$pct")
            fi
        fi
    elif [[ "$line" == prepared* ]]; then
        summary_line="$line"
    fi
done < <("$VODKA_DIR/play-vodka.sh" prepare 2>&1)
rc=$?
set -e

if [ -z "$summary_line" ] && [ -f "$VODKA_DIR/logs/prepare.log" ]; then
    summary_line=$(grep -a '^prepared ' "$VODKA_DIR/logs/prepare.log" | tail -n 1 || true)
fi

elapsed=$(( $(date +%s) - start_ts ))
mins=$(( elapsed / 60 ))
secs=$(( elapsed % 60 ))

if [ -n "$summary_line" ]; then
    msg="Прогрев завершён за ${mins}м ${secs}с. Можно запускать игру! (${summary_line})"
    notify_send_sticky 0 "dialog-ok" "GTA VI — Прогрев шейдеров (100%)" "$msg" "100" >/dev/null
    exit 0
else
    msg="Прогрев завершился с ошибкой (код ${rc}). Смотри logs/prepare.log"
    notify_send_sticky 0 "dialog-error" "GTA VI — Прогрев шейдеров" "$msg" >/dev/null
    exit 1
fi
