#!/bin/sh
# Rebuilds every model in kit/models from the scripts in this folder.
# Run from the repository root:  sh art/blender/build_all.sh [folder with the character sources]
set -e
B="blender -b --factory-startup --python"
D=art/blender
for s in push_button door_wood valve lamp wall_sign pressure_plate seesaw shutter speaker debris; do
	$B $D/$s.py
done
$B $D/ladder.py -- 2 3 4
$B $D/door_metal.py -- door_metal
$B $D/door_metal.py -- gate 4 3.5 0.25
for n in window_glass boards cracked_wall metal_sheet; do $B $D/breakables.py -- $n; done
for n in crate small_box metal_crate iron_weight post ball plank; do $B $D/props.py -- $n; done
for n in pipe_straight pipe_elbow pipe_bracket fuse_box wall_vent hazard_stripe; do $B $D/industrial.py -- $n; done
for n in lever fuse breaker_box conveyor crusher_frame crusher_head fan lift_cage crane_beam crane_trolley crane_hook container catwalk tube_light beacon pump; do $B $D/machines.py -- $n; done
# The character needs Quaternius' source files, which are not in the repository.
if [ -n "$1" ]; then $B $D/character.py -- "$1"; fi
