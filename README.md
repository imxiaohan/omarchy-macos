# omarchy-super-tab-switcher

**English below.**

给 Omarchy（Hyprland 0.57.x）加一个 macOS 风格的窗口切换器：**按 Super+Tab，松手就切到下一个窗口**；按住 Super 多敲几下 Tab 往后翻（Shift+Tab 往回），松开 Super 确认，Esc 取消。

| 一下松手 | 按住浏览 |
|---|---|
| 按 Super+Tab → 直接切到下一个窗口 | 按住 Super，Tab / Shift+Tab / ← → 翻，松开 Super 确认 |

所有工作区的窗口铺成**一条横向条**（当前工作区在最前，其余按桌面布局顺序），不再像 Alt-Tab 那样按使用顺序排。效果基于 [hyprswitch](https://github.com/egnrse/hyprswitch) 6.1.1 的补丁版。

## 安装

```bash
git clone https://github.com/imxiaohan/omarchy-super-tab-switcher
cd omarchy-super-tab-switcher && ./install.sh
```

或者不 clone：

```bash
curl -fsSL https://raw.githubusercontent.com/imxiaohan/omarchy-super-tab-switcher/main/install.sh -o /tmp/sts-install.sh
# 把仓库其余文件一起下下来再跑（脚本需要同目录的 hypr/ 和 hyprswitch/）
```

脚本会：把补丁版 hyprswitch 装到 `~/.local/bin`（优先从 GitHub Releases 下载预编译的二进制，版本不对或下不到就本地编译，需要 rust + gtk4）；把 Lua 模块装到 `~/.config/hypr/super-tab-switcher.lua`；在 `~/.config/hypr/hyprland.lua` 里加一行 `require("hypr.super-tab-switcher")`（改前备份）；写入 `~/.config/hyprswitch/style.css`（你改过的话会保留，`--force-css` 才覆盖）；重载 Hyprland 并启动守护进程——**不用重新登录**。

其他选项：`--build` 本地编译、`--no-binary` 不碰二进制、`--uninstall` 拆掉按键和模块（保留二进制和样式）、`--purge` 全删。

## 它做了什么

- 替换 Omarchy 默认的 Super+Tab（下一工作区）/ Super+Shift+Tab（上一工作区）。
- 用 Hyprland **submap** 做切换条打开时的模态键盘，静态定义、随配置重载，不会在 Hyprland 里累积。
- 松开 Super 的确认走**主 keymap 里的全局 release bind**（`transparent` / `ignore_mods` / `non_consuming`），在 Hyprland 0.56 和 0.57 下都可靠，细节见模块注释。
- 守护进程由模块通过 `o.launch_on_start` 注册开机启动；切换条图层自动加模糊规则。

## 为什么要打补丁，而不是直接用 AUR 的 hyprswitch

AUR 的 `hyprswitch` 6.x 已经支持 Hyprland 0.57，但上游**至今没有把 `gui --submap <name>` 接进 CLI**（`SubmapInfo` 结构体定义了却没挂到 `gui` 子命令上，upstream main 亦然）。本项目的切换条靠它激活 Hyprland 配置里静态定义的 submap。退回上游的动态模式（`--mod-key SUPER --key tab`）有两个代价：每打开一次会向 Hyprland 运行时注入约 25 条 binds 且关闭后不清理；切换条的外观也不同。

所以这里维护一组针对上游 6.1.1 的补丁，源码在 [hyprswitch-hyprland-0.56](https://github.com/imxiaohan/hyprswitch-hyprland-0.56) 仓库的 `hyprland-0.57` 分支：

| 补丁 | 作用 |
|---|---|
| `cli: wire up gui --submap <name>` | 接通 `--submap`，`--mod-key/--key` 变为可选 |
| `Render --ignore-workspaces as one flat strip` | `--ignore-workspaces` 渲染成一条横向条，按桌面顺序排，标题在图标下方 |
| `flat strip: hide clients that fail the filters` | 被过滤掉的窗口直接不显示，而不是灰着 |
| `gui: full-screen transparent backdrop, click outside to cancel` | 全屏透明背景，点横条外取消（需要给 hyprswitch 的 layer rule 加 `ignore_alpha`） |

## 注意

- 只支持 **Omarchy + Hyprland 0.57.x**。Hyprland 0.56.x 请用本仓库 0.56 时期的 tag（基于补丁版 hyprswitch 5.0.0）。
- **守护进程必须用绝对路径拉起**（`~/.local/bin/hyprswitch`）：PATH 里 `/usr/bin` 排在前面，裸的 `hyprswitch` 会跑到 AUR 那份未打补丁的。模块里的 `o.launch_on_start` 已经是绝对路径。
- `omarchy refresh hyprland` 会把 `hyprland.lua` 重置回模板，那行 `require` 会丢——重跑一次 `./install.sh` 即可。
- 补丁版二进制针对 Arch（Omarchy）构建。

## 仓库结构

```
hypr/super-tab-switcher.lua              Hyprland 模块（按键、submap、守护进程自启、模糊规则）
hyprswitch/style.css                     切换条外观（GTK4 CSS），可自行修改
hyprswitch/hyprswitch-v6.1.1-hyprland-0.57.patch   对上游 hyprswitch v6.1.1 的补丁（当前）
hyprswitch/hyprswitch-v5.0.0-hyprland-0.56.patch   对上游 hyprswitch v5.0.0 的补丁（0.56 时期，保留）
install.sh                               安装 / 更新 / 卸载
PKGBUILD                                 可选：把补丁版做成 pacman 包
```

## 许可

MIT。补丁修改的 hyprswitch 本身也是 MIT。

---

# English

A macOS-style window switcher for **Omarchy on Hyprland 0.57.x**: tap **Super+Tab and let go** to switch to the next window; hold Super and tap Tab / Shift+Tab (or ←/→) to browse, release Super to confirm, Esc to cancel. Every window from every workspace is laid out as one flat horizontal strip in desktop order. Built on a patched [hyprswitch](https://github.com/egnrse/hyprswitch) 6.1.1.

```bash
git clone https://github.com/imxiaohan/omarchy-super-tab-switcher && cd omarchy-super-tab-switcher && ./install.sh
```

Idempotent; re-run to update. `--uninstall` removes the keybinds and module, `--purge` removes everything. It replaces Omarchy's Super+Tab / Super+Shift+Tab (next / previous workspace). After `omarchy refresh hyprland`, re-run `install.sh` to restore the `require` line in `hyprland.lua`. MIT license.

**Why patched, not the AUR package:** upstream 6.x runs on Hyprland 0.57 but still never wired `gui --submap <name>` into its CLI, which this switcher relies on to activate a submap defined statically in the Hyprland config. The upstream dynamic mode leaks about 25 runtime binds per open and looks different. The patch set lives in the `hyprland-0.57` branch of [hyprswitch-hyprland-0.56](https://github.com/imxiaohan/hyprswitch-hyprland-0.56). For Hyprland 0.56.x use this repo's 0.56-era tag. Always start the daemon by absolute path (`~/.local/bin/hyprswitch`): `/usr/bin` comes first in PATH and holds the unpatched AUR build.
