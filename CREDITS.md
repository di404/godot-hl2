# 素材出处和许可

`kit/models` 里的模型和 `kit/sounds` 里的音效全部是 **CC0 1.0（公有领域）** 素材：可以免费用在商业项目里，可以随便修改，也不要求署名。下面还是把每个文件的作者和出处都列出来，方便以后查。

每一条的许可都在素材自己的页面上核对过（Poly Haven 和 Freesound 是逐个页面核对的，Kenney 的音效包里自带写明 CC0 的 License.txt）。下载时 kenney.nl、polyhaven.com 和 freesound.org 本身打不开，所以文件是从 GitHub 上别的开源项目里收录的原始副本取来的，这些项目也都附带了原始的许可说明。"取自"一列写的就是这个 GitHub 项目。

代码、示例关卡、程序生成的外形（木箱、木板、球、门、按钮、梯子、阀门、灯、人形替身）都是这个模板原创的，不在这份清单里。

## 模型（kit/models）

模型来自 [Poly Haven](https://polyhaven.com)，都是 1k 贴图版本。

| 文件夹 | 用在哪里 | 原始素材 | 作者 | 许可 | 取自 | 改动 |
| --- | --- | --- | --- | --- | --- | --- |
| `metal_barrel` | 铁桶 `metal_barrel.tscn` | [barrel_03](https://polyhaven.com/a/barrel_03) | Serhii Khromov | CC0 1.0 | [Therenery/Backrooms](https://github.com/Therenery/Backrooms) | 只改了文件名 |
| `explosive_barrel` | 红桶 `explosive_barrel.tscn` | [Barrel_01](https://polyhaven.com/a/Barrel_01) | Jorge Camacho | CC0 1.0 | 同上 | 只改了文件名 |
| `health_kit` | 医疗包 `health_kit.tscn` | [medical_box](https://polyhaven.com/a/medical_box) | Ulan Cabanilla | CC0 1.0 | 同上 | 只改了文件名 |
| `supply_box` | 补给箱 `supply_crate.tscn` | [cardboard_box_01](https://polyhaven.com/a/cardboard_box_01) | Rahul Chaudhary | CC0 1.0 | 同上 | 只改了文件名 |
| `bottle` | 玻璃瓶 `bottle.tscn` | [wine_bottles_01](https://polyhaven.com/a/wine_bottles_01) | Rico Cilliers（模型）、Jurita Burger（标签设计） | CC0 1.0 | 同上 | 原素材是四个酒瓶，只留下了绿色的香槟瓶；贴图缩到 512 像素；Godot 不支持 glTF 的透射材质，所以把玻璃和酒改成了半透明 |

## 音效（kit/sounds）

所有音效都转成了 44.1 kHz 单声道 WAV，截掉了前后的空白，加了很短的淡入淡出，并把响度调到和原来的占位音效差不多（个别峰值很尖的录音用了限幅）。标着"循环"的文件做了首尾交叉淡化，可以无缝循环。

### Kenney 音效包

作者 [Kenney](https://kenney.nl)，许可 CC0 1.0。

| 文件 | 原始素材 | 音效包 | 取自 |
| --- | --- | --- | --- |
| `step1.wav`–`step4.wav` | footstep_concrete_000–003 | [Impact Sounds](https://kenney.nl/assets/impact-sounds) | [matheusMorsc/lightDark](https://github.com/matheusMorsc/lightDark) |
| `land.wav` | impactSoft_heavy_000 叠加 footstep_concrete_004 | Impact Sounds | 同上 |
| `ladder.wav` | impactMetal_light_001 | Impact Sounds | 同上 |
| `hurt.wav` | impactPunch_heavy_000 | Impact Sounds | 同上 |
| `impact.wav` | impactSoft_heavy_001 | Impact Sounds | 同上 |
| `impact_wood.wav` | impactWood_medium_000 | Impact Sounds | 同上 |
| `impact_metal.wav` | impactMetal_medium_000 | Impact Sounds | 同上 |
| `impact_glass.wav` | impactGlass_light_000 | Impact Sounds | 同上 |
| `break_concrete.wav` | impactMining_002 叠加 impactPlate_heavy_001 | Impact Sounds | 同上 |
| `pickup.wav` | handleSmallLeather | [RPG Audio](https://kenney.nl/assets/rpg-audio) | 同上 |
| `throw.wav` | cloth2 | RPG Audio | 同上 |
| `button.wav` | metalClick | RPG Audio | 同上 |
| `locked.wav` | metalLatch | RPG Audio | 同上 |
| `door.wav` | doorOpen_1 | RPG Audio | 同上 |
| `valve.wav` | creak1、creak2、creak3 接在一起 | RPG Audio | 同上 |
| `use_nothing.wav` | error_006 | [Interface Sounds](https://kenney.nl/assets/interface-sounds) | [Balanced0/Outpost-Zero](https://github.com/Balanced0/Outpost-Zero) |
| `flashlight.wav` | switch_002 | Interface Sounds | 同上 |
| `lamp.wav` | switch_003 | Interface Sounds | 同上 |
| `heal.wav` | confirmation_002 | Interface Sounds | 同上 |
| `ambient_room.wav`（循环） | spaceEngineLow_000，加了低通滤波，变成低沉的嗡嗡声 | [Sci-fi Sounds](https://kenney.nl/assets/sci-fi-sounds) | [jnhyatt/space-shooter](https://github.com/jnhyatt/space-shooter) |

### Freesound 录音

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
| `scrape_metal.wav`（循环） | [844755](https://freesound.org/people/MeanRaccoon/sounds/844755/) steel plate dragging on wooden floor | MeanRaccoon | 同上 |
