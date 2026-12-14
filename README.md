# FPS Demo

Godot 4.7 的三渲二 FPS 原型。40×40 场地、能推的木箱、会在场地里随机巡逻的 Mixamo 骨骼 NPC、
卡通着色 + 反向壳描边。全部资产由脚本生成或用现成免费模型，没有手捏网格。

![preview](art_src/screenshots/preview.png)

## 快速开始

引擎版本 **Godot 4.7.2 stable**（`project.godot` 的 features 是 4.7，低版本打不开）。

```bash
# 编辑器
godot --path .

# 直接跑（入口场景 res://main.tscn）
godot --path . res://main.tscn
```

操作：`WASD` 移动 · `空格` 跳 · `鼠标` 转视角 · `左键` 射击 · `Esc` 释放鼠标（再点左键抓回来）。

射击打中木箱会推它，打中 NPC 会把它撞得踉跄一下；打墙和树不算命中。

## 目录结构

```
.
├── main.tscn / main.gd         入口场景（装配层）：环境光 + 太阳 + 关卡 + 玩家 + HUD
├── project.godot
│
├── actors/                     游戏实体：场景、脚本、模型同放一个目录
│   ├── player/                 player.tscn  player.gd（移动/鼠标视角/射线射击）
│   ├── npc/                    npc.tscn  npc.gd  t_pose.fbx  walking.fbx  walk.res
│   └── props/                  box.tscn  box.gd  crate.tscn  tree.tscn  tree.glb
│
├── world/                      关卡层
│   ├── level_01.tscn           关卡内容：场地、围墙、掩体、木箱、树、3 个 NPC、导航
│   └── nav.gd                  NavigationRegion3D 运行时烘焙导航网格
│
├── ui/                         hud.tscn  hud.gd（操作提示 / 准星 / 命中数）
│
├── materials/                  8 个 .tres，全局共享（toon_grass/stone/wood/trunk/foliage/dark + npc）
├── shaders/                    toon.gdshader（二值光照）  outline.gdshader（反向壳描边）
│
├── dev/                        开发期场景，正式导出时要排除
│   ├── check.tscn / check.gd   自检：节点数、落地、NPC 动画+位移、射击命中
│   ├── shot.tscn / shot.gd     渲染一帧存 user://shot.png，用于肉眼比对画面
│   └── extract_walk.gd         一次性工具：从 walking.fbx 抽动画存 walk.res
│
└── art_src/                    美术源文件，含 .gdignore（引擎不导入）
    ├── tree.py                 低多边形树的 Blender 生成脚本 → actors/props/tree.glb
    ├── stickman.py             旧火柴人生成脚本（已停用，仅存档管线做法）
    └── screenshots/            调试图与预览图
```

## 为什么这么分

三条规则，新文件按这个判断放哪：

1. **有形态的东西进 `actors/<角色>/`，场景 + 脚本 + 模型放同一个目录。**
   这是官方 `godot-demo-projects/3d/platformer` 的做法（`player/` 里同时躺着 `player.tscn`、
   `player.gd`、`player.glb`、音效）。好处是删一个角色就删一个目录，不会漏掉脚本。
   不要建 `scripts/` 和 `models/` 这种按文件类型分的顶层目录。
2. **只有关卡内容进 `world/`。** 加掩体、挪树、加 NPC 都改 `level_01.tscn`，
   不要往 `main.tscn` 里塞 —— 入口场景只负责装配，装配逻辑在 `main.gd` 里就三行。
3. **运行时用不到的东西一律别放 `res://` 根下。** 开发期场景进 `dev/`，
   Blender 源文件和调试图进 `art_src/`（有 `.gdignore`，引擎连导入都不会碰）。

另外：`materials/` 和 `shaders/` 故意留在根层而不是塞进 `actors/`，因为它们是跨实体共享的
（草和石材质被 8 个 box 实例共用，两个着色器被全部 8 个材质共用）。共享资源按类型归堆，
专属资源跟着实体走。

