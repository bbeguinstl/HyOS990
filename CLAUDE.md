# Instructions for Claude — OrangeFox_y2s

Read [AGENTS.md](AGENTS.md) in full before working here: it holds the rules, the decisions and the
record. Chat with the user in Brazilian Portuguese; everything written to files in English.

OrangeFox (fox_12.1) for the Galaxy S20+ (y2s/y2slte) running HyOS990, built on GitHub Actions.
The prebuilt kernel comes from HyOS990 (`scripts/import_kernel.sh`). Never flash without an
explicit request.

For the Galaxy S20 Ultra Exynos (SM-G988B), `scripts/prepare_z3s.sh` stages an OrangeFox tree
from the verified HyOS990 kernel and z3s vendor. `scripts/repack_ramdisk.sh z3s` can assemble
an image using the compatible CI ramdisk and pinned z3s LineageOS recovery header.
