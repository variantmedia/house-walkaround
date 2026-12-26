#!/bin/sh
# Downloads what the person is built from into /opt/assets/person. All of it is free to use:
#   MakeHuman base mesh, targets and rig (CC0), from the MPFB 2.0.18 add-on
#   MakeHuman community skins (CC0)
#   Carnegie Mellon motion capture, BVH conversion by B. Hahne (free to use; the data itself may not be resold)
set -e
D=/opt/assets/person; mkdir -p "$D/dl"; cd "$D/dl"
[ -f mpfb.zip ] || curl -L -C - -o mpfb.zip https://extensions.blender.org/download/sha256:c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad/add-on-mpfb-v2.0.18.zip
echo "c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad  mpfb.zip" | sha256sum -c
[ -f skins01.zip ] || curl -L -C - -o skins01.zip https://files1.makehumancommunity.org/asset_packs/skins01/skins01_cc0.zip
[ -f cmu.zip ] || curl -L -C - -o cmu.zip https://codeload.github.com/una-dinosauria/cmu-mocap/zip/refs/heads/master
[ -d ../mpfb ] || { mkdir -p x && unzip -q mpfb.zip -d x && mv "$(dirname "$(find x -type d -path '*data/targets' | head -1)")/.." ../mpfb; }
[ -d ../skins01 ] || unzip -q skins01.zip -d ../skins01
[ -d ../bvh ] || { mkdir -p ../bvh && unzip -q -j cmu.zip '*.bvh' -d ../bvh; }
