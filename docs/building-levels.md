# 搭关卡

[← 返回文档目录](README.md)

这一篇讲怎么用现成的物件和方块搭出一个关卡，再一步步做出第一个小谜题，最后给关卡配上环境声。

## 现成的东西

`kit/prefabs` 文件夹里是已经设置好的常用物件，直接从文件系统面板拖进场景就能用。它们都是普通的模板节点，拖进来以后照样可以在检查器里改。

| 文件 | 是什么 |
| --- | --- |
| `wooden_crate.tscn` | 木箱，能拿起、能打碎。 |
| `supply_crate.tscn` | 印着红十字的补给箱，打碎后里面掉出一个医疗包。 |
| `health_kit.tscn` | 医疗包，碰到就回血。 |
| `explosive_barrel.tscn` | 红桶，敲一下会着火，几秒后爆炸。 |
| `metal_barrel.tscn` | 普通铁桶，打不坏，能浮在水上。 |
| `ball.tscn` | 一个轻轻的球。 |
| `bottle.tscn` | 玻璃瓶，能拿起，扔出去或者从高处掉下来就会摔碎。 |
| `plank.tscn` | 一块两米多长的木板，能拿起、能浮在水上，可以搭在两个东西之间。 |
| `glass_window.tscn` | 一块玻璃，一砸就碎。放进墙上挖好的窗洞里。 |
| `wooden_boards.tscn` | 钉在门口的木板，多敲几下就会碎。 |
| `indoor_area.tscn` | 室内区域（`IndoorArea` 节点），看不见。放在房间正中间，把 Size 改成房间的大小，天空的光就照不进来，屋里会暗下来，灯才显得有用；屋里的声音也会带上回声。 |

## 搭墙和房间

示例关卡的墙和地面都是 Godot 自带的 `CSGBox3D`，用它搭关卡最快：

1. 添加一个 `CSGBox3D`，勾选 Use Collision（不勾的话玩家会穿过去），用 Size 调成墙、地面或台阶的大小。
2. 把 `kit/materials` 里的材质拖到它的 Material 上：`grid_floor` 是地面，`grid_wall` 是墙，`grid_dark` 是边框和屋顶。网格每格 1 米，拉长方块也不会变形，方便估算尺寸。
3. 要在墙上开门洞或窗洞，就在这面墙下面再加一个 `CSGBox3D`，把它的 Operation 改成 Subtraction，它占住的地方就会被挖空。
4. 房间盖好屋顶后，放一个 `indoor_area.tscn`，再放几盏 `Lamp` 当灯。

关卡做完后，CSG 也可以换成自己在建模软件里做的模型。

## 动手做一个小谜题：按按钮开门

下面五步做出“按下按钮，门才打开”，熟悉以后其他节点的用法都差不多。

1. 复制一份 `kit/blank_level.tscn` 并打开。
2. 按上一节的方法用 `CSGBox3D` 搭一面墙，再用一个 Subtraction 方块挖出一个 1.2 米宽、2.2 米高的门洞。
3. 添加一个 `Door` 节点。它的原点是门轴，在门的左下角，所以把它移到门洞的左下角，Size 填 (1.2, 2.2, 0.1)。再取消勾选 Player Can Use，这样玩家就不能直接按 E 开门了。
4. 添加一个 `PushButton` 节点，贴在门洞旁边的墙上，转一下让它的正面（-Z 方向）朝着玩家走过来的那一边。在检查器的 Targets 里点“添加元素”，把场景树里的 Door 拖到新出现的格子上，Action 保持 Toggle。
5. 按 F6 运行，走到按钮前按 E，门就会打开，再按一次关上。

想换个玩法时，只要换掉第 4 步的节点：用 `PressurePlate` 就是“搬够重的东西压上去才开门”，用 `Trigger` 就是“走到某个地方门自动打开”，用 `Valve` 就是“按住转阀门，门慢慢升起来”（门的 Motion 要选 Slide，Slide Offset 设成 (0, 2.2, 0)）。没设好的地方，节点旁边会出现黄色感叹号提醒你。

## 环境声

每个区域放一段一直循环的背景声，场景会显得有生气得多。这不需要模板里的节点，用 Godot 自带的 `AudioStreamPlayer3D` 就行：把它放在房间中间，拖一段声音进去，勾选 Autoplay，再用 Max Distance 决定离多远就听不见。想要整个关卡都能听到的声音（比如风声），用 `AudioStreamPlayer`。

`kit/sounds` 里有三段已经设置好循环的环境声：`ambient_room.wav`（室内的低沉嗡嗡声）、`ambient_wind.wav`（风声）和 `ambient_water.wav`（水声和滴水声）。用自己的声音时，在“导入”面板里把 Loop Mode 设成 Forward，它才会循环播放。
