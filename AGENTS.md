# AGENTS.md

AI Agent 本机执行手册。项目结构、开发约定和引擎问题见 `README.md`；本文只规定本机工具调用、任务执行和安全约束。

## 1. 工具环境

| 工具 | Git Bash 路径 |
|---|---|
| Godot Headless（默认） | `/c/Users/jiang/tools/godot/Godot_v4.7.2-stable_win64_console.exe` |
| Godot GUI | `/c/Users/jiang/tools/godot/Godot_v4.7.2-stable_win64.exe` |
| Blender | `/d/Program Files/Blender Foundation/Blender 5.2/blender.exe` |

```bash
GODOT=/c/Users/jiang/tools/godot/Godot_v4.7.2-stable_win64_console.exe
BLENDER="/d/Program Files/Blender Foundation/Blender 5.2/blender.exe"
```

- Godot 版本：`4.7.2.stable.official.ed1daf0bf`；项目要求 Godot 4.7，禁止使用低版本。
- 脚本任务必须使用 `_console.exe`，GUI 版本无法可靠获取 stdout。
- Blender 版本：5.2.3 LTS，已在 PATH 中，也可直接使用 `blender`。
- 路径包含空格时必须加引号。

## 2. 命令执行规则

**所有 Godot / Blender 长任务必须将完整输出重定向到日志文件，禁止直接通过管道处理进程输出。**

禁止：
```bash
godot ... 2>&1 | tail -40
```

标准执行模板：

```bash
timeout 120 "$GODOT" --headless --path . --import > /tmp/gd_import.log 2>&1
EXIT=$?
echo "EXIT=$EXIT"
tail -40 /tmp/gd_import.log
```

规则：
- 退出码必须立即保存，不能在原命令与 `$?` 之间插入其他命令。
- 不要使用 `| tail`、`| head`、`| grep` 等管道处理长任务输出。
- 默认超时 120 秒；特殊任务按下方命令模板设置，不要随意延长超时。
- 超时或退出码非 0 时，先检查日志和进程状态，不要直接重复执行。
- 长时间任务使用工具提供的后台执行和轮询能力，不要使用 `nohup`、`setsid` 或尾随 `&` 脱离进程管理。

## 3. 常用命令

全部在项目根目录 `E:\Data\godot\fps` 下执行。

```bash
# 资源导入：修改 GLB/FBX/PNG/材质后执行
timeout 120 "$GODOT" --headless --path . --import > /tmp/gd_import.log 2>&1
EXIT=$?; echo "EXIT=$EXIT"; tail -40 /tmp/gd_import.log

# 项目自检：修改后执行
timeout 120 "$GODOT" --headless --path . res://dev/check.tscn > /tmp/gd_check.log 2>&1
EXIT=$?; echo "EXIT=$EXIT"; tail -40 /tmp/gd_check.log

# 提取 walking.fbx 动画
timeout 120 "$GODOT" --headless --path . -s dev/extract_walk.gd > /tmp/gd_walk.log 2>&1
EXIT=$?; echo "EXIT=$EXIT"; tail -40 /tmp/gd_walk.log

# Blender 生成树模型
timeout 180 "$BLENDER" -b -P art_src/tree.py > /tmp/bl_tree.log 2>&1
EXIT=$?; echo "EXIT=$EXIT"; tail -40 /tmp/bl_tree.log
```

- Blender 生成或修改模型后，必须重新执行 Godot 资源导入。
- 自检结果的期望值和解释见 `README.md` 的「自检」章节。

## 4. 环境约束

- **GUI / Headless 互斥操作**：GUI 编辑器与无头进程共用 `.godot` 缓存。执行无头导入前，先检查是否有 GUI 实例；如果存在，询问用户，不要直接关闭或杀死进程。

  ```powershell
  Get-Process | Where-Object { $_.ProcessName -like "*odot*" } | Select Id,ProcessName,StartTime,CPU
  ```

- **资源缓存**：不要随意删除 `.godot`。仅在确认缓存损坏（例如资源存在却报 missing、UID 异常）时考虑重建，完成后必须重新导入。
- **截图**：`--headless` 无法生成图像。截图使用 GUI 窗口运行 `res://dev/shot.tscn`，产物写入 `user://shot.png`。
- **导入耗时**：`--import` 主要输出阶段进度，阶段之间静默十几秒属于正常现象，不应直接判断为卡死。
- **Defender**：`E:\Data\godot` 可考虑添加 Windows Defender 排除项，但需要用户手动操作，Agent 不得自行修改系统设置。

## 5. 故障排查

任务超时或执行异常时，按顺序检查：

1. 查看日志文件大小和修改时间，判断是否仍在写入。
2. 查看日志末尾，定位当前执行阶段及错误。
3. 检查 Godot / Blender 进程及 CPU 使用情况。
4. 检查是否有 GUI 编辑器占用 `.godot`。
5. 搜索 `ERROR:`、`SCRIPT ERROR:` 等错误，优先修复错误，不要盲目重试。
6. 排除上述问题后，再考虑资源缓存损坏。

进程检查示例：

```powershell
Get-Process | Where-Object { $_.ProcessName -like "*odot*" } | Select Id,ProcessName,StartTime,CPU
```

**安全底线：**
- 不要杀死用户可能正在使用的 GUI 编辑器。
- 不要随意删除 `.godot`。
- 不要向 `res://` 写入运行期文件；截图和中间产物写入 `user://` 或 `/tmp`。
- 不要脱离工具的进程管理机制启动后台任务。
- 不要仅凭日志表面无错误就宣称成功，必须检查实际退出码。