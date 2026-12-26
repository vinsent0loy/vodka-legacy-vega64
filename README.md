# Vodka Legacy v0.9.2-a — AMD GCN5 / RX Vega 64 Edition

> [!WARNING]
> **Экспериментальная сборка (`Pre-release`).** Часть последних правок (`ambient.rs`, `descriptor.rs`, `regions.rs`, прозрачность воды `1.0×`) прошла проверку компиляцией и полным прогревом шейдеров/пайплайнов, но ещё проходит живое тестирование. Обязательно делайте бэкап папки `data/` (сейвов) и текущей установки перед обновлением.

Оптимизированный пакет патчей, шейдерных подмен (`Wave64` / `no_rt`) и инструментов профилирования поверх **Vodka Legacy `v0.9.2-a`** (база `fd6a184`) для **AMD Radeon RX Vega 56 / 64 (GCN5 / Vega 10)** и совместимых 8 ГБ GPU без аппаратных Mesh Shaders и RT.

> **Disclaimer:** Репозиторий и релизы **не содержат** игровых файлов, сейвов, ключей или декомпилированного кода игры. Для работы требуется собственная легально установленная копия (`Xbox Series X 1.0.2.1`, используется профиль `Series S`).

---

## Системные требования

### Железо
- **GPU:** AMD Radeon RX Vega 56 / 64 (`GCN5 / gfx900`, `Wave64-only`, `8 GiB HBM2`) или другая GCN/Polaris/Vega карта с `8+ GiB VRAM` (без аппаратных Mesh Shaders и DXR).
  - Настоятельно рекомендуется **Resizable BAR (ReBAR / Above 4G Decoding)** в BIOS — заметно снижает фризы при стриминге текстур на 8 ГБ VRAM.
- **CPU:** Любой `x86-64` процессор (от 6 ядер / 12 потоков и выше; бинарник `vodka.exe` в `release-portable` собран **без** `-C target-cpu=znver3`, совместим с AMD и Intel).
- **RAM:** 16 ГБ минимум, **32 ГБ рекомендуется** (при 8 ГБ VRAM часть текстур/буферов уходит в GTT spill).
- **Диск:** SSD/NVMe (~2–4 ГБ свободного места под прогретые кеши `cache/shaders` и `cache/mesa`).

### Софт (Linux — основная целевая платформа)
- **Драйвер:** `Mesa RADV` `26.x+` (проверено на `Mesa 26.3.2`, CachyOS / Arch Linux).
- **Слой DX12→Vulkan:** `vkd3d-proton` `3.2.0+` (с поддержкой `descriptor_heap` и smart GTT spill).
- **Wine / Proton:** `Proton 10/11` или `proton-cachyos` (`slr`).
- **Дополнительно для сборки из исходников:** `rustup` + `cargo-xwin`, `dxc` (DirectX Shader Compiler), `FFX SDK`.

### Windows
- Бинарник `vodka.exe` из `release-portable` является нативным Windows x86-64 приложением и может запускаться на Windows 10/11 с DX12, однако скрипты в `scripts/*.sh` и профиль `profiles/gcn5-wave64-8g.env` написаны под Linux (переменные `LARP_*` можно перенести в `.bat`/PowerShell).

---

## Что изменено относительно чистой базы `v0.9.2-a` (`fd6a184`)

- **Патч исходников (`vodka-092a-vega64.patch`, `38 files, +2405/-641`):**
  - Порты оптимизаций `Vlarperz3n`: `title_jobs`, `presentfast`, `joinwake`, `LARP_AMBIENT_THROTTLE`.
  - Авто-локализация оверлея и меню `F10` (`RU`/`EN`, встроенные шрифты `NotoSans`).
  - `mesh_emu`: `RING=128`, `immediate_scope_allowed`, `LARP_MESH_PRUNE_OUTPUTS=2` (`mesh_depth_packed_shader` — `-62%` трафика HBM2 на проходах глубины/CSM), `csm_snapshot` с CBV-компенсацией.
  - `ambient.rs`: исправление компиляции `WORLD_BOUND + BOUND_SKY`, bounds-clamping и NaN/Inf-защита.
  - Порты фиксов из `larpcity`: `89f406c` (`descriptor.rs` — копирование дескрипторов без `Vec`-аллокаций) и `1b3be7d` (`regions.rs` — очистка освобождённых адресных диапазонов `forget_freed`).
- **`shader-replace/`:** 105 актуальных Wave64 / `no_rt` DXIL-подмен (`refused=0`, прозрачность воды `1.0×`).
- **`profiles/gcn5-wave64-8g.env`:** выверенный профиль окружения под Vega 64 / 8 GiB (проверен на отсутствие мёртвых флагов).
- **`scripts/`:**
  - `play-vodka.sh` — основной скрипт запуска, бенчмарка и прогрева (`prepare --pipelines`).
  - `parse-card-times.py` — парсер `LARP_CARD_TIMES=1` (топ GPU-проходов в мс/% кадра + проверка здоровья лога).
  - `bench-compare.py` — сравнение CSV-прогонов FPS / 1% low.
  - `watch-upstream.sh` — отслеживание свежих коммитов в апстрим-репозиториях.
  - `gta6-clear-caches.sh`, `gta6-prepare-shaders.sh`, `switch-water-clarity.sh`.
