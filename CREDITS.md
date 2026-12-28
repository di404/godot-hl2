# 素材出处和许可

这个模板里的模型分两种：一种是为这个模板在 Blender 里做的原创模型，另一种是别人发布的 **CC0 1.0（公有领域）** 素材。音效、贴图和粒子图片也全部是 CC0 素材。CC0 素材可以免费用在商业项目里，可以随便修改，也不要求署名，下面还是把每个文件的作者和出处都列出来，方便以后查。

每一条的许可都在素材自己的页面上核对过（Poly Haven、Freesound 和 Quaternius 是逐个页面核对的，Kenney 的粒子包里自带写明 CC0 的 License.txt，ambientCG 的全部素材都是 CC0）。下载时 kenney.nl、polyhaven.com、ambientcg.com 和 freesound.org 本身打不开，所以文件是从 GitHub 上别的开源项目里收录的原始副本取来的，这些项目也都附带了原始的许可说明。"取自"一列写的就是这个 GitHub 项目。

## 在 Blender 里做的模型（kit/models）

下面这些模型是为这个模板原创的，每个都有一个 Blender 脚本和保存好的 `.blend` 源文件，放在 `art/blender` 里。在仓库根目录运行 `sh art/blender/build_all.sh` 就能全部重新生成。破墙和混凝土碎片的裂块是用 Blender 自带的 Cell Fracture 插件切出来的。它们用到的贴图在下面"贴图"一节。

| 文件 | 用在哪里 |
| --- | --- |
| `push_button.gltf` | 按钮 `PushButton` |
| `door_wood.gltf`、`door_metal.gltf`、`gate.gltf`、`shutter.gltf` | 门 `Door`（木门、铁门、大铁门、卷帘门） |
| `ladder.gltf` | 梯子 `Ladder`（扶手、横档按高度和宽度重新排列） |
| `valve.gltf` | 阀门 `Valve` |
| `lamp.gltf` | 灯 `Lamp` |
| `wall_sign.gltf` | 指示牌 `WallSign`（按九宫格拉伸到任意大小） |
| `pressure_plate.gltf` | 压力板 `PressurePlate` |
| `seesaw.gltf` | 跷跷板 `Seesaw` |
| `window_glass.gltf`、`boards.gltf`、`cracked_wall.gltf`、`metal_sheet.gltf` | 可破坏墙板 `BreakablePanel`（玻璃、木板、混凝土、铁皮） |
| `crate.gltf`、`small_box.gltf`、`metal_crate.gltf`、`iron_weight.gltf`、`post.gltf`、`ball.gltf`、`plank.gltf` | `PhysicsProp` 没有指定模型时按形状和材质自动选用 |
| `debris.gltf` | 东西碎掉时飞出的碎块 |
| `speaker.gltf` | 示例关卡里的广播喇叭 |
| `pipe_straight.gltf`、`pipe_elbow.gltf`、`pipe_bracket.gltf`、`fuse_box.gltf`、`wall_vent.gltf`、`hazard_stripe.gltf` | `kit/detail` 里的管道、电箱、通风口和警示条（脚本是 `art/blender/industrial.py`） |
| `lever.gltf`、`fuse.gltf`、`breaker_box.gltf`、`lift_cage.gltf`、`tube_light.gltf`、`conveyor.gltf`、`crusher_frame.gltf`、`crusher_head.gltf`、`fan.gltf`、`beacon.gltf`、`crane_beam.gltf`、`crane_trolley.gltf`、`crane_hook.gltf`、`container.gltf`、`catwalk.gltf`、`pump.gltf` | 拉杆、保险丝和电箱、电梯轿厢、日光灯管、`kit/machines` 里的机器，以及铁走道、集装箱和水泵（脚本是 `art/blender/machines.py`） |

### 章节用的建筑、机器和摆设（kit/models/arch）

第一章的建筑模块也是在 Blender 里原创的，脚本和 `.blend` 源文件在 `art/blender` 和 `art/blender/arch` 里，运行 `sh art/blender/build_arch.sh` 会把模型连同场景里的碰撞盒一起重新生成。它们用的是 `kit/materials/arch` 里的共享材质（见下面“建筑材质的贴图”）。

