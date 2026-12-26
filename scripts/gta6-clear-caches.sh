#!/usr/bin/env bash
set -euo pipefail

VODKA_DIR="/mnt/data/Vodka-Legacy"
WINEPREFIX_DIR="/mnt/data/AmericasLauncher/LauncherData/runners/sources/xmem/local/prefix"

notify() {
    local title="$1"
    local body="$2"
    local icon="${3:-edit-clear-all}"
    local rid="${4:-0}"
    if ! command -v notify-send >/dev/null 2>&1; then
        echo "0"
        return 0
    fi
    if [ "$rid" -gt 0 ] 2>/dev/null; then
        notify-send -a "GTA VI Cache" -u critical -i "$icon" -p -r "$rid" "$title" "$body" 2>/dev/null || echo "$rid"
    else
        notify-send -a "GTA VI Cache" -u critical -i "$icon" -p "$title" "$body" 2>/dev/null || echo "0"
    fi
}

if ps -eo comm | grep -qx "vodka.exe"; then
    msg="Сначала закрой GTA VI (vodka.exe), потом чисти кэши."
    echo "$msg"
    notify "GTA VI — Очистка кэшей" "$msg" "dialog-warning" >/dev/null
    exit 1
fi

exec 8>"/tmp/gta6-prepare-shaders.lock"
if ! flock -n 8; then
    msg="Сейчас идёт прогрев шейдеров — дождись окончания, потом чисти кэши."
    echo "$msg"
    notify "GTA VI — Очистка кэшей" "$msg" "dialog-warning" >/dev/null
    exit 1
fi

exec 9>"/tmp/gta6-clear-caches.lock"
if ! flock -n 9; then
    msg="Очистка кэшей уже выполняется."
    echo "$msg"
    notify "GTA VI — Очистка кэшей" "$msg" "dialog-warning" >/dev/null
    exit 1
fi

notif_id=$(notify "GTA VI — Очистка кэшей" "Очистка кэшей игры и драйвера запущена..." "edit-clear-all")
notif_id="${notif_id:-0}"

before_kb=0
for p in "$VODKA_DIR/cache" "$VODKA_DIR/data/7952987A/temp" \
    "$HOME/.cache/mesa_shader_cache" "$HOME/.cache/mesa_shader_cache_db" "$HOME/.cache/mesa_shader_cache_sf" \
    "$HOME/.cache/radv_builtin_shaders" "$HOME/.cache/AMD" "$HOME/.cache/vulkan" "$HOME/.cache/vkd3d"*; do
    if [ -e "$p" ]; then
        kb=$(du -sk "$p" 2>/dev/null | awk '{print $1}' || true)
        before_kb=$(( before_kb + ${kb:-0} ))
    fi
done

rm -rf "$VODKA_DIR/cache/"* \
       "$VODKA_DIR/data/7952987A/temp/"* \
       "$HOME/.cache/mesa_shader_cache" \
       "$HOME/.cache/mesa_shader_cache_db" \
       "$HOME/.cache/mesa_shader_cache_sf" \
       "$HOME/.cache/radv_builtin_shaders" \
       "$HOME/.cache/AMD" \
       "$HOME/.cache/vulkan" \
       "$HOME/.cache/vkd3d"* 2>/dev/null || true

find "$VODKA_DIR" "$WINEPREFIX_DIR" -maxdepth 4 \
    \( -name "vkd3d-proton.cache*" -o -name "*.dxvk-cache" \) -delete 2>/dev/null || true

mkdir -p "$VODKA_DIR/cache/mesa"

freed_mb=$(( before_kb / 1024 ))
if [ "$before_kb" -le 16 ]; then
    msg="Кэшей нет — всё уже чисто. Сейвы и настройки не тронуты."
    echo "$msg"
    notify "GTA VI — Очистка кэшей" "$msg" "dialog-information" "$notif_id" >/dev/null
elif [ "$freed_mb" -eq 0 ]; then
    msg="Кэши очищены (освобождено ${before_kb} КБ). Сейвы и настройки не тронуты."
    echo "$msg"
    notify "GTA VI — Очистка кэшей" "$msg" "edit-clear-all" "$notif_id" >/dev/null
else
    msg="Все кэши игры и драйвера очищены (освобождено ~${freed_mb} МБ). Сейвы и настройки не тронуты."
    echo "$msg"
    notify "GTA VI — Очистка кэшей" "$msg" "edit-clear-all" "$notif_id" >/dev/null
fi
