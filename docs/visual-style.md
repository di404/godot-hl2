# 画面风格

[← 返回文档目录](README.md)

这一篇讲天空、雾和调色在哪里统一设置，墙和地面用哪些材质，以及界面的主题。

关卡的天空、雾、调色、自动曝光和太阳都在 `kit/world/world.tscn` 里，示例关卡和空白关卡都放了它，所以画面是同一种偏冷、略微褪色、暗处带青色的风格。想让某一关换个样子，就新建一个继承它的场景，只改不一样的部分。章节的三关就是这样做的：泵站用暴雨夜的 `world_storm.tscn`，运河用天亮前蓝色调的 `world_dawn.tscn`，车站用太阳刚升起的 `world_sunrise.tscn`，黄昏版本 `world_dusk.tscn` 也还留着。

墙和地面用 `kit/materials` 里的材质，直接拖到 CSG 盒子的 Material 上就行，不用展 UV：

| 材质 | 用在哪里 |
| --- | --- |
| `concrete_floor` | 水泥地面 |
| `concrete_wall` | 室外的粗糙水泥墙 |
| `painted_wall` | 室内的刷漆墙：下半截深色、上半截浅色，中间一道线，有掉漆和墙脚的脏印 |
| `painted_wall_pump`、`painted_wall_apartment` | 同一种刷漆墙换了颜色：泵房的青灰色，居民楼的棕色和米色 |
| `tiles_broken`、`tiles_dark`、`tiles_floor` | 剥落的白瓷砖墙、深色瓷砖地面和居民楼的地砖 |
| `metal_rusty`、`painted_metal` | 生锈的铁件和掉漆的绿色铁皮 |
| `asphalt` | 开裂的沥青地面，适合室外 |
| `concrete_ceiling` | 天花板 |
| `metal_plate` | 防滑钢板，适合台阶和平台 |

这几种材质都用同一个着色器 `surface.gdshader`，颜色、贴图大小、掉漆多少、脏印高度都能在检查器里调。墙裙的高度是从地面 0 米算起的，如果房间的地面不在 0 米，改一下 Floor Height。原来的格子材质 `grid_*` 还留着，搭白模时可以用。

建筑模块用的是 `kit/materials/arch` 里的另一套材质：砖、灰泥、几种水泥、石块、鹅卵石、沥青、锈铁、钢板、波纹铁皮、刷漆的铁件、木板、瓷砖和格栅。它们共用 `arch.gdshader`，模型的 UV 是按米展开的，所以同一种砖在任何模块上大小都一样；墙脚的脏印预先烘进了模型的顶点色。地面的积水和墙上的水渍线由关卡里的天气节点统一控制，不用一个个材质去改；有屋顶的室内地面用 `concrete_indoor`，它勾选了 Sheltered，下雨时也保持干燥。

界面的颜色和字号都在 `kit/ui/theme.tres` 里，项目设置已经把它设成了全局主题。生命和氧气是 `kit/ui/hud_meter.tscn` 这种读数面板，想加弹药之类的读数，放一个进去再改它的标题就行。
