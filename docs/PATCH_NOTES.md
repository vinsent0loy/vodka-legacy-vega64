# Пофайловая документация правок (`vodka-092a-vega64.patch`)

- **Базовый коммит:** `fd6a184` (`Vodka Legacy v0.9.2-a`)
- **Общий размер diff:** `38 files changed, 2405 insertions(+), 641 deletions(-)`
- **Безопасность синхронизации:** `0` добавленных `vkQueueWaitIdle` / `vkDeviceWaitIdle` / глобальных `ALL_COMMANDS` барьеров.

---

## 1. Эмуляция мешей (`NoMesh`), тени CSM и трафик HBM2

| Файл | Строк | Что изменено и зачем |
|---|---|---|
| `crates/larp-gpu/src/mesh_emu.rs` | `57 +-` | Увеличен ring-буфер (`RING=128`), включён `immediate_scope_allowed` для scoped UAV-барьеров вместо глобальных. |
| `crates/larp-gpu/src/draw.rs` | `661 +-` | Поддержка `csm_snapshot` с компенсацией CBV, интеграция `LARP_SKIP_SHADOW_MESH=throttle=4,3`, `LARP_RT_DROP_CLEAR` (opt-in), оптимизация пути отрисовки мешей. |
| `crates/larp-gpu/src/list.rs` | `243 +` | Снимок состояния CSM (`csm_snapshot`) для корректного пропуска/переиспользования каскадных теней без визуальных артефактов. |
| `crates/larp-gpu/src/barriers.rs` | `25 +-` | Точечная настройка барьеров для снижения лишних переходов состояний на RADV. |
| `crates/larp-shader/src/emit/lower.rs` | `117 +-` | `LARP_MESH_PRUNE_OUTPUTS=2` (`mesh_depth_packed_shader`) — отсечение неиспользуемых атрибутов (UV/нормалей) в depth/CSM меш-шейдерах (`-62%` трафика HBM2). |
| `crates/larp-shader/src/emit/mesh_emu.rs` | `76 +-` | Упакованный layout `slot.output` для depth-only меш-проходов. |
| `crates/larp-shader/src/emit/mod.rs` | `2 +-` | Экспорт/подключение pruned mesh-трансляции. |

---

## 2. Освещение (`no_rt=true`) и вода

| Файл | Строк | Что изменено и зачем |
|---|---|---|
| `crates/larp-gpu/src/ambient.rs` | `91 +-` | Исправлена ошибка компиляции HLSL-варианта `WORLD_BOUND + BOUND_SKY`, добавлены bounds-clamping (`camera_seen`) и NaN/Inf-защита, поддержка `LARP_AMBIENT_THROTTLE`. |
| `shaders/replace/water_transmission.hlsli` | `7 +-` | Настройка прозрачности/поглощения воды (`1.0×` в релизном профиле). |
| `shaders/replace/heap-2097152/water_transmission.hlsli` | `7 +-` | Синхронная правка для wide-heap (`2097152`) варианта водного шейдера. |

---

## 3. Память (`8 GiB HBM2`), дескрипторы, мипы и порты апстрима

