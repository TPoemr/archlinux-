# archlinux-

Arch Linux 个人配置脚本集。

## fcitx5 中文输入一键配置（GNOME + Wayland）

`install.sh` 用于在 **Arch Linux + GNOME 51+ + Wayland** 上一次性配好 fcitx5 中文输入，重装系统后可直接复用。

### 一键安装

```bash
git clone https://github.com/TPoemr/archlinux-.git
cd archlinux-
./install.sh
```

脚本会先用 `sudo` 安装依赖，然后写入配置。**执行完请注销并重新登录一次**，环境变量与 GNOME 扩展才会生效。

### 这套配置做了什么

- 安装 `fcitx5`、`fcitx5-chinese-addons`、`fcitx5-gtk`、`fcitx5-qt`、`fcitx5-configtool`
- 写入 `~/.config/environment.d/im.conf`（`GTK_IM_MODULE` / `QT_IM_MODULE` / `XMODIFIERS` 等）
- 写入 `~/.config/fcitx5/config` 与 `profile`：
  - 输入法组为 `[keyboard-us, pinyin]`，默认输入法 `pinyin`
  - **新窗口 / 新输入框默认中文**
  - **Shift 单键**与 **Ctrl+Space** 均可切换中英文
  - 各窗口独立记忆中英状态
- 安装 [kimpanel](https://github.com/wengxt/gnome-shell-extension-kimpanel) GNOME 扩展，并打补丁以兼容 GNOME 51（Mutter 51 删除了 `Meta.Backend.lock_layout_group` API）
- 若安装了 Microsoft Edge：写入**用户级** desktop 覆盖，改为 XWayland 启动（`--ozone-platform=x11`），让浏览器也能用 fcitx5 输入中文；系统自带的 desktop 文件不会被修改

### 为什么有这些"奇怪"的配置

这两个坑在 `install.sh` 的注释里也标了：

1. **输入法组必须至少有两个输入法**。fcitx5 的 `Instance::canTrigger()` 要求组内输入法数量 `> 1`，只有一个输入法时 Ctrl+Space / Shift 会被整体禁用。
2. **`DefaultIM` 不能是组内第 0 项**。fcitx5 的 `InputMethodGroup::setDefaultInputMethod()` 会在默认输入法等于第一项时静默改成第二项。所以必须是：
   - `Items/0 = keyboard-us`（非激活状态）
   - `Items/1 = pinyin`
   - `DefaultIM = pinyin`

### 验证

```bash
# 切换键是否生效：应能在 1（英文）与 2（中文）之间来回变化
fcitx5-remote -t

# 完整诊断
fcitx5-diagnose
```

在任意输入框里：默认打拼音出候选；轻按 Shift 切英文，再按回中文。

### 需要重新登录的场景

- 首次执行脚本后
- 修改了 `~/.config/environment.d/im.conf`

### Edge 说明

Edge 默认运行在 Wayland 原生模式，**不连接 fcitx5**；脚本通过用户级 desktop 覆盖让它走 XWayland。修改后必须让 Edge **完全退出（包括后台进程）**再重新打开才会生效。

如果不想让 Edge 走 XWayland，删除以下文件即可恢复原状：

```bash
rm ~/.local/share/applications/microsoft-edge.desktop
```

### 文件与备份

脚本会修改：

| 文件 | 说明 |
|---|---|
| `~/.config/environment.d/im.conf` | 输入法环境变量 |
| `~/.config/fcitx5/config` | fcitx5 全局配置（旧文件备份为 `.bak-时间戳`） |
| `~/.config/fcitx5/profile` | 输入法组配置（旧文件备份为 `.bak-时间戳`） |
| `~/.local/share/gnome-shell/extensions/kimpanel@kde.org/` | kimpanel 扩展（`extension.js` 备份为 `.bak-时间戳`） |
| `~/.local/share/applications/microsoft-edge.desktop` | Edge XWayland 启动覆盖 |
| `~/.local/share/applications/msedge-*.desktop` | Edge PWA 快捷方式（如有） |

脚本可重复执行，已有配置会先备份。

## License

[MIT](LICENSE)
