# omarchy-macos

**English below.**

把 Omarchy 用出 macOS 的手感：**Cmd / Option 键位、Super+Tab 窗口切换器、macOS 式 Dock、三指手势、Caps Lock 切中文、自然滚动**——同时保留 Omarchy 自己的东西：平铺窗口管理、主题系统、bar、`omarchy` 命令和安装器。

这个仓库就是本机的全部自定义配置。重装系统或换一台机器，装好 Omarchy 之后 `git clone` 下来跑一次 `./install.sh`，一切回来，不用重新登录。

## 你会得到什么

| macOS 上的习惯 | 这里怎么做 |
|---|---|
| **Cmd 就是 Alt 键**（空格旁那个），Win 键变成 Option | `input.lua` 用 `altwin:swap_alt_win` 对调；`macos-keys.lua` 把 Cmd+键截下来，按焦点窗口重发成 Linux 等价键（终端里是 Ctrl+Shift+键） |
| Cmd+Q / W / M / H、Cmd+1..9 切标签、Cmd+Shift+3/4/5 截图、Cmd+[ ] 前进后退、Cmd+Option+← → 切标签、Cmd+方向键行首行尾、Option+方向键按词跳 | `macos-keys.lua`（255 行，按浏览器 / 终端 / 其他窗口分别处理） |
| **Cmd+Tab**：一下松手切到下一个窗口，按住翻，Esc 取消 | `super-tab-switcher.lua` + 补丁版 hyprswitch，见下 |
| **Dock**：固定应用、应用启动器、可拖动 | `tango.dock`（Omarchy 自带 dock 的克隆，约 570 行改动：全屏启动器加模糊、卸载时不关启动器、窗口拖动预览等） |
| **三指左右滑切 Space**，三指上滑 Exposé，四指下滑启动器 | `input.lua` 的手势 + 补丁版 hyprswitch 的 `--ignore-workspaces` 扁平条 |
| **Caps Lock 切中英文**，Shift+Caps 才是大写锁 | `xkb/` 自定义符号 + `fcitx5/config` 把触发键设为 Zenkaku_Hankaku + rime 关掉 Shift 切换 |
| 触控板曲线、自然滚动 | `input.lua` 里按设备（MX Anywhere 3、ELAN 触控板）分别配置 |
| 菜单栏时钟、天气、电源 | `shell.json` 的 bar 布局（5 个时区、天气、`tango.power` 电源小组件） |

## 安装

```bash
git clone https://github.com/imxiaohan/omarchy-macos
cd omarchy-macos && ./install.sh
```

`install.sh` 会：

1. 装补丁版 hyprswitch 到 `~/.local/bin`（优先从 GitHub Releases 下载预编译的二进制，只做了 x86_64；下不到或版本不对就本地编译，需要 rust + gtk4 + gtk4-layer-shell）
2. 把 `hypr/` `omarchy/` `xkb/` `fcitx5/` 里的文件复制到位；**和现场不同的文件先备份**到 `~/.local/state/omarchy-macos/backups/<时间>/`
3. 把 `omarchy/plugins/tango.dock`、`tango.power` **符号链接**到 `~/.config/omarchy/plugins/`
4. 按实际改了什么来决定重载什么：Hyprland reload（并检查 `configerrors`）、重启守护进程、shell 重载插件、重启 fcitx5
5. 验证 Super+Tab 的 submap、确认键都在 `hyprctl binds` 里

可以反复跑。选项：`--build` 本地编译、`--no-binary` 不碰二进制、`--no-reload` 只动文件不重载、`--force-css` 覆盖你改过的切换条样式、`--uninstall` 拆掉、`--purge` 全删（包括 fcitx5 的 profile）。

### 新机器上还需要手动做的

`install.sh` 只管仓库里的文件。下面这些是 Omarchy 的状态或软件包，照着敲一遍：

```bash
omarchy pkg add fcitx5-rime fcitx5-chinese-addons fcitx5-gtk   # 输入法
omarchy pkg aur add rime-ice-pinyin-git                        # 雾凇拼音（AUR），fcitx5/rime/default.custom.yaml 依赖它
omarchy theme set "Tokyo Night"                                 # 任意主题；用 Ethereal 时把仓库里的壁纸设回去：
omarchy theme bg set ~/.config/omarchy/backgrounds/Ethereal/unsplash-1531366936337-aurora-lake.jpg
omarchy default agent agy                                       # 默认 coding agent
omarchy default dictation superwhisper                          # Superwhisper 另装；tray 里的 superwhisper-panel 由它自己提供
omarchy webapp install "YouTube" https://youtube.com <icon-url> # Dock 固定项引用了 YouTube、X 这两个 web app
omarchy hyprland monitor scaling --monitor eDP-2 1.25           # 或改 hypr/monitors.lua（现在是 eDP-2 1.25 + GDK_SCALE=1）
```