| Файл | Строк | Что изменено и зачем |
|---|---|---|
| `crates/larp-gpu/src/descriptor.rs` | `29 +-` | Порт `larpcity #1379` (`89f406c`): `CopyDescriptors` читает диапазоны итератором без `Vec`-аллокаций на CPU каждый кадр. |
| `crates/larp-gpu/src/descriptor/host.rs` | `176 +` | Оптимизации кэширования и копирования дескрипторов на хосте. |
| `crates/larp-gpu/src/regions.rs` | `14 +` | Порт `larpcity #1437` (`1b3be7d`): `forget_freed` удаляет перекрытые освобождённые диапазоны памяти, чтобы они не отвечали за новые аллокации. |
| `crates/larp-gpu/src/heaps.rs` | `27 +-` | Кэширование параметров heap-ресурсов. |
| `crates/larp-gpu/src/host.rs` | `31 +-` | Поддержка оптимизированного цикла отправки/ожидания (`presentfast` / `joinwake`). |
| `crates/larp-gpu/src/host/fedscatter.rs` | `59 +-` | Группировка compute-scatter записей для снижения числа барьеров и dispatch'ей. |
| `crates/larp-gpu/src/mips.rs` | `270 +-` | Тюнинг бюджета и эластичного управления мипами под 8 ГБ VRAM. |
| `crates/larp-gpu/src/mips/maintenance.rs` | `23 +-` | Дедлайны и лимиты компактификации мипов без спайков frametime. |
| `crates/larp-gpu/src/rt.rs` | `178 +-` | Снижение накладных расходов и корректная работа пути `no_rt=true`. |
| `crates/larp-gpu/src/pipeline/host.rs` | `11 +-` | Поддержка pruned depth-only меш-пайплайнов. |
| `crates/larp-gpu/src/pipeline/manifest.rs` | `7 +` | Учёт новых флагов в ключе кэша пайплайнов (гарантия отсутствия подхвата старого `VkPipelineCache`). |
| `crates/larp-gpu/src/shader_cache.rs` | `8 +-` | Синхронизация ключа кэша шейдеров. |

---

## 4. CPU-потоки (`Vlarperz3n`) и запуск

| Файл | Строк | Что изменено и зачем |
|---|---|---|
| `apps/larp/src/main.rs` | `1 +` | Инициализация подсистем при старте. |
| `apps/larp/src/run.rs` | `5 +` | Проброс параметров запуска / прогрева. |
| `crates/larp-core/src/switch.rs` | `23 +-` | Поддержка новых переключателей окружения. |
| `crates/larp-game/src/hooks.rs` | `43 +` | Порты оптимизаций планирования задач (`title_jobs`). |
| `crates/larp-hle/src/lib.rs` | `1 +` | Подключение модулей HLE. |

---

## 5. Оверлей, меню `F10` и авто-локализация (`RU` / `EN`)

| Файл | Строк | Что изменено и зачем |
|---|---|---|
| `crates/larp-gpu/src/overlay/advisor.rs` | `44 +-` | Локализация подсказок VRAM-советника. |
| `crates/larp-hle/src/settings/menu/catalog.rs` | `445 +-` | Перевод каталога настроек меню `F10` (RU/EN). |
| `crates/larp-hle/src/settings/menu/controls.rs` | `161 +-` | Перевод контролов и подписей меню. |
| `crates/larp-hle/src/settings/menu/framegen.rs` | `83 +-` | Перевод секции генерации кадров. |
| `crates/larp-hle/src/settings/menu/view.rs` | `66 +-` | Отображение локализованных элементов меню. |
| `crates/larp-overlay/src/lib.rs` | `1 +` | Модуль авто-выбора языка (`LARP_LANG=ru\|en` → `LARP_GAME_LANGUAGE` → локаль ОС). |
| `crates/larp-overlay/src/perf/{draw,graph,layout}.rs` | `33 +-` | Кириллица и выравнивание perf-оверлея со шрифтом `NotoSans`. |
| `crates/larp-overlay/src/settings/{draw,layout}.rs` | `21 +-` | Кириллица и вёрстка окна настроек `F10`. |

---

## Как откатить любую часть
- Все правки собраны в одном патче `vodka-092a-vega64.patch` поверх `fd6a184`.
- Любую поведенческую оптимизацию можно выключить на лету через `profiles/gcn5-wave64-8g.env` без пересборки (`LARP_MESH_PRUNE_OUTPUTS=0`, `LARP_SKIP_SHADOW_MESH=0`, `LARP_AMBIENT_THROTTLE=0`, `LARP_LANG=en`).


---

## Release `v0.9.2-a-vega64-r2` Additions (Waves 1–4)

### Wave 1 — RT-absent CPU skip, SLRU mip protection, `by-hand` compute shaders (`space2`), barrier dedup
- `apps/larp/src/hooks/ray_scene.rs`, `apps/larp/src/hooks.rs`, `apps/larp/src/run.rs`, `crates/larp-gpu/src/rt.rs`, `crates/larp-gpu/src/lib.rs`:
  - Ported `LARP_RT_ABSENT_SCENE` (`COROQ_RT_ABSENT_SCENE`) from Coroq 1.5.1. Verifies exact retail BLAKE3 hash and 3 byte signatures before hooking `PREPARED` and `ASKED`. When `larp_gpu::raytracing_unused()` is true, puts the title's per-frame RT scene preparation into its menu-rest state (`−6–7 ms` CPU/frame, zero visual loss).
