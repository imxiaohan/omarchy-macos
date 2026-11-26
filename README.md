# omarchy-super-tab-switcher

**English below.**

给 Omarchy（Hyprland 0.56.x）加一个 macOS 风格的窗口切换器：**按 Super+Tab，松手就切到下一个窗口**；按住 Super 多敲几下 Tab 往后翻（Shift+Tab 往回），松开 Super 确认，Esc 取消。

| 一下松手 | 按住浏览 |
|---|---|
| 按 Super+Tab → 直接切到下一个窗口 | 按住 Super，Tab / Shift+Tab / ← → 翻，松开 Super 确认 |

所有工作区的窗口铺成**一条横向条**（当前工作区在最前，其余按桌面布局顺序），不再像 Alt-Tab 那样按使用顺序排。效果基于 [hyprswitch](https://github.com/egnrse/hyprswitch) 5.0.0 的补丁版。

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

脚本会：下载预编译的补丁版 hyprswitch 到 `~/.local/bin`（下不到就本地编译，需要 rust + gtk4）；把 Lua 模块装到 `~/.config/hypr/super-tab-switcher.lua`；在 `~/.config/hypr/hyprland.lua` 里加一行 `require("hypr.super-tab-switcher")`（改前备份）；写入 `~/.config/hyprswitch/style.css`（你改过的话会保留，`--force-css` 才覆盖）；重载 Hyprland 并启动守护进程——**不用重新登录**。

其他选项：`--build` 本地编译、`--no-binary` 不碰二进制、`--uninstall` 拆掉按键和模块（保留二进制和样式）、`--purge` 全删。

## 它做了什么

- 替换 Omarchy 默认的 Super+Tab（下一工作区）/ Super+Shift+Tab（上一工作区）。
- 用 Hyprland **submap** 做切换条打开时的模态键盘，静态定义、随配置重载，不会在 Hyprland 里累积。
- 松开 Super 的确认走**主 keymap 里的全局 release bind**（`transparent` / `ignore_mods` / `non_consuming`），这是 Hyprland 0.56 下唯一可靠的做法，细节见模块注释。
- 守护进程由模块通过 `o.launch_on_start` 注册开机启动；切换条图层自动加模糊规则。

## 注意

- 只支持 **Omarchy + Hyprland 0.56.x**。AUR 的 hyprswitch 6.x 要求 Hyprland ≥ 0.57；到那时请改用 `omarchy pkg aur add hyprswitch`，本仓库会随之调整或归档。
- `omarchy refresh hyprland` 会把 `hyprland.lua` 重置回模板，那行 `require` 会丢——重跑一次 `./install.sh` 即可。
- 补丁版二进制针对 Arch（Omarchy）构建。

## 仓库结构

```
hypr/super-tab-switcher.lua    Hyprland 模块（按键、submap、守护进程自启、模糊规则）
hyprswitch/style.css           切换条外观（GTK4 CSS），可自行修改
hyprswitch/*.patch             对上游 hyprswitch v5.0.0 的补丁
install.sh                     安装 / 更新 / 卸载
PKGBUILD                       可选：把补丁版做成 pacman 包
```

## 许可

MIT。补丁修改的 hyprswitch 本身也是 MIT。

---

# English

A macOS-style window switcher for **Omarchy on Hyprland 0.56.x**: tap **Super+Tab and let go** to switch to the next window; hold Super and tap Tab / Shift+Tab (or ←/→) to browse, release Super to confirm, Esc to cancel. Every window from every workspace is laid out as one flat horizontal strip in desktop order. Built on a patched [hyprswitch](https://github.com/egnrse/hyprswitch) 5.0.0 (the AUR 6.x needs Hyprland ≥ 0.57).

```bash
git clone https://github.com/imxiaohan/omarchy-super-tab-switcher && cd omarchy-super-tab-switcher && ./install.sh
```

Idempotent; re-run to update. `--uninstall` removes the keybinds and module, `--purge` removes everything. It replaces Omarchy's Super+Tab / Super+Shift+Tab (next / previous workspace). After `omarchy refresh hyprland`, re-run `install.sh` to restore the `require` line in `hyprland.lua`. MIT license.
