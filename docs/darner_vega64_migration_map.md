# Карта переезда `Vodka Legacy → Darner Native` под AMD RX Vega 64

> [!NOTE]
> Аудит выполнен по исходникам [darner-ref](file:///mnt/data/Vodka-Legacy/src/darner-ref) (`v2026.12.25.01`, коммит `b71ed85`) и [vodka-092a-work](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work) (`v0.9.2-a`, база `fd6a184`).  
> Целевое железо: **AMD RX Vega 64 8 GiB HBM2** (GCN5, `Wave64`-only, `NoMesh`, `no_rt=true`, `ReBAR 8 GiB`, CachyOS Linux, `Mesa RADV 26.3.2`, `vkd3d-proton 3.2.0`).

---

## 1. Статус требований Darner на Vega 64

Проверка возможностей карты в [card.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/card.rs#L82-L115):

| Требование `darner-pc` | Статус на Vega 64 + RADV + vkd3d 3.2 | Комментарий |
|---|---|---|
| `Shader Model 6.6` | ✅ Есть | Поддерживается RADV + vkd3d-proton |
| `Resource Binding Tier 3` | ✅ Есть | 1M дескрипторов поддерживается |
| `Tiled Resources Tier 2` | ✅ Есть | Sparse/tiled ресурсы работают |
| `Enhanced Barriers` | ✅ Есть | Поддерживается в vkd3d-proton 3.2.0 |
| `Raytracing (DXR)` | ✅ **Не обязательно** | Darner уже поддерживает `no_rt` (`rays=0`, `shaders/replace/no_rays.hlsli`) |
| `Wave64` в трансляторе | ✅ **Частично есть** | [darner-pack/src/lib.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/crates/darner-pack/src/lib.rs#L188) умеет `--amd` (`lanes: 64`) |
| `Wave64` в ручных заменах | ⚠️ **Блокер (решаемый)** | В [shaders/replace/](file:///mnt/data/Vodka-Legacy/src/darner-ref/shaders/replace) и [indirect_cost.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/indirect_cost.rs#L145) захардкожен `[WaveSize(32)]` |
| `Mesh Shaders Tier 1` | ❌ **Главный блокер** | Аппаратно нет на GCN5; нужна эмуляция `mesh_emu` |

---

## 2. Точные точки врезки в `darner-pc`

### Блок A: Убрать `[WaveSize(32)]` для Wave64-only (GCN5)
1. **Транслятор `darner-pack`**:
   - В [darner-pack/src/main.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/crates/darner-pack/src/main.rs#L59) уже есть флаг `--amd` (`lanes: 64`), который прокидывает `emit::set_host_max_wave(64)`.
   - В [darner-pc/src/render/card.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/card.rs#L54-L63): `Radeon::of(0x1002, 0x687f)` сейчас попадёт в `Radeon::Later` — стоит завести явный вариант `Radeon::Gcn5` (или флаг `wave64_only`), чтобы `darner-pack` и `darner-pc` не требовали Wave32.
2. **Ручные HLSL-замены ([shaders/replace/](file:///mnt/data/Vodka-Legacy/src/darner-ref/shaders/replace))**:
   - Около 25–30 файлов содержат `[WaveSize(32)]` (иногда с `[numthreads(32, 1, 1)]`). На RDNA2/3 это работает, на Vega 64 (Wave64-only) RADV откажет в создании PSO.
   - Нужно убрать `[WaveSize(32)]` (или вынести отдельный `wave64`-вариант в [darner-pack/src/ours.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/crates/darner-pack/src/ours.rs#L1-L90)), проверив, где код полагается на `WaveGetLaneCount() == 32` (как уже решено в наших 105 подменах `Vodka-Legacy/shader-replace/`).
3. **Микро-бенч indirect**:
   - [indirect_cost.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/indirect_cost.rs#L145) хардкодит `[WaveSize(32)]` в тестовом compute-шейдере — заменить на дефолтный размер волны карты.

### Блок B: Перенос `mesh_emu` (Compute + Vertex вместо `ms_6_6`)
Архитектура `darner-pc` заметно чище Classic-эмулятора — мест, где фигурирует `Mesh`, всего **4**:

| Модуль Darner | Что делает сейчас | Что нужно для `NoMesh` |
|---|---|---|
| [card.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/card.rs#L107) | Блокирует запуск при `mesh < TIER_1` | Разрешить `mesh == 0` при включённом `mesh_emu` |
| [darner-pack/src/lib.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/crates/darner-pack/src/lib.rs#L243-L290) | Собирает `Stage::Mesh` в `ms_6_6` | Генерировать пару `CS + VS` (логика уже есть в `vodka-092a-work/crates/larp-shader`) |
| [pipelines.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/pipelines.rs#L949-L1191) | Создаёт PSO с `SUBOBJECT_TYPE_MS` | Создавать compute PSO (эмуляция меша) + обычный graphics PSO (`VS + PS`) |
| [recorder.rs](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/recorder.rs#L1094) и [L1311](file:///mnt/data/Vodka-Legacy/src/darner-ref/native/crates/darner-pc/src/render/recorder.rs#L1311) | `Work::Groups => DispatchMesh` и `Work::Indirect(kind=3) => ExecuteIndirect` | Прогонять через ring-buffer scratch + `Compute` + `DrawIndexedInstanced` / `ExecuteIndirect` (аналог [mesh_emu.rs](file:///mnt/data/Vodka-Legacy/src/vodka-092a-work/crates/larp-gpu/src/mesh_emu.rs)) |

---

## 3. Что ещё нужно замерить в живой игре перед решением о переезде

1. **Реальная цена проходов в Classic (`Vodka Legacy`)**:
   - Прогнать `LARP_CARD_TIMES=1 /mnt/data/Vodka-Legacy/play-vodka.sh --bench after`.
   - Посмотреть, сколько миллисекунд в кадре сейчас съедают `mesh emulation prepare/compute/compact/raster`, `BETWEEN` (накладные расходы Classic/FedHeap), `ambient` и `water`.
   - Если `BETWEEN` + `FedHeap` + CPU-оверхед Classic съедают >25–30% кадра — переезд на `darner-pc` даст ощутимый прирост FPS. Если 80%+ времени и так уходит в чистый GPU-рендер (`mesh_emu` + освещение + геометрия) — `darner-pc` даст меньше, чем кажется.
2. **Минимальный рабочий срез шейдеров**:
   - Из `8,765` mesh-шейдеров в архивах реальная игровая сессия вызывает лишь подмножество; то же касается `shader-replace/`.

---

## 4. Автоотслеживание апстрима

Создан скрипт [watch-upstream.sh](file:///mnt/data/Vodka-Legacy/watch-upstream.sh):
- Безопасно делает `git fetch` по `darner-ref`, `larpcity-ref`, `vlarperz3n-ref` (не трогая `vodka-092a-work`).
- Запоминает последний проверенный коммит и подсвечивает любые новые изменения по ключевым словам `mesh`, `mesh_emu`, `wave64`, `gcn`, `vega`, `radv`, `vulkan`, `no_rt`, `vram`, `barrier`, `ambient`.
- Запуск вручную: `/mnt/data/Vodka-Legacy/watch-upstream.sh` (или с `--no-fetch` для офлайн-просмотра).