- `crates/larp-gpu/src/mips/kept_again.rs`, `crates/larp-gpu/src/mips.rs`:
  - Ported SLRU/2Q re-entry protection (`LARP_KEPT_AGAIN`, default ON for `<10 GiB` GPUs) from `vlarperz3n`.
- `crates/larp-gpu/src/pipeline/by_hand.rs`, `crates/larp-gpu/src/pipeline.rs`, `shaders/by-hand/*`:
  - Ported 10 Coroq hand-written compute shaders (opt-in `LARP_BY_HAND=1`, sub-switches `LARP_BY_HAND_SUN=0` / `LARP_BY_HAND_SORTS=0`). Excluded `34fb51b8a0312e82` and guarded with `!ambient` to keep non-RT `ambient.rs` intact.
  - Remapped all 155 promoted table SRV/UAV bindings from Coroq's `space4` to Vodka Legacy's `space2` (`PROMOTED_TABLE_SRV_SPACE`) and recompiled all 10 `.compute.dxil` cleanly with DXC `cs_6_6` (`10/10` pass `dxil-spirv` on `vkd3d-proton`).
- `crates/larp-gpu/src/barriers.rs`:
  - Removed duplicate compute-queue `Vec` allocation in `record_textures` (`record()` already sanitizes compute lists).

### Wave 2 — Lock-free `pieces` reads, `poolfull`, `cull_area` f64
- `crates/larp-gpu/src/pieces/apart.rs`, `crates/larp-gpu/src/pieces.rs`:
  - Ported place-striped read table (`LARP_PIECES_READ_APART`, default ON) removing global mutex contention on hot `system()`, `readable()`, and `readable_unwritten()` lookups.
- `apps/larp/src/poolfull.rs`, `apps/larp/src/hooks/cull_area.rs`, `crates/larp-game/src/cull_area.rs`, `crates/larp-game/src/hooks.rs`:
  - Ported safe empty return for full element-pool `int3` trap (`title+0xC32642`) and `f64` far-corner recomputation for nearby full-detail culling (`LARP_CULL_AREA`).

### Wave 3 & Wave 4 — `LASTING_CHANGED_PAGES` (AVX2) & `PC_TILES_AHEAD`
- `crates/larp-gpu/src/heapfeed/lasting.rs`, `crates/larp-gpu/src/heapfeed/lasting/doubts.rs`, `crates/larp-gpu/src/heapfeed.rs`:
  - Ported Coroq 1.5.1 `LARP_LASTING_CHANGED_PAGES` with thread-local `ACTIVE_HELD` integration in `heapfeed::take()` and `in_doubt` tracking in `cards_own()`. Cuts lasting `WriteBack` uploads from `~32+ MB/frame` down to `0.15–0.32 MB/frame` (`0.0 pages in doubt`).
  - Added runtime-dispatched 128-byte unrolled AVX2 `alike_avx2()` with scalar fallback for full `x86_64` portability.
- `crates/larp-gpu/src/heaps.rs`:
  - Added `LARP_PC_TILES_AHEAD` (`"larp-shared-heaps"` background worker) mirroring `request_growth` for `Kind::Shared` PC tile heaps when free room drops below `2 * MOST` (`32 MiB`) and `!low_ram()`.

### Profile & Wine Startup Fix
- `profiles/gcn5-wave64-8g.env`:
  - Added `DISABLE_LSFGVK=1` (prevents broken global `VK_LAYER_LSFGVK_frame_generation` errors during `vkCreateInstance`), `LARP_PIPELINE_WORKERS=4` (prevents `wine-cachyos 11.0` `ntdll/heap.c` critical-section startup deadlocks on cold pipeline caches), and `LARP_BY_HAND=1`.