| 脚本 | 里面的模块 |
| --- | --- |
| `arch_walls.py` | 砖墙开间（实墙、拱窗、大门）、带涵洞口和圆窗的山墙、三角山墙、转角墩 |
| `arch_steel.py` | 钢屋架和带天窗的屋面、行车轨道梁、铁走道（直段、尽头、开口、断口）、钢楼梯、钢柱 |
| `hall_machines.py` | 大水泵和底座、桥式行车的大梁、吊钢板的吊具、涵洞闸门和闸门框 |
| `hall_rooms.py` | 值班室、操作台、配电间和配电柜、带排水口的地面、地沟、涵洞和出水口 |
| `dressing.py` | 吊灯、笼罩灯、台灯、路灯、电缆槽、储物柜、货架、椅子、收音机、挂钟、托盘、电缆盘、灭火器、文件、接线盒、杯子、垂下的电缆 |
| `canal.py` | 运河河堤、出水口、河堤下的石台、码头地面、系船柱、仓库立面、升降桥的塔架和桥面、配重、桥边控制室、驳船、铁栅栏、水塔、远处的楼群和烟囱 |
| `yard.py` | 货场围墙和大门、铁轨、站台、雨棚、车挡、机车、客车车厢、上站台的台阶、延伸到地平线的远景地面、街边的旧卡车 |

## 角色（kit/models/character）

