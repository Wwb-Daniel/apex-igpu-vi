# Apex iGPU VI — Edición Gráficos Integrados (Ryzen 7 5700G / Vega 8, 2 GB VRAM, Sin FG)

**Apex iGPU VI** es una edición portable optimizada específicamente para **procesadores con gráficos integrados (APUs AMD como Ryzen 7 5700G / 5600G con Radeon Vega 8 y 2 GB VRAM UMA)**, construida sobre la base estable **`Old Wolf v0.2.9.1 Max FPS`** (la versión que arranca limpiamente en Vega 8 sin los crashes de `v0.3.x`).

> [!IMPORTANT]
> **No se incluyen archivos del juego.** Necesitas tu propia copia de la carpeta del juego (`game_scarlett_master.exe`).

---

## Qué soluciona específicamente para Ryzen 7 5700G / Vega 8

1. **Corrige la detección falsa de 8 GB de VRAM en APUs UMA:**
   - Fuerza presupuesto estricto **`VRAM_BUDGET_MB=1850`**, `VRAM_MARGIN_MB=192`, `CARD_ROOM_FOR_TARGETS_MB=256`, `EARLY_PIPELINES=0` (`-220 MB` VRAM), `MESH_SLOT_MB=16` (solo `128 MB`), `POOL_BLOCK_MB=8`, `TEXTURE_MAX=512`.
2. **Sin Frame Generation (100% FPS reales):**
   - `IGPU_FG` desactivado para no gastar VRAM ni ciclos de cómputo en los 8 CUs de la Vega 8.
3. **Motor estable `v0.2.9.1 Max FPS` (anti-crash AMD GCN/Vega):**
   - Mantiene `VIEWS_FAST_KEY=0`, `DESC_COPY_BATCH=0`, `COPY_DEST_FIX=1`, `CARD_STEPS_SRV=1`, `MESH_BATCH_SYNC=1` para evitar crashes de `amdxc64.dll`.
4. **Resolución y carga pensada para 512 Stream Processors:**
   - `1280x720` con `RenderScale=0.50` (`640x360` interno + CAS `0.80`), `15` grupos de skips seguros RT/Probes/Fog, `Sun Shadows OFF`, `LOD 0.05`, `Small Cull 3.5`, `Vehicle 1.5`, **Audio ON**.
5. **Tuning 8 núcleos / 16 hilos (Ryzen 7 5700G Zen 3):**
   - `THIN_THREADS=6`, `MAP_THREADS=1`, `LAND_THREADS=2`, `TITLE_HIGHEST=-1`, `PROCESS_PRIORITY=above_normal`, `RELAY=2`, `CARD_STEPS=2`.

---

## Instalación Rápida

1. Descarga **`Apex-iGPU-VI-v1.0.0-5700G-Portable.zip`** desde **[Releases](../../releases)**.
2. Descomprime en una carpeta normal (ej. `C:\Juegos\Apex-iGPU-VI`).
3. Haz doble clic en **`Jugar-Apex-iGPU-VI.cmd`** *(NO como Administrador)*.
4. La primera vez te pedirá seleccionar tu `game_scarlett_master.exe` (luego lo recuerda automáticamente).
   - *(Opcional: abre `Preparar-Shaders-Primera-Vez.cmd` una sola vez para precompilar shaders antes de jugar.)*

---

## Créditos y Licencias

Construido sobre el proyecto open-source **VIctory** (Marvisak), **Simo (`@Nharzallah`)** y **Old Wolf `v0.2.9.1`** (`bymsec/victory-rx580`). Tuning APU 2 GB VRAM y empaquetado portable por **Víctor de Jesús (BVX LAB)**. Ver [LICENSE](LICENSE) y [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).
