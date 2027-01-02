# Vodka Legacy v0.9.2-a — AMD GCN5 / RX Vega 64 Edition (`r4`)

> [!NOTE]
> **Актуальный релиз: [`v0.9.2-a-vega64-r4`](https://github.com/vinsent0loy/vodka-legacy-vega64/releases/tag/v0.9.2-a-vega64-r4).** Включает устранение глобальных WFI-барьеров (`LARP_MESH_PS_UAV_BATCH=1`, `imm_global=0`), `Stage 3 Execution Scheduler` (`carriers` в ~2× меньше), прямой AVX2 `compare_known` (`prep` в ~2× быстрее), `LARP_MOD_HOOK_QUIET_MS=2500` и мягкий `hwm` decay. Проверено на 43-минутной живой сессии (медиана `20.00 FPS` @ `5 498` draws, `evicted_held=0`, чистый выход, без визуальных артефактов). Перед обновлением рекомендуется делать бэкап `data/` (сейвов).

Оптимизированный пакет патчей, шейдерных подмен (`Wave64` / `no_rt` + совместимость с `Wave32`) и инструментов профилирования поверх **Vodka Legacy `v0.9.2-a`** (база `fd6a184`) для **AMD Radeon RX Vega 56 / 64 (GCN5 / Vega 10)** и совместимых старых 8 ГБ GPU без аппаратных Mesh Shaders и RT (`RX 5700 XT`, `GTX 1080 Ti / 16xx`).

> **Disclaimer:** Репозиторий и релизы **не содержат** игровых файлов, сейвов, ключей или декомпилированного кода игры. Для работы требуется собственная легально установленная копия (`Xbox Series X 1.0.2.1`, используется профиль `Series S`).

---

## Установка одной командой (вставил в консоль — и готово)

Скрипт сам сделает бэкап старого `vodka.exe` в `backups/` (сейвы `data/` и моды `mods/` **не трогает**), скачает актуальную портативную сборку (`x86-64`, подходит для AMD и Intel) и разложит файлы по местам.

**Linux (открой терминал в папке Vodka-Legacy):**
```bash
curl -fsSL https://raw.githubusercontent.com/vinsent0loy/vodka-legacy-vega64/main/install.sh | bash
```

**Windows (открой PowerShell в папке Vodka-Legacy):**
```powershell
irm https://raw.githubusercontent.com/vinsent0loy/vodka-legacy-vega64/main/install.ps1 | iex
```

---

## Что и для чего качать ([Releases `v0.9.2-a-vega64-r4`](https://github.com/vinsent0loy/vodka-legacy-vega64/releases/tag/v0.9.2-a-vega64-r4))

| Файл | Для кого и зачем нужен | Для каких видеокарт |
|---|---|---|
| **[`vodka-092a-vega64-r4-portable-2027-01-02.zip`](https://github.com/vinsent0loy/vodka-legacy-vega64/releases/download/v0.9.2-a-vega64-r4/vodka-092a-vega64-r4-portable-2027-01-02.zip)** (`~16 МБ`) | **Основной архив для игроков (готовая сборка).** Внутри портативный `vodka.exe` (работает на любом `x86-64` CPU AMD/Intel, без привязки к `znver3`), профиль `profiles/gcn5-wave64-8g.env`, патч и заметки релиза. Распаковать в папку Vodka. | **AMD RX Vega 56 / 64**, **RX 570 / 580 / 590 8 ГБ**, **RX 5700 XT**, **GTX 1060 / 1080 Ti / 16xx** и другие 8+ ГБ GPU без аппаратных RT / Mesh Shaders (совместим с Wave64 и Wave32). |
| **[`vodka-092a-vega64-r4-source-2027-01-02.zip`](https://github.com/vinsent0loy/vodka-legacy-vega64/releases/download/v0.9.2-a-vega64-r4/vodka-092a-vega64-r4-source-2027-01-02.zip)** (`~33 МБ`) | **Полные исходники для самостоятельной сборки.** Дерево `Vodka Legacy v0.9.2-a` со всеми патчами `r1–r3` — если хотите собрать `vodka.exe` с флагами под свой процессор (например, `-C target-cpu=znver3`). | Любые, поддерживаемые Vodka Legacy. |
| **[`vodka-092a-vega64.patch`](https://github.com/vinsent0loy/vodka-legacy-vega64/blob/main/vodka-092a-vega64.patch)** | **Чистый бинарный git-патч** поверх официального `Vodka Legacy v0.9.2-a` (`fd6a184`) — для мейнтейнеров и переноса правок в свой форк. | — |
| **[`profiles/gcn5-wave64-8g.env`](https://github.com/vinsent0loy/vodka-legacy-vega64/blob/main/profiles/gcn5-wave64-8g.env)** | **Готовый профиль окружения для Linux** (оптимальные флаги `LARP_*`, `LARP_MESH_ARENA_MB=160`, `LARP_CARRIERS=1`, `LARP_MOD_HOOK_QUIET_MS=2500`, `LARP_BY_HAND=0`). | AMD GCN5 / Polaris / 8 ГБ VRAM на Linux (Mesa RADV + vkd3d-proton). |

---

## Куда положить игру и как всё подцепить

Игра и Vodka хранятся в **двух отдельных папках** — смешивать файлы игры с `vodka.exe` **не нужно**:

```text
1) Папка игры (твоя копия Xbox Series X 1.0.2.1):
   Linux:   /mnt/data/GTA/Grand Theft Auto VI/game_scarlett_master.exe
   Windows: D:\Games\Grand Theft Auto VI\game_scarlett_master.exe

2) Папка Vodka (рабочая директория слоя):
   Linux:   /mnt/data/Vodka-Legacy/
   Windows: D:\Vodka-Legacy\
   ├── vodka.exe                     ← из архива релиза r3
   ├── profiles/gcn5-wave64-8g.env   ← из архива релиза r3
   ├── shader-replace/               ← из этого репозитория (105 Wave64/no_rt DXIL-подмен)
   ├── play-vodka.sh                 ← из папки scripts/ этого репозитория (для Linux)
   ├── data/                         ← создаётся сама (сейвы и settings.ini)
   ├── cache/                        ← создаётся сама (шейдеры и пайплайны)
   └── mods/                         ← опционально (ViceHook / Kerosene и др.)
```

### Вариант 1: Linux (Proton / Wine + Mesa RADV + vkd3d-proton)

1. Создай папку `Vodka-Legacy`, установи туда `vodka.exe` и `profiles/gcn5-wave64-8g.env` (через `install.sh` или вручную из `r3-portable.zip`), а также скопируй папки `shader-replace/` и `scripts/` из этого репозитория.
2. Скопируй скрипты из `scripts/` в корень `Vodka-Legacy` и сделай их исполняемыми:
   ```bash
   cp scripts/* .
   chmod +x play-vodka.sh parse-card-times.py bench-compare.py gta6-clear-caches.sh
   ```
3. Открой `play-vodka.sh` и поправь **5 строк в самом начале файла** под свои пути:
   ```bash
   VODKA_DIR="/путь/к/Vodka-Legacy"
   GAME_DIR_WIN='Z:\путь\к\Grand Theft Auto VI'
   GAME_EXE_WIN='Z:\путь\к\Grand Theft Auto VI\game_scarlett_master.exe'
   export PROTON_DIR="/путь/к/proton"        # например, proton-cachyos / Proton 10/11
   export WINEPREFIX="/путь/к/wine-prefix"   # префикс с vkd3d-proton 3.2.0+
   ```
   *(В Wine Linux-путь `/home/user/Games/...` записывается через диск `Z:` с обратными слешами: `'Z:\home\user\Games\...'`. Если нет кастомного RADV, поставь `USE_EXP_MESA=0` — скрипт возьмёт системную Mesa RADV.)*
4. Один раз прогрей шейдеры и пайплайны (~10–15 мин):
   ```bash
   ./play-vodka.sh prepare --pipelines
   ```
5. Запускай игру:
   ```bash
   ./play-vodka.sh
   ```

### Вариант 2: Windows (нативный DX12)

1. Распакуй `vodka.exe` из `vodka-092a-vega64-r4-portable-2027-01-02.zip` в папку `D:\Vodka-Legacy\`. При желании скопируй туда же `shader-replace/` из этого репозитория.
2. **Если пользуешься лаунчером (например, AmericasLauncher):** просто замени `vodka.exe` на бинарник из релиза `r3` и укажи в лаунчере путь к `game_scarlett_master.exe`.
3. **Если запускаешь напрямую из PowerShell / `.bat`** (в папке `D:\Vodka-Legacy\`):
   - Один раз прогрей шейдеры и пайплайны:
     ```powershell
     .\vodka.exe prepare --pipelines "D:\Games\Grand Theft Auto VI\game_scarlett_master.exe"
     ```
   - Запусти игру (профиль `Series S` под 8 ГБ VRAM):
     ```powershell
     $env:LARP_ALLOW_NO_RT="1"
     $env:LARP_WAVE64_GI="1"
     $env:LARP_NORT_SUBMERGED_INTERFACE="1"
     $env:LARP_MESH_ARENA_MB="160"
     $env:LARP_MESH_PRUNE_OUTPUTS="2"
     $env:LARP_MESH_HOIST_UAV_BARRIERS="1"
     $env:LARP_CARRIERS="1"
     $env:LARP_SKIP_SHADOW_MESH="throttle=4,3"
     $env:LARP_BY_HAND="0"
     .\vodka.exe run --execute --console series-s --card-budget 6200 --stream-budget 240 "D:\Games\Grand Theft Auto VI\game_scarlett_master.exe"
     ```
   *(Остальные флаги можно взять из [`profiles/gcn5-wave64-8g.env`](https://github.com/vinsent0loy/vodka-legacy-vega64/blob/main/profiles/gcn5-wave64-8g.env) и сохранить в свой `run-gta6.bat`.)*

---

## Системные требования

### Железо
- **GPU:** AMD Radeon RX Vega 56 / 64 (`GCN5 / gfx900`, `Wave64-only`, `8 GiB HBM2`) или другая GCN/Polaris/Vega карта с `8+ GiB VRAM` (без аппаратных Mesh Shaders и DXR).
  - Настоятельно рекомендуется **Resizable BAR (ReBAR / Above 4G Decoding)** в BIOS — заметно снижает фризы при стриминге текстур на 8 ГБ VRAM.
- **CPU:** Любой `x86-64` процессор (от 6 ядер / 12 потоков и выше; бинарник `vodka.exe` в `release-portable` собран **без** `-C target-cpu=znver3`, совместим с AMD и Intel).
- **RAM:** 16 ГБ минимум, **32 ГБ рекомендуется** (при 8 ГБ VRAM часть текстур/буферов уходит в GTT spill).
- **Диск:** SSD/NVMe (~2–4 ГБ свободного места под прогретые кеши `cache/shaders` и `cache/mesa`).

### Софт (Linux — основная целевая платформа)
- **Драйвер:** `Mesa RADV` `26.x+` (проверено на `Mesa 26.3.3`, ядро `linux-cachyos 7.4.0-6`, CachyOS / Arch Linux).
- **Слой DX12→Vulkan:** `vkd3d-proton` `3.2.0+` (с поддержкой `descriptor_heap` и smart GTT spill).
- **Wine / Proton:** `Proton 10/11` или `proton-cachyos` (`slr`).
- **Дополнительно для сборки из исходников:** `rustup` + `cargo-xwin`, `dxc` (DirectX Shader Compiler), `FFX SDK`.

### Windows
- Бинарник `vodka.exe` из `release-portable` является нативным Windows x86-64 приложением и может запускаться на Windows 10/11 с DX12, однако скрипты в `scripts/*.sh` и профиль `profiles/gcn5-wave64-8g.env` написаны под Linux (переменные `LARP_*` можно перенести в `.bat`/PowerShell).

---

## Замеры производительности (`r3`, RX Vega 64 / 8 GiB / 1080p / `no_rt=true`)

| Этап | FPS | Draws | CPU `prep` | `imm_global` / `carriers` |
|---|---:|---:|---:|---:|
| База (`r1`, до Волн 1–4) | `15.9–16.4` avg | `~5 500` | `8.5–9.8 ms` | `238–300` / `~180` |
| `v0.9.2-a-vega64-r4` (Волны 1–4) | `20.29` avg | `~5 500` | `6.58 ms` | `238–300` / `~175` |
| **`v0.9.2-a-vega64-r4` (43-мин сессия, `<=40 FPS`)** | **`20.00` med** (`27.6–28.5` улица / `22.1` средняя / `19.2` тяжёлый город `7.1k`) | `5 498` med | **`5.9 ms`** | **`0`** / **`~95` (`1.75×`)** |

---

## Что изменено относительно чистой базы `v0.9.2-a` (`fd6a184`)

- **Патч исходников (`vodka-092a-vega64.patch`, `124 files, +9642/-718`):**
  - **Волны 1–4 (`r2`, порты Coroq 1.5.1 + Vlarperz3n + собственные оптимизации):**
    - `LARP_RT_ABSENT_SCENE=1` (`apps/larp/src/hooks/ray_scene.rs`, Coroq 1.5.1): при `no_rt=true` переводит ежекадровую подготовку RT-сцены на CPU в штатный режим покоя (`−6–7 ms` CPU/кадр, 0 потерь картинки; `=0` отключает).
    - `LARP_LASTING_CHANGED_PAGES=1` (`crates/larp-gpu/src/heapfeed/lasting.rs`, Coroq 1.5.1 + runtime AVX2 `alike_avx2`): поблочное сравнение 4 КБ страниц `WriteBack`-анонсов (`8..64 MiB`) — режет upload CPU→GPU до **`0.15–0.32 МБ/кадр`** (`0.0 pages in doubt`; `=0` отключает).
    - `LARP_PIECES_READ_APART=1` (`crates/larp-gpu/src/pieces/apart.rs`, Vlarperz3n): place-striped таблица чтений убирает конкуренцию на глобальном мьютексе `pieces` (`=0` отключает).
    - `LARP_PC_TILES_AHEAD=1` (`crates/larp-gpu/src/heaps.rs`): фоновый поток `"larp-shared-heaps"` заранее досоздаёт `Kind::Shared` PC-тайлы при остатке `<32 MiB`, убирая синхронные `CreateHeap()` фризы на 8 ГБ VRAM (`=0` отключает).
    - `LARP_KEPT_AGAIN=1` (`crates/larp-gpu/src/mips/kept_again.rs`, Vlarperz3n): SLRU/2Q-защита повторно запрошенных мипов для карт `<10 GiB` (`=0` отключает).
    - `LARP_BY_HAND` (opt-in, по умолчанию `=0` на Wave64/NoMesh; `shaders/by-hand/` + `pipeline/by_hand.rs`): 10 ручных compute-шейдеров Coroq, перемапленных `space4 → space2` и пересобранных через DXC `cs_6_6` (`10/10` проходят `dxil-spirv`, строго без `34fb51b8a0312e82` и с защитой `!ambient`; включать `=1` имеет смысл на Wave32/RDNA/NVIDIA, на Wave64 может давать рябь на дальнем плане).
    - `LARP_MESH_PREP_BATCH=1` + `pow2` fast-path (`mesh_emu.rs`): батчинг indirect prep-диспатчей (`100%` попаданий, `mesh emulation prepare ~0.56–0.60 ms/frame`).
    - `poolfull.rs` + `cull_area.rs` (Vlarperz3n): безопасный возврат вместо `int3`-ловушки element pool и расчёт дальних углов зоны куллинга в `f64`.
    - `barriers.rs`: убрана двойная аллокация `Vec` в `record_textures` на compute-очереди.
  - **База `r1` (Vega 64 / GCN5 стек):**
    - Порты `Vlarperz3n`: `title_jobs`, `presentfast`, `joinwake`, `LARP_AMBIENT_THROTTLE`.
    - Авто-локализация оверлея и меню `F10` (`RU`/`EN`, встроенные шрифты `NotoSans`).
    - `mesh_emu`: `RING=128`, `immediate_scope_allowed`, `LARP_MESH_PRUNE_OUTPUTS=2` (`mesh_depth_packed_shader` — `-62%` трафика HBM2 на проходах глубины/CSM), `csm_snapshot` с CBV/promoted-SRV компенсацией `gCascadeShadows` (`e76f6d4` — перехват в `promoted_srv_gpu_with` для дальнего каскада 3).
    - `ambient.rs`: исправление компиляции `WORLD_BOUND + BOUND_SKY`, bounds-clamping и NaN/Inf-защита.
    - Порты фиксов из `larpcity`: `89f406c` (`descriptor.rs`) и `1b3be7d` (`regions.rs`).
- **`shader-replace/`:** 105 актуальных Wave64 / `no_rt` DXIL-подмен (`refused=0`, прозрачность воды `1.0×`).
- **`profiles/gcn5-wave64-8g.env`:** выверенный профиль окружения под Vega 64 / 8 GiB, включая **`DISABLE_LSFGVK=1` + `LARP_PIPELINE_WORKERS=4`** (устраняет стартовый дедлок кучи Wine `ntdll/heap.c` на холодном кеше) и `LARP_BY_HAND=0`.
- **`scripts/`:**
  - `play-vodka.sh` — основной скрипт запуска, бенчмарка и прогрева (`prepare --pipelines`).
  - `parse-card-times.py` — парсер `LARP_CARD_TIMES=1` (топ GPU-проходов в мс/% кадра + проверка здоровья лога).
  - `bench-compare.py` — сравнение CSV-прогонов FPS / 1% low.
  - `watch-upstream.sh` — отслеживание свежих коммитов в апстрим-репозиториях.
  - `gta6-clear-caches.sh`, `gta6-prepare-shaders.sh`, `switch-water-clarity.sh`.
- **`docs/`:** технические аудиты `VEGA64_RADV_VODKA_AUDIT.md` и `darner_vega64_migration_map.md`.

---

## Быстрые команды для диагностики и бенчмарков (Linux)

```bash
# Очистить старые кеши и пересобрать пайплайны (~10–15 мин):
./gta6-clear-caches.sh
./play-vodka.sh prepare --pipelines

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
- Вдохновение и отдельные порты оптимизаций: **Coroq (`v1.5.1`)**, **Vlarperz3n (`v0.3.1`)**, **larpcity**, **Darner**.

---

## Правовая информация и условия использования (Legal Notice)

- **Независимый некоммерческий проект:** данный репозиторий не связан с Take-Two Interactive Software, Inc. или Rockstar Games и не одобрен ими. Все упомянутые торговые марки принадлежат их правообладателям.
- **Отсутствие защищённого контента:** репозиторий и релизы содержат **исключительно** патчи исходного кода открытого слоя совместимости, конфигурационные профили, вспомогательные скрипты и технические заметки. Здесь **нет** игровых архивов, текстур, моделей, аудио, ключей, дампов памяти, декомпилированного кода игры или сохранений.
- **Только для собственной легальной копии (Interoperability / Single-Player):** инструменты предназначены исключительно для обеспечения совместимости и оптимизации производительности на пользовательском оборудовании (AMD GCN5 / Linux RADV) в **офлайн / одиночном режиме** при наличии собственной легально приобретённой копии игры (принцип совместимости ПО — *interoperability*, в т.ч. EU Software Directive 2009/24/EC Art. 6 / DMCA § 1201(f)).
- **Никакого обхода защиты и онлайна:** проект не содержит средств обхода DRM, античита или проверки владения и не предназначен для онлайн-сервисов.
- **Соблюдение соглашений правообладателя:** конечный пользователь самостоятельно отвечает за соблюдение действующих условий **Take-Two Interactive Terms of Service / EULA** ([take2games.com/legal](https://www.take2games.com/legal/)), включая запрет на распространение файлов игры, коммерческое использование модификаций и любое вмешательство в онлайн-режимы.