- **`docs/`:** технические аудиты `VEGA64_RADV_VODKA_AUDIT.md` и `darner_vega64_migration_map.md`.

---

## Быстрая установка (Linux, `release-portable`)

1. Скачай `vodka-092a-vega64-release-portable-2026-12-27.zip` со страницы **Releases**.
2. Распакуй в папку твоей установки Vodka (сделай бэкап старых `vodka.exe`, `shader-replace/` и `data/` перед заменой!).
3. Скопируй содержимое `scripts/` в корень папки Vodka и сделай их исполняемыми:
   ```bash
   chmod +x play-vodka.sh parse-card-times.py bench-compare.py gta6-clear-caches.sh
   ```
4. Очисти старые кеши и выполни полный прогрев шейдеров и пайплайнов (~10–15 мин, один раз):
   ```bash
   ./gta6-clear-caches.sh
   ./play-vodka.sh prepare --pipelines
   ```
5. Запускай игру:
   ```bash
   # Обычный запуск:
   ./play-vodka.sh

   # Запуск с замером GPU-проходов (без WaitIdle) и бенчмарком:
   LARP_CARD_TIMES=1 ./play-vodka.sh --bench after

   # Разбор топ-15 самых тяжёлых GPU-проходов из лога:
   ./parse-card-times.py logs/last.log --top=15
   ```

---

## Сборка из исходников (`source-fork`)

```bash
git clone <vodka-legacy-upstream> vodka-work
cd vodka-work
git checkout fd6a184
git apply /path/to/vodka-092a-vega64.patch

# Универсальная сборка (под любой x86-64 CPU):
CARGO_PROFILE_RELEASE_LTO=thin \
LARP_FFX_DIR=/path/to/ffx-sdk \
DXC=/usr/bin/dxc \
cargo xwin build --release --target x86_64-pc-windows-msvc --bin vodka
```
*(Для максимальной скорости на собственном ПК можно добавить `CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_RUSTFLAGS="-C target-cpu=native"` — но такой бинарник нельзя распространять на другие CPU.)*

---

## Известные особенности и ограничения
- **Только для старых карт без Mesh Shaders и RT (AMD GCN5 / Vega 56 / Vega 64 / Polaris).** На RX 6000/7000 и RTX этот профиль ставить не нужно — он принудительно включает режимы `NoMesh` / `Wave64` / `no_rt`.
- **Пути в `scripts/*.sh`:** в примерах скриптов (`play-vodka.sh`, `gta6-clear-caches.sh`, `parse-card-times.py`) прописаны пути референсной установки (`/mnt/data/Vodka-Legacy` и `proton-cachyos`) — перед запуском на другом ПК поправь пути к своей папке игры и Proton (либо используй только `vodka.exe`, `shader-replace/` и `profiles/gcn5-wave64-8g.env` со своим лаунчером).
- **Ray Tracing отключён (`no_rt=true`)** — используется экранное/кэшированное освещение (`Ambient Resolve` + `Vega Wave64 GI`).
- **8 ГБ VRAM:** рекомендуется профиль `Series S`, `texture_detail = 2 levels down`, `FSR Quality`.
- В `data/7952987A/settings.ini` поля `lod_scale` и `grass_lod` должны быть числами (`0.25..4`) или `default` (значение `low` игнорируется с `WARN`).

## Кредиты и благодарности
- Базовый проект: **Vodka Legacy** (`v0.9.2-a`, `fd6a184`).
- Вдохновение и отдельные порты оптимизаций: **larpcity**, **Vlarperz3n**, **Darner**.

---

## Правовая информация и условия использования (Legal Notice)

- **Независимый некоммерческий проект:** данный репозиторий не связан с Take-Two Interactive Software, Inc. или Rockstar Games и не одобрен ими. Все упомянутые торговые марки принадлежат их правообладателям.
- **Отсутствие защищённого контента:** репозиторий и релизы содержат **исключительно** патчи исходного кода открытого слоя совместимости, конфигурационные профили, вспомогательные скрипты и технические заметки. Здесь **нет** игровых архивов, текстур, моделей, аудио, ключей, дампов памяти, декомпилированного кода игры или сохранений.
- **Только для собственной легальной копии (Interoperability / Single-Player):** инструменты предназначены исключительно для обеспечения совместимости и оптимизации производительности на пользовательском оборудовании (AMD GCN5 / Linux RADV) в **офлайн / одиночном режиме** при наличии собственной легально приобретённой копии игры (принцип совместимости ПО — *interoperability*, в т.ч. EU Software Directive 2009/24/EC Art. 6 / DMCA § 1201(f)).
- **Никакого обхода защиты и онлайна:** проект не содержит средств обхода DRM, античита или проверки владения и не предназначен для онлайн-сервисов.
- **Соблюдение соглашений правообладателя:** конечный пользователь самостоятельно отвечает за соблюдение действующих условий **Take-Two Interactive Terms of Service / EULA** ([take2games.com/legal](https://www.take2games.com/legal/)), включая запрет на распространение файлов игры, коммерческое использование модификаций и любое вмешательство в онлайн-режимы.

