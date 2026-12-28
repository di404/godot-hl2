#!/bin/sh
# Rebuilds the architecture, machines and dressing used by the chapter (kit/architecture,
# kit/dressing and the .glb files in kit/models/arch). Each module also writes its wrapper scene
# with collision boxes, so the scenes never need hand edits after a rebuild.
# Run from the repository root:  sh art/blender/build_arch.sh
set -e
B="blender -b --factory-startup --python"
D=art/blender
run() { s=$1; shift; for n in "$@"; do $B $D/$s.py -- $n; done; }
run arch_walls brick_bay brick_bay_window brick_bay_door brick_wall_portal brick_gable brick_corner
run arch_steel roof_truss roof_bay crane_runway catwalk catwalk_end catwalk_open catwalk_broken catwalk_broken_flip catwalk_start stair_steel column_steel
run hall_machines pump_big pump_plinth crane_bridge crane_hook_plate sluice_gate sluice_frame
run hall_rooms control_room control_console breaker_room switchboard floor_slab floor_trench culvert_tunnel culvert_outlet
run dressing lamp_pendant lamp_cage lamp_desk lamp_street cable_tray locker shelf chair radio wall_clock pallet cable_reel extinguisher papers junction_box mug cable_hanging
run canal canal_wall canal_wall_outlet canal_ledge quay_cobble quay_asphalt bollard warehouse_bay warehouse_door warehouse_blank lift_towers lift_deck counterweight control_house barge fence fence_gate water_tower city_block_1 city_block_2 city_block_3 smokestack stair_steel_2_5
run yard yard_wall yard_gate rail_track platform canopy buffer_stop locomotive wagon steps_concrete ground_far truck