## 场景职责

| 场景 | 负责 | 不负责 |
| --- | --- | --- |
| `main.tscn` | 天空/雾/色调映射、平行光、装配关卡拉玩家拉 HUD | 任何关卡内容 |
| `world/level_01.tscn` | 场地几何、掩体、木箱、树、NPC 摆位、导航区域 | 玩家、HUD、光照环境 |
| `actors/player/player.tscn` | 移动、视角、射击，命中时发 `hit_rigidbody(total)` | 显示命中数（HUD 的事） |
| `actors/npc/npc.tscn` | 导航随机巡逻、被击退、走路动画 | 导航网格烘焙（`nav.gd` 的事） |
| `ui/hud.tscn` | 文本与准星，只暴露 `set_hits(n)` | 统计命中数（玩家的事） |

跨场景通信只走信号，不写 `get_node("../../..")` 这种深路径。

## 自检

改完东西先跑这个，比开编辑器点一遍快，也能挂 CI：

```bash
godot --headless --path . res://dev/check.tscn
```

正常输出（数值允许小幅浮动，但结构量必须一致）：

```
NAV baked polygons=102
CHECK statics=14 crates=4 npcs=3 npc_meshes=2 cam=true
CHECK player_y=0.90 on_floor=true
CHECK npc_anim=walk playing=true bone=55
CHECK npc_moved=3.00 npc_bone_delta=0.1950 npc_upright=0.00
CHECK crate_vel=1.81 hits=1
CHECK hud_text_has_hit=true
```

- `statics=14` = 8 个 box 实例（地面 + 4 墙 + 3 掩体）+ 6 棵树。加掩体就要同步改期望值。
- `npc_moved` 和 `npc_bone_delta` 是分开的：NPC 站住不动、以及动画没在播，是两种不同的故障。
- 想看图：`godot --path . res://dev/shot.tscn`（`--headless` 出不了图，必须真窗口）。

## 美术管线

树由脚本生成，改完形状重新跑一遍，然后**必须重新导入**：

```bash
blender -b -P art_src/tree.py                     # → actors/props/tree.glb
godot --headless --path . --import                # 不跑这步读的是 .godot 里的旧缓存
```

`tree.py` 有两处约定不能破：面槽 0 = 树干、面槽 1 = 树冠（`tree.tscn` 按槽位挂材质）；
树冠额外把角度加权平均法线写进顶点色 `COLOR`，描边壳靠它外扩，删了剪影就断成虚线。

NPC 的两个 FBX 是 Mixamo 同一套骨骼，不需要重定向。`walk.res` 是从 `walking.fbx` 抽出来的
独立 Animation 资源，这样 `npc.tscn` 静态引用它就够了，不用在运行时去摸 FBX 里的 AnimationPlayer：

```bash
godot --headless --path . -s dev/extract_walk.gd   # → actors/npc/walk.res
```

## 已知的坑（改之前务必看一眼）

- **导航首次同步前查询会静默返回零向量。** 必须等 `NavigationServer3D.map_get_iteration_id(map) > 0`
  再取目标，否则 NPC 目标恒为 `(0,0,0)`，原地定死且不报错。
- **`agent.is_navigation_finished()` 在路径还没算出来的帧也返回 `true`。** 用它判断到点会每帧重选目标，
  NPC 原地抽搐。自己记目标点做距离判定。
- **`box.gd` 的 BoxShape3D / BoxMesh 必须 `resource_local_to_scene = true`**，否则所有实例共用一份 shape，
  改一个尺寸全场一起变。
- **别往 `res://` 写运行期文件。** 会触发资源重导入，制造「资源加载中被改写」一类怪错；截图一律写 `user://`。
- **glb 根节点是 Node3D，网格在子节点上。** 材质覆盖要写在子节点（`Model/Tree`），写根节点不生效也不报错。

## 当前进度

`v0.0.1` 打的是「NPC 巡逻系统」。仓库没有 remote，tag 只在本地。
