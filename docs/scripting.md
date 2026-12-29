# 写代码扩展

[← 返回文档目录](README.md)

不写代码也能用完整个模板。如果你想写自己的脚本，让它和模板里的东西配合，这一篇讲节点之间约定的方法、碰撞层和项目的文件结构。

## 节点之间的约定

模板里的节点之间只靠几个简单的约定交流。你自己写的脚本只要有这些方法，就能和模板里的东西配合使用：

- `interact(player)`：玩家看着它按 E 时调用。可以再加 `get_interact_prompt()` 返回提示文字，加 `can_interact(player)` 决定现在能不能用。
- `activate()`、`deactivate()`、`toggle()`：按钮、触发区和演出发送动作时调用。
- `apply_damage(amount, at, direction, from_explosion)`：被砸、被敲或被炸时调用。
- `on_player_touch(player)`：玩家走路时碰到它就会调用，医疗包就是这样做的。
- `on_picked_up(player)`、`on_dropped(player)`：玩家把它拿起来、放下或扔出时调用。
- `set_open_amount(比例)`：阀门转动时调用，比例从 0 到 1。门就是靠它跟着阀门慢慢打开的，你的升降台、吊桥也可以用同样的方法接上阀门。

玩家身上也有几个方便调用的方法：`apply_damage(数值)` 扣血，`heal(数值)` 回血，`add_shake(强度)` 让镜头晃一下，`set_spawn(位置)` 改重生点。

## 碰撞层

| 层 | 名字 | 用途 |
| --- | --- | --- |
| 1 | World | 地面、墙、门、按钮等不会乱动的东西。 |
| 2 | Player | 玩家。梯子和触发区只检测这一层。 |
| 3 | Props | 物理道具和碎片。 |

## 文件结构

```
kit/
  core/         共用的小工具
  player/       玩家和屏幕界面
  interact/     道具、门、按钮、阀门、灯、梯子、压力板、跷跷板、触发区、存档点、水、室内区域
  destruction/  可破坏的板子、碎片和爆炸
  story/        演出序列、各种步骤和角色替身
  materials/    搭关卡用的网格材质
  prefabs/      设置好的常用物件，直接拖进场景
  sounds/       音效（都是用程序合成的原创音效）
demo/           示例关卡
docs/           详细说明文档和截图，Godot 不会导入它
kit/blank_level.tscn  空白关卡，复制一份就能开始做自己的关卡
```