`hypr/input.lua` 里写死了两台设备名（`logitech-mx-anywhere-3`、`ven_04f3:00-04f3:328f-touchpad`），别的机器上不匹配只是不生效，不会报错。

## 改了配置之后怎么同步

| 你改了哪 | 做什么 |
|---|---|
| 仓库里的文件 | `./install.sh` 推到机器 |
| 机器上的文件：`omarchy bar put …`、`omarchy toggle …`、监控面板、直接编辑 `~/.config/…` | `./install.sh capture` 收回仓库，`git diff` 看一眼，提交 |
| 想知道两边差在哪 | `./install.sh status`（加 `--diff` 看内容），有差异时退出码 1 |

为什么是**复制 + 备份**而不是 GNU Stow 那样的全符号链接：Omarchy 自己会改写这些文件——`omarchy bar …` 写 `shell.json` 用的是 `mktemp` + `mv`，会把符号链接换成普通文件；`omarchy toggle …`、`omarchy setup keyboard` 会改 `looknfeel.lua`、`input.lua`。复制过去，`capture` 收回来，两边都不会悄悄脱钩。

插件目录反过来用符号链接：shell 只读它，而且仓库里一保存 QML，运行中的 shell 立即重载。

`omarchy refresh hyprland`（重置 `hyprland.lua`、`bindings`、`input`、`looknfeel`、`monitors`、`autostart`）或 `omarchy refresh shell` 之后，重跑 `./install.sh` 即可恢复。

## 卸载

`./install.sh --uninstall`：拆掉插件链接、切换器模块和 `macos-keys.lua`，停守护进程，`omarchy refresh hyprland` / `refresh shell` / `display text size reset` 回到 Omarchy 默认。保留二进制、样式、xkb、fcitx5、品牌文字、壁纸和 hook——`--purge` 连这些一起删。

## 为什么 hyprswitch 要打补丁，而不是直接用 AUR 的

AUR 的 `hyprswitch` 6.x 已经支持 Hyprland 0.57，但上游**至今没有把 `gui --submap <name>` 接进 CLI**（`SubmapInfo` 结构体定义了却没挂到 `gui` 子命令上，upstream main 亦然）。切换条和三指上滑的 Exposé 都靠它激活 Hyprland 配置里**静态定义**的 submap。退回上游的动态模式（`--mod-key SUPER --key tab`）有两个代价：每打开一次会向 Hyprland 运行时注入约 25 条 binds 且关闭后不清理；切换条的外观也不同。

补丁以单文件形式维护在 `hyprswitch/`，安装脚本和 CI 都是 clone 上游 tag 后 `git apply`：

| 补丁 | 作用 |
|---|---|
| `cli: wire up gui --submap <name>` | 接通 `--submap`，`--mod-key/--key` 变为可选 |
| `Render --ignore-workspaces as one flat strip` | `--ignore-workspaces` 渲染成一条横向条，按桌面顺序排，标题在图标下方 |
| `flat strip: adapt to 6.1.1 address types` | 适配 6.1.1 的 `WorkspaceAddress` 等类型 |
| `flat strip: hide clients that fail the filters` | 被过滤掉的窗口直接不显示，而不是灰着 |
| `gui: full-screen transparent backdrop, click outside to cancel` | 全屏透明背景，点横条外取消（需要给 hyprswitch 的 layer rule 加 `ignore_alpha`） |

注意：**守护进程必须用绝对路径拉起**（`~/.local/bin/hyprswitch`）：PATH 里 `/usr/bin` 排在前面，裸的 `hyprswitch` 会跑到 AUR 那份未打补丁的。模块里的 `o.launch_on_start` 已经是绝对路径。

## 仓库结构

