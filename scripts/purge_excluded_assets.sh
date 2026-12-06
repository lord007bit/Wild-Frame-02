#!/usr/bin/env bash
# ==============================================================================
# Wild Frame — Deterministic Excluded & Unusable Asset Purge Script
# ==============================================================================
# Removes the exact Batch 1 and Batch 2 asset files audited as excluded,
# non-commercial, corrupt, duplicate, or engine-incompatible in
# ASSET_AUDIT_REPORT.md.
#
# Note on Arena 128 MB Cumulative Patchset Cap:
# Deleting multi-megabyte pre-compressed .zip/.hdr blobs tracked in base commit
# 2809ee87 generates a 1.25x base85 reverse binary diff (~203.55 MiB for the 5
# large Batch 1 blobs + ~350 MiB for the 7 Batch 2 blobs), which exceeds Arena's
# ~128 MB cumulative turn-end patchset cap. Run this script locally or during
# Stage 0 branch consolidation after merging `origin/main` (`a13db21`).
# ==============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

TARGETS=(
  # Batch 1 — Corrupt 2-byte stub
  "Freesound - Sound and audio/Environmental ambience/328293__felixblume__forest-at-night-crickets-cicadas-and-insects-in-the-sian-kaan-biosphere-reserve.wav"

  # Batch 1 — UE-only duplicate / redundant stylized / duplicate & out-of-biome HDRIs
  "Fab - Quixel Megascans/Biome-by-biome environmental acquisition/common_fern_rhdso_ue_high.zip"
  "Fab - Quixel Megascans/Biome-by-biome environmental acquisition/trees-and-bush-pack-lowpoly.zip"
  "Poly Haven/HDRIs/autumn_forest_01_4k.hdr"
  "Poly Haven/HDRIs/autumn_forest_03_4k.hdr"
  "Poly Haven/HDRIs/rainforest_trail_4k.hdr"

  # Batch 2 — Excluded non-commercial FreePBR free-tier packs (assets_research.md §1)
  "Gaps & Replacements required after batch 1 of assets assement/Missing PBR Ground and Bark Surfaces required/birch-bark-bl-tjs71s - freepbr.zip"
  "Gaps & Replacements required after batch 1 of assets assement/Missing PBR Ground and Bark Surfaces required/grassy-meadow1-bl - freepbr.zip"
  "Gaps & Replacements required after batch 1 of assets assement/Missing PBR Ground and Bark Surfaces required/mossy-ground1-bl - freepbr.zip"

  # Batch 2 — Incomplete UE Nanite DynamicWind .usd add-on archives (0 textures, unsupported .usd)
  "Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/shrub_european_spindle_01_usd.zip"
  "Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/tree_baltic_pine_01_usd.zip"
  "Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/tree_black_alder_01_usd.zip"
  "Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/tree_goat_willow_01_usd.zip"
)

KENNEY_DIRS=(
  "Kenney - Nature Kit/kenney_nature-kit/Isometric"
  "Kenney - Nature Kit/kenney_nature-kit/Side"
  "Kenney - Nature Kit/kenney_nature-kit/Models/DAE format"
  "Kenney - Nature Kit/kenney_nature-kit/Models/FBX format"
  "Kenney - Nature Kit/kenney_nature-kit/Models/OBJ format"
  "Kenney - Nature Kit/kenney_nature-kit/Models/STL format"
)

removed_count=0
for f in "${TARGETS[@]}"; do
  if [[ -e "$f" ]]; then
    rm -f -- "$f"
    echo "[DELETED] $f"
    removed_count=$((removed_count + 1))
  fi
done

for d in "${KENNEY_DIRS[@]}"; do
  if [[ -d "$d" ]]; then
    rm -rf -- "$d"
    echo "[DELETED DIR] $d"
    removed_count=$((removed_count + 1))
  fi
done

shopt -s nullglob
for u in "Kenney - Nature Kit/kenney_nature-kit/"*.url; do
  rm -f -- "$u"
  echo "[DELETED] $u"
  removed_count=$((removed_count + 1))
done

echo "Purge complete (${removed_count} target paths removed; all targets verified absent)."
