# Рабочий технический аудит: Mesa RADV/ACO + Vodka Legacy под AMD RX Vega 64 (`GFX9 / Vega 10`)

- **Дата:** 2026-12-27
- **База Mesa (срез `main`):** `/mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/mesa/` и `gds/`
- **База Linux kernel (`v4.16` GFX9 NGG):** `/mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/linux-v4.16/gfx_v9_0.c`
- **База Vodka Legacy:** `/mnt/data/Vodka-Legacy/src/vodka-092a-work` (`v0.9.2-a`, база `fd6a184` + локальные патчи)
- **Железо:** AMD RX Vega 64 (`Vega 10 / GFX9`, `8 GiB HBM2`, `64 NCU`, `64 KiB LDS/NCU`, `4 SE / 4 VGT`, `Wave64-only`, `no_rt=true`, `ReBAR 8 GiB`)

---

## Блок 1: Аудит блокировок `GFX9` и возможностей современного ACO в Mesa

### 1.1. Точные точки отключения `use_ngg` / `use_ngg_culling` для `GFX9`
1. **[radv_physical_device.c:2865-2878](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/mesa/radv_physical_device.c#L2865-L2878)**:
   - `pdev->use_ngg` жёстко требует `pdev->info.gfx_level >= GFX10` (`L2866`). На `GFX9` всегда `false`.
   - `pdev->use_ngg_culling` зависит от `pdev->use_ngg` и `gfx_level == GFX10 || GFX10_3` (`L2870-L2874`).
   - `pdev->load_grid_size_from_user_sgpr` требует `gfx_level >= GFX10_3` (`L2881` — на `< GFX10.3` `PKT3_LOAD_SH_REG_INDEX` вешает compute queues!).
2. **[radv_physical_device.c:62,74,737](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/mesa/radv_physical_device.c#L62-L74)**:
   - Mesh shaders и `KHR_fragment_shader_barycentric` (`L737`) закрыты гейтом `gfx_level >= GFX10_3` (в кремнии Vega 10 нет `GS_FAST_LAUNCH=2`).
3. **[radv_shader_info.c:466,1229,1511,1646](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/mesa/radv_shader_info.c#L1229)**:
   - `assert(compiler_info->ac->gfx_level >= GFX10 || info->wave_size == 64);` (`L1229`) — жёсткий инвариант `Wave64-only` для `GFX9`.
   - `export_prim_id` на NGG VS закрыт гейтом `gfx_level >= GFX10_3` (`L466`).
   - Стадии `ES/GS` и `LS/HS` на `GFX9` уже работают как **merged shaders** (`L1276-L1277` в `radv_pipeline_graphics.c`, `L1646-L1655` в `radv_shader_info.c`).
4. **[radv_pipeline_graphics.c:997,1009-1014,1080](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/mesa/radv_pipeline_graphics.c#L997-L1080)**:
   - Все флаги `skip_ngg_cull_face`, `skip_all_ngg_culling` и `provoking_vertex` для NGG завязаны на `gfx_level >= GFX10` и `compiler_info->key.use_ngg`.

### 1.2. Аппаратные воркэраунды и ограничения `GFX9`
- **Ядро Linux `v4.16` ([gfx_v9_0.c:1029-1199](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/linux-v4.16/gfx_v9_0.c#L1029-L1199)):**
  - В отличие от `GFX10+` (где NGG-экспорт идёт из `LDS` в `PC` на чипе), на `GFX9` аппаратные кольцевые буферы (`NGG_PRIM` 64 КБ/SE, `NGG_POS` 256 КБ/SE, `NGG_CNTL` 256 Б/SE, `NGG_PARAM` 512 КБ/SE) выделяются в **`AMDGPU_GEM_DOMAIN_VRAM` (HBM2)**.
  - **Найденные баги в `gfx_v9_0_ngg_en`:** `PARAM_BUF_SIZE` пишется (`L1139`), а `WD_PARAM_BUF_BASE/BASE_HI` забыты; `mmGDS_VMID0_SIZE` обнуляется в конце (`L1194`).
  - **Железный конфликт:** переключение `Legacy VS ↔ NGG` (`ENABLE_NGG_PIPELINE` / `RESET_TO_LOWEST_VGT` в [gfx9.json:1105](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/mesa/gfx9.json#L1105)) под backpressure вызывает `GPU hang` (`ring gfx timeout`).
- **GDS в современном RADV ([radv_cmd_buffer.c:9105-9110](file:///mnt/data/Vodka-Legacy/refs/gfx9-ngg-study/gds/radv_cmd_buffer.c#L9105-L9110)):**
  - `GDS` общий на всю GPU между процессами → обязателен `AC_BARRIER_SYNC_VS` при выходе из IB, если `gds_needed == true`.
- **Оценка ACO под Vega 64 (`GFX9`):**
  - В отличие от старого LLVM, современный **ACO** эффективно держит `VGPR` (нативная поддержка `2x FP16` Rapid Packed Math на `GFX9` снижает давление на векторные регистры) и позволяет удержать `lds_size <= 32 КБ` на группу (2 активные группы × 32 КБ в 64 КБ LDS/NCU → occupancy `>= 2` волн Wave64 на NCU).
  - Однако **ACO не содержит кодогенерации для `GFX9 NGG` экспорта/примитивов** (вся ветка `ac_nir_lower_ngg.c` опирается на `GFX10+` `sendmsg(GS_ALLOC_REQ)` и on-chip `PC` экспорт, отсутствующие в `GFX9`).

---

## Блок 2: Безопасный «Белый список» NGG для Vega 64 (и предохранители)

Если собирать экспериментальный локальный RADV с тестовым путём `GFX9 NGG` (при восстановленном модуле ядра `amdgpu` с фиксом `WD_PARAM_BUF_BASE` и `mmGDS_VMID0_SIZE`), жёсткий фильтр в `radv_use_ngg_for_stage` обязан пропускать **исключительно**:

```c
static bool radv_gfx9_ngg_whitelist(const struct radv_graphics_pipeline *p,
                                    const struct radv_shader_stage *vs,
                                    const struct radv_shader_stage *ps)
{
    /* 1. Только чистая связка VS + PS (никаких GS, TCS, TES) */
    if (p->active_stages != (VK_SHADER_STAGE_VERTEX_BIT | VK_SHADER_STAGE_FRAGMENT_BIT))
        return false;

    /* 2. Только безопасные топологии (никаких strip-with-adjacency, patch, line, point) */
    if (p->ia_topology != V_008958_DI_PT_TRILIST &&
        p->ia_topology != V_008958_DI_PT_TRISTRIP)
        return false;

    /* 3. Жёсткий запрет на сломанные на GFX9 фичи */
    if (vs->info.outinfo.export_prim_id ||
        ps->info.ps.reads_prim_id ||
        vs->info.so.num_outputs > 0 ||
        vs->info.vs.needs_draw_id ||
        ps->info.ps.reads_barycentric_model)
        return false;

    /* 4. Потолок интерполяторов и LDS <= 32 KiB (occupancy >= 2 Wave64/NCU) */
    if (vs->info.outinfo.param_exports > 8)
        return false;
    if (vs->info.ngg_info.lds_size > 32768)
        return false;

    /* 5. Обязательный VGT_FLUSH / CS_PARTIAL_FLUSH при смене Legacy <-> NGG */
    return true;
}
```

> [!WARNING]
> **Критический предохранитель:** На `GFX9` переключение `Legacy ↔ NGG` без полного `VGT_FLUSH` вешает кольцо. Если в кадре десятки переключений между белым списком и обычными draw-вызовами (UI, декали, частицы), цена `VGT_FLUSH` + VRAM-колец `NGG_PRIM`/`NGG_POS` с высокой вероятностью перекроет выигрыш от отсечения. Поэтому **План Б (LDS Compute Compaction в `vodka-legacy`) является основным продакшен-кандидатом**.

---

## Блок 3: Аудит конвейера `vodka-legacy` и точки разгрузки HBM2 / VGT

### 3.1. Реальное состояние подсистем в `/mnt/data/Vodka-Legacy/src/vodka-092a-work`
1. **Буферизация и батчинг (`mesh_emu.rs`):**
   - `flush_batch` ([mesh_emu.rs:1455-1840](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs#L1455-L1840)): 4-фазный конвейер (`Phase 1 PREP` → `Phase 2 mesh CS` → `Phase 2.5 COMPACT / ORDERED_INDEX` → `Phase 3 unpack VS + PS`) с `RING=128` и `scoped_uav_barriers`.
   - `detile_gpu.rs` ([L63-L64](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/detile_gpu.rs#L63-L64)): 4-аренный scratch (`SCRATCH_ARENAS_MAX = 4`, `SCRATCH_ARENAS_TIGHT = 3` под давлением памяти).
   - `LARP_MESH_EMU_INDEXED` — отключён в профиле `gcn5-wave64-8g.env` (при включении `ORDERED_INDEX_SOURCE` [L2359-L2406](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs#L2359-L2406) добавляет `3× Load4` = 48 байт/треугольник при `position_guard` + `udiv32`).
   - `LARP_EMULATE_BARYCENTRICS` ([larp-shader/src/emit/bary_gs.rs](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-shader/src/emit/bary_gs.rs)): эмулирует барицентрики через Geometry Shader — **несовместимо с белым списком NGG** (`VS+PS` only).
   - **Контракты света (`ambient.rs` + `shader_replace.rs`):** `WORLD_BOUND + BOUND_SKY` + `wave64_gi_pairs=2` ([shader_replace.rs:609-667](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/shader_replace.rs#L609-L667)) + `no_ray64_pairs=8` — любые правки геометрии **не должны менять winding order, глубину (depth) или layout G-буфера**, иначе ломается `Ambient Resolve` (black ground / синие пересветы).

### 3.2. Разделение проходов на 2 категории

| Категория проходов | Подходит под белый список `GFX9 NGG`? | Рекомендуемый путь разгрузки HBM2 / VGT |
|---|---|---|
| **1. Чистая геометрия (CSM тени, Z-prepass, статические LOD без барицентриков)** | Формально проходит по `VS+PS` и `param_exports <= 1`, **но** `LARP_MESH_PRUNE_OUTPUTS=2` (`mesh_depth_packed_shader`) уже срезает мешлет с `3328 → 1280` байт (`-62%` HBM2) + `LARP_SKIP_SHADOW_MESH=throttle=4,3` | **План Б (приоритет):** оптимизировать `COMPACT_SOURCE` (`WavePrefixCountBits` + 1 барьер вместо 3 + `fast_idiv`) и слить `PREP_FAST` (`[numthreads(1,1,1)]`) в батчевый `PREP_BATCH` (`[numthreads(64,1,1)]`) |
| **2. G-буфер с атрибутами света/материалов (нормали, UV, тангенты, барицентрики)** | **Нет** — часто `param_exports > 8`, часть использует `bary_gs` (GS-стадия), высокий риск поломки контракта `Ambient Resolve` | **Строго План Б:** Compute-упаковка/дедупликация в LDS (`WavePrefixCountBits` / `ballot` + `mbcnt`), отсечение микротреугольников и `FP16`-упаковка не-позиционных атрибутов в `slot.output` до стадии `VGT` |

### 3.3. Найденные горячие точки для Плана Б в `mesh_emu.rs`
1. **[COMPACT_SOURCE (L2310-L2356)](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs#L2310-L2356):** заменить `3× GroupMemoryBarrierWithGroupSync()` + 32–128 конкурирующих `InterlockedOr` в LDS на `WavePrefixCountBits` / `WaveActiveCountBits` (1 барьер, 0 LDS-атомиков, `sh_wave_cnt[4]`).
2. **[PREP_FAST / PREP_COMPACT (L2184, L2242, L2270)](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs#L2242):** заменить десятки одиночных `Dispatch(1,1,1)` (98.4% простоя Wave64) на один батчевый `PREP_BATCH` (`[numthreads(64,1,1)]`).
3. **Деление `tri / max_primitives` ([L2317](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs#L2317), [L2388](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs#L2388)):** заменить на предвычисленный `fast_idiv` (multiply-shift с CPU).

---

## Блок 4: План тестового патча и протокол стресс-теста

### 4.1. Изолированный тестовый контур (без риска для системы)
- **Локальная сборка RADV (для R&D-проверки NGG/GDS):**
  1. Клонировать `mesa` в `/mnt/data/Vodka-Legacy/src/mesa-radv-exp` (не затирать `/usr/lib/libvulkan_radeon.so`!).
  2. Собрать только `radv` (`-Dvulkan-drivers=amd -Dgallium-drivers=`).
  3. Запускать строго через `VK_ICD_FILENAMES=/mnt/data/Vodka-Legacy/src/mesa-radv-exp/build/src/amd/vulkan/radeon_icd.x86_64.json RADV_DEBUG=hang`.
- **Локальный патч Плана Б в `vodka-092a-work`:**
  1. Сначала снять **базовый срез** на текущем прогретом билде:
     `LARP_CARD_TIMES=1 /mnt/data/Vodka-Legacy/play-vodka.sh --bench after`
     и разобрать через `/mnt/data/Vodka-Legacy/parse-card-times.py`.
  2. Накатывать правки Плана Б по одной (1: `COMPACT_SOURCE` Wave64 → 2: `PREP_BATCH` → 3: `fast_idiv`), каждый раз прогоняя `/usr/bin/dxc -T cs_6_6` + `cargo test` + повторный замер `LARP_CARD_TIMES=1`.

### 4.2. Жёсткие контрольные точки приёмки (Go / No-Go)
1. **Свет и тени:** `0` регрессий в `Ambient Resolve` (нет black ground, нет поломки `WORLD_BOUND + BOUND_SKY`, нет сломанного winding order на CSM-тенях и крыльце).
2. **Стабильность кольца:** `0` `ring gfx timeout` / `VK_ERROR_DEVICE_LOST` в `journalctl -k` за 15-минутный прогон (езда + вращение камеры + смена дня/ночи).
3. **Память (`8 GiB HBM2`):** отсутствие роста GTT-спилла и удержание `VRAM <= 7.5 GiB`.
4. **Тайминги (`LARP_CARD_TIMES=1`):** измеримое снижение суммы `mesh emulation prepare + compact + compute + raster + BETWEEN` в мс/кадр (и рост `1% low` в `bench-compare.py`). Если NGG на `GFX9` даёт `<= 0%` или хоть один `GPU Hang` — оставлять RADV стоковым и полностью фокусироваться на **Плане Б** внутри `vodka-legacy`.
