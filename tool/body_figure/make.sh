#!/bin/bash
# Rebuilds assets/body/ from Blender Studio's Human Base Meshes (docs/BODY.md, § 1).
#
#   make.sh <human_base_meshes_bundle.blend> <build folder>
#
# Needs the official Blender 4.5 (its denoiser is missing from Debian's) as
# $BLENDER and a python with numpy and pillow as $PYTHON. About an hour on
# four cores, nearly all of it baking. Finished bakes are kept: after a stop,
# run it again.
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

for softness in lean soft; do
  [ $softness = lean ] && size=2048 samples=12 || size=1024 samples=20
  for sex in male female; do
    for kind in neutral worked; do
      done=$BODY_BUILD/ok_${sex}_${kind}_$softness
      [ -e "$done" ] && continue
      job=$sex-$kind-$softness
      in_empty bake_light.py -- $size $samples $job
      in_empty bake_light.py -- flat $size 1 $job
      in_empty denoise.py -- ${job//-/_}
      touch "$done"
    done
    "$python" write_texture.py ${sex}_$softness
  done
done