```
hypr/                              → ~/.config/hypr/
  hyprland.lua                       入口：关掉默认手势，加载下面所有模块
  macos-keys.lua                     Cmd / Option 键位
  super-tab-switcher.lua             Super+Tab 切换器（按键、submap、守护进程自启、模糊规则）
  bindings.lua                       Ctrl+Space 切输入法，去掉 Herdr 的两个绑定
  input.lua                          键盘对调、滚动曲线、三指 / 四指手势
  looknfeel.lua                      工作区切换动画、聚焦对比度、启动器模糊
  monitors.lua                       eDP-2 缩放 1.25、GDK_SCALE
  autostart.lua  hyprsunset.conf  xdph.conf
hyprswitch/                        → ~/.local/bin/hyprswitch、~/.config/hyprswitch/style.css
  hyprswitch-v6.1.1-hyprland-0.57.patch   对上游 v6.1.1 的补丁（当前）
  hyprswitch-v5.0.0-hyprland-0.56.patch   对上游 v5.0.0 的补丁（0.56 时期，保留）
  style.css                              切换条外观（GTK4 CSS），可自行修改
omarchy/                           → ~/.config/omarchy/
  shell.json  shell.toml               bar 布局、dock 固定项、idle；字号
  plugins/tango.dock/  tango.power/    符号链接进去
  hooks/theme-set.d/10-owe-sync         换主题时通知 owe 守护进程
  branding/  backgrounds/Ethereal/      品牌文字、壁纸
xkb/                               → ~/.config/xkb/        Caps Lock = Zenkaku_Hankaku
fcitx5/                            → ~/.config/fcitx5/ 和 ~/.local/share/fcitx5/rime/
install.sh                         install / status / capture / uninstall
PKGBUILD                           可选：把补丁版 hyprswitch 做成 pacman 包
.github/workflows/release.yml      推 v* tag 就在 Arch 容器里编译并挂到 Release
```

## 许可

MIT。`tango.dock` 和 `tango.power` 派生自 Omarchy 自带的 `omarchy.dock` / `omarchy.power`（MIT）。补丁修改的 hyprswitch 也是 MIT。

---

# English

**Omarchy with the muscle memory of a Mac.** The Alt key next to Space acts as Cmd and Win as Option; Cmd+key is re-sent to the focused app as its Linux equivalent. Super+Tab is a macOS-style window switcher, the dock is a fork of Omarchy's own with a fullscreen launcher and drag-to-move, three-finger swipes switch workspaces, three fingers up is an Exposé of the current workspace, Caps Lock toggles Chinese/English. Omarchy's own parts stay: tiling, themes, the bar, the `omarchy` commands.

This repository is the complete configuration of the machine it was made on. On a fresh Omarchy install:

```bash
git clone https://github.com/imxiaohan/omarchy-macos && cd omarchy-macos && ./install.sh
```

It installs the patched hyprswitch (prebuilt from GitHub Releases, or compiled from the patch in `hyprswitch/`), copies the Hyprland, shell, xkb and fcitx5 files into place (backing up any differing file first), links the `tango.*` shell plugins, reloads what changed and verifies the switcher's binds. Idempotent; re-run to update.

| Command | |
|---|---|
| `./install.sh` | Push the repository onto the machine |
| `./install.sh status [--diff]` | Compare the repository with the machine; exit 1 on drift |
| `./install.sh capture` | Copy the machine's versions of the managed files back into the repository |
| `./install.sh --uninstall` / `--purge` | Remove what this adds; purge also deletes the binary, CSS, xkb, fcitx5 profile, branding, background and hook |

Files are copied rather than symlinked because Omarchy rewrites them itself (`omarchy bar ...` replaces `shell.json` with `mv`; the toggles edit `input.lua` and `looknfeel.lua`), which would leave a symlink behind; the plugin directories are linked, so a QML edit in the checkout reloads at once. After `omarchy refresh hyprland` or `omarchy refresh shell`, run `./install.sh` again. See the Chinese section for the short list of `omarchy` commands a new machine still needs (input method packages, theme, default agent, web apps).

**Why patched, not the AUR package:** upstream hyprswitch 6.x runs on Hyprland 0.57 but never wired `gui --submap <name>` into its CLI, which the switcher and the Exposé gesture rely on to activate a submap defined statically in the Hyprland config; the upstream dynamic mode leaks about 25 runtime binds per open. Always start the daemon by absolute path (`~/.local/bin/hyprswitch`): `/usr/bin` holds the unpatched AUR build. Omarchy + Hyprland 0.57.x only. MIT license.
