# Vodka Legacy v0.9.2-a — AMD GCN5 / RX Vega 64 (Wave64 / NoMesh / no_rt / 8 GiB) Edition

Оптимизированный форк/пакет патчей поверх **Vodka Legacy `v0.9.2-a`** (база коммит `fd6a184`) для запуска **GTA VI (`Series S` profile)** на **AMD Radeon RX Vega 56/64 (GCN5, Wave64-only, NoMesh, `no_rt=true`, 8 GiB HBM2)** под Linux (`Mesa RADV`, `vkd3d-proton 3.2+`).

> **Важно:** Архив не содержит игровых файлов, сейвов, ключей или декомпилированного кода игры.

## Что внутри

- `vodka-092a-vega64.patch` — полный diff (`38 files, +2405/-641`) от базового коммита `fd6a184`:
  - Порты оптимизаций `Vlarperz3n` (`title_jobs`, `presentfast`, `joinwake`, `LARP_AMBIENT_THROTTLE`).
  - Авто-локализация оверлея/меню `F10` (RU/EN + шрифты `NotoSans`).
  - `mesh_emu`: `RING=128`, `immediate_scope_allowed`, `LARP_MESH_PRUNE_OUTPUTS=2` (`mesh_depth_packed_shader` — `-62%` трафика HBM2 на depth/CSM), `csm_snapshot` + CBV-компенсация.
  - `ambient.rs`: исправление компиляции `WORLD_BOUND + BOUND_SKY`, bounds-clamping и NaN/Inf-защита.
  - Свежие порты из `larpcity`: `89f406c` (`descriptor.rs` — копирование дескрипторов без `Vec`-аллокаций) и `1b3be7d` (`regions.rs` — `forget_freed` для освобождённых диапазонов памяти).
- `profiles/gcn5-wave64-8g.env` — выверенный профиль переменных окружения для Vega 64 / 8 GiB (проверено: 0 мёртвых флагов).
- `shader-replace/` — 105 актуальных Wave64 / `no_rt` DXIL-подмен (`refused=0`, прозрачность воды `1.0×`).
- `scripts/` — `play-vodka.sh`, `parse-card-times.py` (разбор `LARP_CARD_TIMES=1`), `bench-compare.py`, `watch-upstream.sh`, `gta6-clear-caches.sh`, `gta6-prepare-shaders.sh`, `switch-water-clarity.sh`.
- `docs/` — технический аудит `VEGA64_RADV_VODKA_AUDIT.md` и карта переезда `darner_vega64_migration_map.md`.
- *(В portable-релизе)* `vodka.exe` — универсальный бинарник (`x86-64` + ThinLTO, **без** `-C target-cpu=znver3`, совместим с любым 64-битным CPU AMD/Intel).

## Как собрать из исходников (Source Fork)

```bash
git clone <vodka-legacy-repo> vodka-work
cd vodka-work
git checkout fd6a184
git apply /path/to/vodka-092a-vega64.patch

# Универсальная сборка (работает на любом x86-64 CPU):
CARGO_PROFILE_RELEASE_LTO=thin \
LARP_FFX_DIR=/path/to/ffx-sdk \
DXC=/usr/bin/dxc \
cargo xwin build --release --target x86_64-pc-windows-msvc --bin vodka
```

## Быстрый старт и профилирование

```bash
# Полный прогрев шейдеров и D3D12/RADV пайплайнов (рекомендуется после обновления):
./play-vodka.sh prepare --pipelines

# Запуск с замером GPU timestamps (без WaitIdle):
LARP_CARD_TIMES=1 ./play-vodka.sh --bench after

# Разбор топ-15 GPU-проходов из last.log:
./parse-card-times.py logs/last.log --top=15
```
