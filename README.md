# UltimateR6Movement

终极 R6 运动系统（客户端版）+ 16 个动画 JSON。

## 使用

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Jskfhggjxu/UltimateR6Movement/main/UltimateR6Movement.release.luau"))()
```

首次运行会自动把本仓库里的 16 个动画 JSON 下载到
`/storage/emulated/0/Delta/Workspace/ToryAssets/UltimateR6Movement/`（`CONFIG.AssetBaseURL` 已指向本仓库 raw 地址）。

## 文件

- `UltimateR6Movement.release.luau` — 发布版（无注释、无打印；已内置 reanimate，加载完系统后自动启动）
- `01_CrouchIdle.json` … `16_LandNormal.json` — 16 个动画（KeyframeSequence 转 JSON，脚本自己的播放器播放）

## 动画 JSON 对照表

Ultimate R6 Movement System 的 16 个动画，由 KeyframeSequence 的 rbxm 转成脚本可直接播放的 JSON。

| 文件 | 用途 | 对应原动画 ID |
| --- | --- | --- |
| 01_CrouchIdle.json | 蹲下待机 | 99310824682831 |
| 02_CrouchWalk.json | 蹲着走 | 75389389155590 |
| 03_CrouchToCrawl.json | 蹲 -> 爬 | 112601350268211 |
| 04_CrawlIdle.json | 爬行待机 | 73311533107544 |
| 05_CrawlWalk.json | 爬行移动 | 95112663243010 |
| 06_CrawlToCrouch.json | 爬 -> 蹲 | 83587230625164 |
| 07_Idle.json | 待机 | 77181920794051 |
| 08_Walk.json | 走 | 125038208630708 |
| 09_Run.json | 跑 | 96383664079896 |
| 10_Climb.json | 爬梯 | 132969691712833 |
| 11_Fall.json | 下落 | 71277689201143 |
| 12_Jump.json | 跳 | 123602498784037 |
| 13_Sit.json | 坐 | 178130996 |
| 14_FallLong.json | 长坠落 | 139926249685852 |
| 15_LandSmall.json | 短落地 | 106589219571750 |
| 16_LandNormal.json | 普通落地 | 87548732833386 |

用法：脚本里的 `CONFIG.AssetBaseURL` 指向本仓库的 raw 地址，首次运行时缺失的 JSON 会自动下载到执行器
Workspace 的 `ToryAssets/UltimateR6Movement/` 目录。
