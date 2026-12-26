#!/usr/bin/env bash
set -euo pipefail

if pgrep -f 'vodka\.exe' >/dev/null 2>&1; then
    echo "Ошибка: игра (vodka.exe) сейчас запущена. Сначала закрой GTA VI."
    exit 1
fi

CUR_VER="$(tr -d '\r\n' < /mnt/data/Vodka-Legacy/VERSION.txt 2>/dev/null || echo "")"
if [[ "$CUR_VER" =~ 0\.9\.|[1-9]\.[0-9]+\. ]] && [ "${2:-}" != "--force" ]; then
    echo "Ошибка: установлена версия ${CUR_VER} (9-bit lighting tiles)."
    echo "Старые DXIL-шейдеры воды от v0.8.11 (8-bit) с ней несовместимы и сломают освещение."
    exit 1
fi

MODE="${1:-}"
case "$MODE" in
    1|1.0|1x)
        C_MODE="orig"
        L_MODE="1x"
        LABEL="1.0 (норма + фикс пересвета бассейна)"
        ;;
    1.5|1.5x)
        C_MODE="1.5x"
        L_MODE="1.5x"
        LABEL="1.5x (прозрачнее + фикс бассейна)"
        ;;
    2|2.0|2x)
        C_MODE="2x"
        L_MODE="2x"
        LABEL="2.0x (макс. прозрачность + фикс бассейна)"
        ;;
    orig|stock)
        C_MODE="orig"
        L_MODE="orig"
        LABEL="полный сток (без фикса бассейна)"
        ;;
    *)
        echo "Использование: $0 1 | 1.5 | 2 | orig"
        exit 1
        ;;
esac

C_DIR="/mnt/data/Vodka-Legacy/backups/water-clarity/$C_MODE"
L_DIR="/mnt/data/Vodka-Legacy/backups/water-local-fix/$L_MODE"

for f in "$C_DIR/base.dxil" "$C_DIR/heap.dxil" "$L_DIR/base.dxil" "$L_DIR/heap.dxil"; do
    if [ ! -f "$f" ]; then
        echo "Не найден файл: $f"
        exit 1
    fi
done

cp -f "$C_DIR/base.dxil" /mnt/data/Vodka-Legacy/shader-replace/926c46bab3b86bd6.compute.dxil
cp -f "$C_DIR/heap.dxil" /mnt/data/Vodka-Legacy/shader-replace/heap-2097152/926c46bab3b86bd6.compute.dxil
cp -f "$L_DIR/base.dxil" /mnt/data/Vodka-Legacy/shader-replace/6f225b641c5b0708.compute.dxil
cp -f "$L_DIR/heap.dxil" /mnt/data/Vodka-Legacy/shader-replace/heap-2097152/6f225b641c5b0708.compute.dxil

echo "Прозрачность воды установлена: $LABEL"