`Actor` 节点默认用的角色。人体模型和动作都来自 [Quaternius](https://quaternius.com)，许可 CC0 1.0。原始模型只穿着短裤，所以在 Blender 里给它做了工装衬衫、裤子、靴子和安全帽（`art/blender/character.py`）：衣服是从人体表面裁出来再加厚的，带着原来的蒙皮权重，所以会跟着所有动作一起动。

| 内容 | 原始素材 | 作者 | 许可 | 改动 |
| --- | --- | --- | --- | --- |
| 人体 | [Universal Base Characters](https://quaternius.com/packs/universalbasecharacters.html) 里的 Superhero_Male | Quaternius | CC0 1.0 | 加了衣服、靴子和安全帽，去掉被衣服盖住的皮肤，贴图缩到 1024 像素 |
| 动作 Idle、Walk、Talk、Hit | [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html)（Standard 版）里的 Idle_Loop、Walk_Loop、Idle_Talking_Loop、Hit_Chest | Quaternius | CC0 1.0 | 只改了动作名 |

## 现成的模型（kit/models）

模型来自 [Poly Haven](https://polyhaven.com)，都是 1k 贴图版本。

| 文件夹 | 用在哪里 | 原始素材 | 作者 | 许可 | 取自 | 改动 |
| --- | --- | --- | --- | --- | --- | --- |
| `metal_barrel` | 铁桶 `metal_barrel.tscn` | [barrel_03](https://polyhaven.com/a/barrel_03) | Serhii Khromov | CC0 1.0 | [Therenery/Backrooms](https://github.com/Therenery/Backrooms) | 只改了文件名 |
| `explosive_barrel` | 红桶 `explosive_barrel.tscn` | [Barrel_01](https://polyhaven.com/a/Barrel_01) | Jorge Camacho | CC0 1.0 | 同上 | 只改了文件名 |
| `health_kit` | 医疗包 `health_kit.tscn` | [medical_box](https://polyhaven.com/a/medical_box) | Ulan Cabanilla | CC0 1.0 | 同上 | 只改了文件名 |
| `supply_box` | 补给箱 `supply_crate.tscn` | [cardboard_box_01](https://polyhaven.com/a/cardboard_box_01) | Rahul Chaudhary | CC0 1.0 | 同上 | 只改了文件名 |
| `bottle` | 玻璃瓶 `bottle.tscn` | [wine_bottles_01](https://polyhaven.com/a/wine_bottles_01) | Rico Cilliers（模型）、Jurita Burger（标签设计） | CC0 1.0 | 同上 | 原素材是四个酒瓶，只留下了绿色的香槟瓶；贴图缩到 512 像素；Godot 不支持 glTF 的透射材质，所以把玻璃和酒改成了半透明 |

## 贴图（art/textures）

Blender 模型用的贴图，导出时会复制一份到 `kit/models/textures`。墙和地面的材质（`kit/materials`）用的是其中几套的原图，放在 `kit/materials/textures`。都是 1k 或 2k 的版本，缩成了 1024 像素的 JPG，文件名改成了用途。

| 文件 | 原始素材 | 作者 | 许可 | 取自 |
| --- | --- | --- | --- | --- |
| `concrete_*` | [Concrete034](https://ambientcg.com/view?id=Concrete034) | ambientCG | CC0 1.0 | [petroulacl/fps-asset-kit](https://github.com/petroulacl/fps-asset-kit) |
| `concrete_rough_*` | [Concrete048](https://ambientcg.com/view?id=Concrete048) | ambientCG | CC0 1.0 | 同上 |
| `metal_brushed_*` | [Metal055A](https://ambientcg.com/view?id=Metal055A) | ambientCG | CC0 1.0 | 同上 |
| `metal_dark_*` | [Metal063](https://ambientcg.com/view?id=Metal063) | ambientCG | CC0 1.0 | 同上 |
| `metal_polished_*` | [Metal049A](https://ambientcg.com/view?id=Metal049A) | ambientCG | CC0 1.0 | 同上 |
| `plaster_*` | [Plaster001](https://ambientcg.com/view?id=Plaster001) | ambientCG | CC0 1.0 | 同上 |
| `wood_stained_*` | [Wood092](https://ambientcg.com/view?id=Wood092) | ambientCG | CC0 1.0 | 同上 |
| `diamond_plate_*` | [Metal Plate](https://polyhaven.com/a/metal_plate) | Poly Haven | CC0 1.0 | [kns98/LightingComposer](https://github.com/kns98/LightingComposer) |
| `leather_*` | [Brown Leather](https://polyhaven.com/a/brown_leather) | Poly Haven | CC0 1.0 | 同上 |
| `wood_planks_*` | [Wood Planks](https://polyhaven.com/a/wood_planks) | Poly Haven | CC0 1.0 | 同上 |
| `tiles_broken_*` | [Tiles133D](https://ambientcg.com/view?id=Tiles133D) | ambientCG | CC0 1.0 | ambientcg.com 直接下载的 1K 版本，泵房走廊里剥落的白瓷砖墙 |
| `tiles_dark_*` | [Tiles140](https://ambientcg.com/view?id=Tiles140) | ambientCG | CC0 1.0 | ambientcg.com 直接下载的 1K 版本，泵房的深色瓷砖地面和水池 |
| `tiles_floor_*` | [Tiles141](https://ambientcg.com/view?id=Tiles141) | ambientCG | CC0 1.0 | ambientcg.com 直接下载的 1K 版本，居民楼的地砖 |
| `metal_rusty_*` | [Metal021](https://ambientcg.com/view?id=Metal021) | ambientCG | CC0 1.0 | ambientcg.com 直接下载的 1K 版本，吊车腿、铁走道支柱这类生锈的铁件 |
| `painted_metal_*` | [PaintedMetal006](https://ambientcg.com/view?id=PaintedMetal006) | ambientCG | CC0 1.0 | ambientcg.com 直接下载的 1K 版本，掉漆的绿色铁皮，用在吊车控制室和铁皮箱上 |
| `asphalt_*` | [Asphalt026C](https://ambientcg.com/view?id=Asphalt026C) | ambientCG | CC0 1.0 | ambientcg.com 直接下载的 1K 版本，货场开裂的沥青地面 |

## 建筑材质的贴图（kit/materials/arch/textures）

2026 年 12 月 27 日从 ambientcg.com 直接下载的 1K 或 2K 版本，ambientCG 的全部素材都是 CC0 1.0。文件名改成了材质名；黄色油漆是把 PaintedMetal004 重新调了色。

| 文件 | 原始素材 | 用在哪里 |
| --- | --- | --- |
| `brick_*` | [Bricks097](https://ambientcg.com/view?id=Bricks097) | 红砖墙 |
| `stone_wall_*` | [Bricks089](https://ambientcg.com/view?id=Bricks089) | 运河的石砌河堤 |
| `plaster_*` | [PaintedPlaster016](https://ambientcg.com/view?id=PaintedPlaster016) | 室内的灰泥墙 |
| `concrete_*` | [Concrete036](https://ambientcg.com/view?id=Concrete036) | 水泥地面和墙 |
| `concrete_dark_*` | [Concrete031](https://ambientcg.com/view?id=Concrete031) | 深色水泥、墙基 |
| `concrete_light_*` | [Concrete034](https://ambientcg.com/view?id=Concrete034) | 浅色水泥、压顶；它的颜色图也用来给所有建筑材质加大块的明暗变化 |
| `cobble_*` | [PavingStones070](https://ambientcg.com/view?id=PavingStones070) | 码头的鹅卵石路面 |
| `asphalt_*` | [Asphalt031](https://ambientcg.com/view?id=Asphalt031) | 街道 |
| `rust_*` | [Metal064](https://ambientcg.com/view?id=Metal064) | 轻微生锈的铁件 |
| `rust_heavy_*` | [Rust009](https://ambientcg.com/view?id=Rust009) | 锈透了的铁件 |
| `plates_*` | [MetalPlates013](https://ambientcg.com/view?id=MetalPlates013) | 铆接钢板 |
| `teal_paint_*` | [PaintedMetal006](https://ambientcg.com/view?id=PaintedMetal006) | 刷青绿色漆的铁件 |
| `yellow_paint_*` | [PaintedMetal004](https://ambientcg.com/view?id=PaintedMetal004) | 刷黄漆的铁件（重新调了色） |
| `hazard_*` | [PaintedMetal016](https://ambientcg.com/view?id=PaintedMetal016) | 黄黑警示条 |
| `corrugated_*` | [CorrugatedSteel005](https://ambientcg.com/view?id=CorrugatedSteel005) | 波纹铁皮屋面和雨棚 |
| `grating_*` | [MetalWalkway010](https://ambientcg.com/view?id=MetalWalkway010) | 铁走道的格栅 |
| `diamond_*` | [DiamondPlate008C](https://ambientcg.com/view?id=DiamondPlate008C) | 防滑钢板和楼梯踏步 |
| `fence_*` | [Fence007A](https://ambientcg.com/view?id=Fence007A) | 铁丝网栅栏 |
| `planks_*` | [Planks037A](https://ambientcg.com/view?id=Planks037A) | 木板、车厢座椅 |
| `tiles_*` | [Tiles133A](https://ambientcg.com/view?id=Tiles133A) | 值班室的墙砖 |
| `roof_tiles_*` | [RoofingTiles013A](https://ambientcg.com/view?id=RoofingTiles013A) | 控制室的瓦屋顶 |

## 天空（kit/world/skies）

从 polyhaven.com 直接下载的 2K HDR，许可 CC0 1.0。

| 文件 | 原始素材 | 作者 | 用在哪里 |
| --- | --- | --- | --- |
| `dawn_blue.hdr` | [Qwantani Dusk 2 (Pure Sky)](https://polyhaven.com/a/qwantani_dusk_2_puresky) | Greg Zaal、Jarod Guest | 运河，天亮前的蓝色天空 |
| `sunrise.hdr` | [Kloppenheim 06 (Pure Sky)](https://polyhaven.com/a/kloppenheim_06_puresky) | Greg Zaal、Jarod Guest | 车站，日出 |

## 粒子图片（kit/effects）

爆炸、火、烟、火花、灰尘、水花和焦痕用的图片，来自 Kenney 的 [Particle Pack](https://kenney.nl/assets/particle-pack)，许可 CC0 1.0，原始许可文件放在 `kit/effects/KENNEY_PARTICLE_PACK_LICENSE.txt`。取自 [devloglogan/MultiplayerFPSTutorial](https://github.com/devloglogan/MultiplayerFPSTutorial)。文件名和原包里一样，没有改动。

## 音效（kit/sounds）

所有音效都转成了 44.1 kHz 单声道 WAV，截掉了前后的空白，加了很短的淡入淡出，并把响度调到和原来的占位音效差不多（个别峰值很尖的录音用了限幅）。标着"循环"的文件做了首尾交叉淡化，可以无缝循环。

### Freesound 录音（单独一段）

都是 [Freesound](https://freesound.org) 上标为 CC0 1.0 的真实录音，每一个都在 Freesound 页面上确认过许可。取自的项目把原始录音截成了短片段，这里又按需要截了一段，个别加了低切滤波去掉低频的隆隆声。

| 文件 | 原始录音 | 作者 | 取自 |
| --- | --- | --- | --- |
| `step1.wav`–`step4.wav` | [459964](https://freesound.org/people/florianreichelt/sounds/459964/) Footsteps on concrete 里的四步 | florianreichelt | [Kelsier64/ApocalypseRV](https://github.com/Kelsier64/ApocalypseRV) |
| `ladder.wav` | [466618](https://freesound.org/people/pepotx/sounds/466618/) Walk on metal floor, iron, tin 里的一步 | pepotx | 同上 |
| `impact.wav` | [96137](https://freesound.org/people/BMacZero/sounds/96137/) Thud2 | BMacZero | 同上 |
| `impact_metal.wav` | [406493](https://freesound.org/people/Anthousai/sounds/406493/) hit - metallic - deep hollow thunk | Anthousai | 同上 |
| `button.wav` | [348225](https://freesound.org/people/tbrook/sounds/348225/) Switch Light 05 | tbrook | 同上 |
| `locked.wav` | [391794](https://freesound.org/people/Alexbuk/sounds/391794/) Metal slide, clunk and clink (door bolt) | Alexbuk | 同上 |
| `valve.wav` | [759692](https://freesound.org/people/Fenfright/sounds/759692/) weathervane（金属风向标吱呀声，两段接在一起） | Fenfright | 同上 |
| `land.wav` | [422754](https://freesound.org/people/KieranKeegan/sounds/422754/) Landing_Stone_2 | KieranKeegan | [originalbeam/tiki-tiki-amogus-fps](https://github.com/originalbeam/tiki-tiki-amogus-fps) |
| `hurt.wav` | [547209](https://freesound.org/people/MrFossy/sounds/547209/) Voice_AdultMale_PainGrunts_09 | MrFossy | 同上 |
| `pickup.wav` | [617019](https://freesound.org/people/dynamique/sounds/617019/) Rustle of rough fabric（和 `use_nothing.wav` 截的不是同一段） | dynamique | [huynguyen03dev/godot-ai-playground](https://github.com/huynguyen03dev/godot-ai-playground) |

### OpenGameArt 和其他 CC0 录音包

这些录音包都标明是 CC0（公有领域）。取自 [lavenderdotpet/CC0-Public-Domain-Sounds](https://github.com/lavenderdotpet/CC0-Public-Domain-Sounds)，这个项目收集了原包并保留了原来的说明文件。

| 文件 | 原始录音 | 录音包和作者 |
| --- | --- | --- |
| `impact_wood.wav` | wood_hit_02 | [100 CC0 metal and wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx)，rubberduck |
| `door.wav` | door_open_01 | 同上 |
| `impact_glass.wav` | bfh1_glass_hit_02 | [75 CC0 breaking / falling / hit sfx](https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx)，rubberduck |
| `break_concrete.wav` | bfh1_rock_breaking_01，叠加一点 `impact.wav` 用的那段闷响 | 同上（闷响来自 BMacZero 的 Thud2，见上表） |
| `throw.wav` | Swish 1 | Micro Pack - Organic Wooshes，Ben Burnes |
| `ambient_room.wav`（循环） | Air Vent（通风口的声音，截了 12 秒） | bb - Fans and Drones，Ben Burnes |

### Freesound 录音（拼接文件里的一段）

都是 [Freesound](https://freesound.org) 上标为 CC0 1.0 的真实录音。取自的项目把好几段录音拼在一个文件里，这里用的只是其中一段，但没法确定是哪一段，所以把那个文件的全部来源都列出来了，每一个都在 Freesound 上确认过是 CC0。

| 文件 | 原始录音 | 作者 | 取自 |
| --- | --- | --- | --- |
| `break_wood.wav` | [262538](https://freesound.org/people/Talitha5/sounds/262538/)、[536777](https://freesound.org/people/egomassive/sounds/536777/)、[343164](https://freesound.org/people/benjaminpotter/sounds/343164/)、[537459](https://freesound.org/people/wavecal22/sounds/537459/) 中的一段 | Talitha5、egomassive、benjaminpotter、wavecal22 | [webdevcody/survive-the-night-fps](https://github.com/webdevcody/survive-the-night-fps) |
| `break_glass.wav` | [212698](https://freesound.org/people/dasebr/sounds/212698/)、[336425](https://freesound.org/people/221Beimesche/sounds/336425/)、[276939](https://freesound.org/people/gladkiy/sounds/276939/) 中的一段 | dasebr、221Beimesche、gladkiy | 同上 |
| `explosion.wav` | [737321](https://freesound.org/people/modusmogulus/sounds/737321/)、[587193](https://freesound.org/people/derplayer/sounds/587193/)、[587194](https://freesound.org/people/derplayer/sounds/587194/)、[784163](https://freesound.org/people/modusmogulus/sounds/784163/) 中的一段 | modusmogulus、derplayer | 同上 |
| `fire.wav`（循环） | [588401](https://freesound.org/people/FunWithSound/sounds/588401/) Campfire Close Crackling Sticks | FunWithSound | 同上 |
| `splash.wav` | [212143](https://freesound.org/people/qubodup/sounds/212143/)、[585744](https://freesound.org/people/Nox_Sound/sounds/585744/) 中的一段 | qubodup、Nox_Sound | [dgreenheck/tidewater](https://github.com/dgreenheck/tidewater) |
| `swim.wav` | [530158](https://freesound.org/people/tbsounddesigns/sounds/530158/) POOL SWIMMING R-L | tbsounddesigns | 同上 |
| `ambient_wind.wav`（循环） | [706471](https://freesound.org/people/bruno.auzet/sounds/706471/) strong wind on coastal path | bruno.auzet | 同上 |
| `ambient_water.wav`（循环） | [260263](https://freesound.org/people/richardemoore/sounds/260263/) WavesOnTheShore | richardemoore | 同上 |
| `scrape_wood.wav`（循环） | [481861](https://freesound.org/people/craigsmith/sounds/481861/) Drag Wood Box on Wood Floor | craigsmith | [vittorioromeo/quakevr](https://github.com/vittorioromeo/quakevr) |
| `use_nothing.wav` | [617019](https://freesound.org/people/dynamique/sounds/617019/) Rustle of rough fabric（截了一小段） | dynamique | [huynguyen03dev/godot-ai-playground](https://github.com/huynguyen03dev/godot-ai-playground) |
| `flashlight.wav` | [502506](https://freesound.org/people/Rudmer_Rotteveel/sounds/502506/) Small_Flashlight_Click_on_Fast | Rudmer_Rotteveel | 同上 |
| `lamp.wav` | [556765](https://freesound.org/people/jashngooyen/sounds/556765/) Desk Lamp Switch On | jashngooyen | [devilsir/devilsir.github.io](https://github.com/devilsir/devilsir.github.io) |
| `heal.wav` | [252263](https://freesound.org/people/Reitanna/sounds/252263/) velcro（撕开医疗包的魔术贴） | Reitanna | [originalbeam/tiki-tiki-amogus-fps](https://github.com/originalbeam/tiki-tiki-amogus-fps) |
| `scrape_metal.wav`（循环） | [844755](https://freesound.org/people/MeanRaccoon/sounds/844755/) steel plate dragging on wooden floor | MeanRaccoon | 同上 |

### 直接从 Freesound 下载的录音

2026 年 12 月 20 日直接从 Freesound 下载的高品质预览版本，每一个都在页面上确认过是 CC0 1.0。截了合适的一段，循环的声音在首尾做了交叉淡化，可以无缝循环。

| 文件 | 原始录音 | 作者 | 用在哪里 |
| --- | --- | --- | --- |
| `motor_hum.wav`（循环） | [556369](https://freesound.org/people/Nox_Sound/sounds/556369/) Foley_Object_Fridge_Motor_Humming_Loop | Nox_Sound | 传送带、电梯和龙门吊的电机声 |
| `fan_hum.wav`（循环） | [271096](https://freesound.org/people/IanStarGem/sounds/271096/) Industrial Factory/Fans Loop | IanStarGem | 车间的大风扇 |
| `steam_hiss.wav`（循环） | [365071](https://freesound.org/people/sniperous/sounds/365071/) Steam.wav | sniperous | 蒸汽喷口，取了衰减的那一段并把音量拉平 |
| `electric_hum.wav`（循环） | [495710](https://freesound.org/people/tosha73/sounds/495710/) Electric Power Transformer | tosha73 | 泵房里带电的水 |
| `electric_crackle.wav`（循环） | [187363](https://freesound.org/people/ihitokage/sounds/187363/) Electricity crackling | ihitokage | 泵房里冒火花的断电缆 |
| `lever.wav | [151271](https://freesound.org/people/timgormly/sounds/151271/) Metal Lever 1 | timgormly | 拉杆 |
| `breaker.wav | [139970](https://freesound.org/people/jessepash/sounds/139970/) Switch.Big.Power | jessepash | 保险丝插进电箱 |
| `press_slam.wav | [814881](https://freesound.org/people/AudioPapkin/sounds/814881/) Closing large metal door-003 | AudioPapkin | 压机砸到底 |

### 为第一章下载的录音

2026 年 12 月 27 日直接从 Freesound 下载的高品质预览版本，每一个都在页面上确认过是 CC0 1.0。截了合适的一段，把响度拉齐；循环的声音在首尾做了交叉淡化。

| 文件 | 原始录音 | 作者 | 用在哪里 |
| --- | --- | --- | --- |
| `rain_roof.ogg`（循环） | [527499](https://freesound.org/people/timothyd4y/sounds/527499/) | timothyd4y | 泵房屋顶上的雨声 |
| `rain_window.ogg`（循环） | [669486](https://freesound.org/people/xkeril/sounds/669486/) | xkeril | 打在窗上的雨 |
| `water_tunnel.ogg`（循环） | [584589](https://freesound.org/people/invertedturtle/sounds/584589/) | invertedturtle | 涵洞里的流水 |
| `water_drain.ogg` | [275764](https://freesound.org/people/animationIsaac/sounds/275764/) | animationIsaac | 泵房放水 |
| `radio_static.ogg` | [50750](https://freesound.org/people/RutgerMuller/sounds/50750/) | RutgerMuller | 对讲机的杂音 |
| `crane_motor.ogg`（循环） | [438133](https://freesound.org/people/craigsmith/sounds/438133/) | craigsmith | 桥式行车 |
| `gate_grind.ogg` | [438483](https://freesound.org/people/craigsmith/sounds/438483/) | craigsmith | 涵洞闸门升起 |
| `bridge_bell.ogg` | [678345](https://freesound.org/people/msx2plus/sounds/678345/) | msx2plus | 升降桥的警铃 |
| `train_idle.ogg`（循环） | [146326](https://freesound.org/people/themanitou/sounds/146326/) | themanitou | 停着的柴油机车 |
| `train_horn.ogg` | [455157](https://freesound.org/people/L83/sounds/455157/) | L83 | 火车鸣笛 |
| `water_lapping.ogg`（循环） | [838025](https://freesound.org/people/bruno.auzet/sounds/838025/) | bruno.auzet | 运河水拍打河堤 |
| `chain_rattle.ogg` | [108265](https://freesound.org/people/klakmart/sounds/108265/) | klakmart | 吊具的铁链 |
| `thunder_1.ogg` | [243614](https://freesound.org/people/foad/sounds/243614/) | foad | 闪电 `Lightning` 的雷声 |
| `thunder_2.ogg` | [194364](https://freesound.org/people/Dave%20Welsh/sounds/194364/) | Dave Welsh | 同上 |
| `thunder_3.ogg` | [242735](https://freesound.org/people/hifijohn/sounds/242735/) | hifijohn | 同上 |
| `thunder_4.ogg` | [367702](https://freesound.org/people/BlueDelta/sounds/367702/) | BlueDelta | 同上，远处的闷雷 |
