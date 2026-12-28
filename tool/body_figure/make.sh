#!/bin/bash
# Rebuilds assets/body/ from Blender Studio's Human Base Meshes (docs/BODY.md, § 1).
#
#   make.sh <human_base_meshes_bundle.blend> <build folder>
#
# Needs the official Blender 4.5 (its denoiser is missing from Debian's) as
# $BLENDER and a python with numpy and pillow as $PYTHON. Under an hour
# on four cores, nearly all of it baking. Finished bakes are kept: after a stop,
# run it again. For new colours alone, delete <build folder>/ok_colour_* first.
set -e -o pipefail
export BODY_BUILD=${2:?usage: make.sh <bundle.blend> <build folder>}
bundle=$1
blender=${BLENDER:-blender}
python=${PYTHON:-python3}
cd "$(dirname "$0")"
mkdir -p "$BODY_BUILD"

run() {
  if ! "$blender" -b --python-exit-code 1 "$@" > "$BODY_BUILD/blender.log" 2>&1; then
    tail -20 "$BODY_BUILD/blender.log"
    exit 1
  fi
  grep INFO "$BODY_BUILD/blender.log" || true
}
in_bundle() { run --disable-autoexec "$bundle" --python "$@"; }
in_empty() { run --python "$@"; }

in_bundle export.py         # both sculpts as arrays
in_empty fine.py            # their fine normals, creases and occlusion
in_bundle tie_fine.py       # every fine vertex tied to the coarse mesh
in_empty pack_uv.py         # the left half's texture islands in one square
in_bundle mesh_uv.py        # and where the mesh's vertices lie on it
"$python" write_mesh.py     # assets/body/<sex>.bin
"$python" fine_figure.py    # the fine sculpt posed, for the bakes

once() {  # once <name> <command>...: skipped when an earlier run finished it
  [ -e "$BODY_BUILD/ok_$1" ] && return
  "${@:2}"
  touch "$BODY_BUILD/ok_$1"
}
for sex in male female; do
  for softness in lean soft; do
    # the light once per body, then the colours, which take a minute or two
    [ $softness = lean ] && size=2048 samples=8 || size=1024 samples=24
    once light_${sex}_$softness in_empty bake_light.py -- light $size $samples $sex-$softness
    in_empty denoise.py -- ${sex}_$softness
    once colour_${sex}_$softness in_empty bake_light.py -- colour 2048 $sex-neutral-$softness $sex-worked-$softness
    "$python" write_texture.py ${sex}_$softness
  done
done
