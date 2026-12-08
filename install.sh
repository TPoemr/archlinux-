#!/usr/bin/env bash
# =============================================================================
# fcitx5 中文输入一键配置（Arch Linux + GNOME 51+ + Wayland）
#
# 功能:
#   1. 安装 fcitx5 / 拼音 / GTK+Qt 输入法模块 / 中文维基词库 / Rime
#   2. 写入输入法环境变量（~/.config/environment.d/im.conf）
#   3. 写入经过验证的 fcitx5 配置：
#        - 输入法组 [英文键盘, 拼音, 万象]，默认拼音
#        - 新窗口默认中文（ActiveByDefault=True）
#        - Ctrl+Space 与 Shift 单键均可切换中英文
#        - 开启云拼音（百度后端）与预测
#        - Ctrl+Alt+Space 在拼音 / 万象之间轮换
#   4. 下载并安装万象拼音（Rime）
#   5. 安装 kimpanel GNOME 扩展并打补丁（兼容 GNOME 51 删除的
#      Meta.Backend.lock_layout_group API）
#   6. 若安装了 Microsoft Edge，改为 XWayland 启动（否则 Wayland 原生模式
#      无法使用 fcitx5 输入中文）
#
# 用法:
#   ./install.sh
#
# 注意:
#   - 用普通用户运行，脚本内部用 sudo 安装软件包
#   - 执行后需要注销重新登录一次（environment.d 与扩展加载生效）
#   - 可重复执行；已有配置会先备份
# =============================================================================
set -euo pipefail

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m警告:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m错误:\033[0m %s\n' "$*" >&2; exit 1; }

if [ "$(id -u)" -eq 0 ]; then
    die "请用普通用户运行（脚本内部会用 sudo 安装软件包）"
fi
command -v pacman >/dev/null || die "只支持 Arch Linux（未找到 pacman）"
command -v sudo   >/dev/null || die "需要 sudo"

TS="$(date +%Y%m%d-%H%M%S)"

# 在 fcitx5 的 ini 风格配置中设置一个键，保留其它内容和注释
set_conf_key() {
    local file="$1" key="$2" value="$3"
    python3 - "$file" "$key" "$value" <<'PY'
import re
import sys

path, key, value = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    text = open(path, encoding="utf-8").read()
except FileNotFoundError:
    text = ""
pattern = re.compile(r"^#?\s*" + re.escape(key) + r"\s*=.*$", re.MULTILINE)
line = f"{key}={value}"
if pattern.search(text):
    text = pattern.sub(line, text, count=1)
else:
    if text and not text.endswith("\n"):
        text += "\n"
    text += line + "\n"
open(path, "w", encoding="utf-8").write(text)
PY
}

# -----------------------------------------------------------------------------
say "1/8 安装软件包"
sudo pacman -S --needed --noconfirm \
    fcitx5 fcitx5-configtool fcitx5-gtk fcitx5-qt fcitx5-chinese-addons \
    fcitx5-pinyin-zhwiki fcitx5-rime librime-data \
    git python

# -----------------------------------------------------------------------------
say "2/8 写入输入法环境变量"
mkdir -p "$HOME/.config/environment.d"
cat > "$HOME/.config/environment.d/im.conf" <<'EOF'
GTK_IM_MODULE=fcitx
QT_IM_MODULE=fcitx
QT_IM_MODULES=wayland;fcitx
XMODIFIERS=@im=fcitx
SDL_IM_MODULE=fcitx
GLFW_IM_MODULE=fcitx
EOF

# -----------------------------------------------------------------------------
say "3/8 停止正在运行的 fcitx5（避免退出时覆盖配置）"
if command -v fcitx5-remote >/dev/null && fcitx5-remote --check >/dev/null 2>&1; then
    fcitx5-remote -e >/dev/null 2>&1 || true
    for _ in $(seq 1 20); do
        pgrep -x fcitx5 >/dev/null || break
        sleep 0.25
    done
fi

FCITX_DIR="$HOME/.config/fcitx5"
mkdir -p "$FCITX_DIR/conf"
for f in config profile conf/pinyin.conf conf/cloudpinyin.conf; do
    if [ -f "$FCITX_DIR/$f" ]; then
        cp -a "$FCITX_DIR/$f" "$FCITX_DIR/$f.bak-$TS"
    fi
done

# -----------------------------------------------------------------------------
say "4/8 写入 fcitx5 配置"
cat > "$FCITX_DIR/config" <<'EOF'
# fcitx5 全局配置（由 install.sh 生成）
#
# 重要：profile 中输入法组的第 0 项必须是英文键盘，DefaultIM 必须是第 1 项的
# 拼音；否则 fcitx5 会静默把默认输入法改成键盘，导致 Ctrl+Space 切到英文。
[Hotkey]
EnumerateWithTriggerKeys=True
ConsumeRedundantActivateKeys=False
# 轮换输入法时跳过第一个（英文键盘），只在拼音/万象之间轮换
EnumerateSkipFirst=True
ModifierOnlyKeyTimeout=250

[Hotkey/TriggerKeys]
# Ctrl+空格 切换中英文（备用方式）
0=Control+space

[Hotkey/AltTriggerKeys]
# Shift 单键切换中英文（主用方式）
0=Shift_L

[Hotkey/EnumerateForwardKeys]
# 中文激活状态下，在拼音 / 万象之间轮换切换
0=Control+Alt+space

[Hotkey/EnumerateGroupForwardKeys]
0=Super+space

[Behavior]
# 新窗口 / 新输入框默认激活中文
ActiveByDefault=True
# 重新聚焦时不重置状态，各窗口记住自己的中英文状态
resetStateWhenFocusIn=No
# 各窗口独立记忆输入状态（枚举值只能是 All / Program / No）
ShareInputState=No
# 在程序中显示预编辑文本
PreeditEnabledByDefault=True
# 切换输入法时显示输入法信息
ShowInputMethodInformation=True
# 缺省每页候选词
DefaultPageSize=5
EOF

cat > "$FCITX_DIR/profile" <<'EOF'
[Groups/0]
# Group Name
Name=默认
# Layout
Default Layout=us
# Default Input Method
DefaultIM=pinyin

[Groups/0/Items/0]
# Name
Name=keyboard-us
# Layout
# Layout=

[Groups/0/Items/1]
# Name
Name=pinyin
# Layout
# Layout=

[Groups/0/Items/2]
# Name
Name=rime
# Layout
# Layout=

[GroupOrder]
0=默认
EOF

# 云拼音 + 预测（只改这几个键，保留其它已有设置）
set_conf_key "$FCITX_DIR/conf/pinyin.conf" CloudPinyinEnabled True
set_conf_key "$FCITX_DIR/conf/pinyin.conf" Prediction True
set_conf_key "$FCITX_DIR/conf/cloudpinyin.conf" Backend Baidu
set_conf_key "$FCITX_DIR/conf/cloudpinyin.conf" MinimumPinyinLength 4

# -----------------------------------------------------------------------------
say "5/8 安装万象拼音（Rime）"
RIME_DIR="$HOME/.local/share/fcitx5/rime"
if grep -qs 'wanxiang' "$RIME_DIR/default.yaml" 2>/dev/null; then
    say "已存在万象拼音配置，跳过下载"
else
    WANXIANG_VERSION="${WANXIANG_VERSION:-}"
    if [ -z "$WANXIANG_VERSION" ]; then
        WANXIANG_VERSION="$(curl -fsSI --max-time 20 \
            https://github.com/amzxyz/rime-wanxiang/releases/latest 2>/dev/null |
            awk -F/ 'tolower($1) ~ /^location:/ {gsub(/\r/, "", $NF); print $NF}' |
            tail -1 || true)"
        [ -n "$WANXIANG_VERSION" ] || WANXIANG_VERSION="v18.2.4"
    fi
    say "下载万象拼音 $WANXIANG_VERSION（约 25MB）..."
    wx_tmp="$(mktemp -d)"
    wx_url="https://github.com/amzxyz/rime-wanxiang/releases/download/${WANXIANG_VERSION}/rime-wanxiang-base.zip"
    if curl -fL --retry 3 --max-time 900 -o "$wx_tmp/wanxiang.zip" "$wx_url"; then
        mkdir -p "$RIME_DIR"
        if [ -f "$RIME_DIR/default.yaml" ]; then
            cp -a "$RIME_DIR/default.yaml" "$RIME_DIR/default.yaml.bak-$TS"
        fi
        python3 -m zipfile -e "$wx_tmp/wanxiang.zip" "$RIME_DIR"
        say "万象拼音已解压到 $RIME_DIR（首次切换到万象时需要部署，可能稍慢）"
    else
        warn "万象拼音下载失败（可手动安装或设置 WANXIANG_VERSION）；不影响拼音输入"
    fi
    rm -rf "$wx_tmp"
fi

# -----------------------------------------------------------------------------
say "6/8 安装 kimpanel 扩展并打补丁"
EXT_DIR="$HOME/.local/share/gnome-shell/extensions/kimpanel@kde.org"

if [ ! -f "$EXT_DIR/metadata.json" ]; then
    tmpdir="$(mktemp -d)"
    if git clone --depth 1 --quiet \
        https://github.com/wengxt/gnome-shell-extension-kimpanel.git \
        "$tmpdir/kimpanel"; then
        mkdir -p "$(dirname "$EXT_DIR")"
        rm -rf "$EXT_DIR"
        cp -a "$tmpdir/kimpanel/." "$EXT_DIR/"
        rm -rf "$EXT_DIR/.git"
    else
        rm -rf "$tmpdir"
        die "下载 kimpanel 扩展失败（需要网络）"
    fi
    rm -rf "$tmpdir"
    say "已下载 kimpanel 扩展"
fi

EXT_JS="$EXT_DIR/extension.js"
if [ -f "$EXT_JS" ]; then
    cp -a "$EXT_JS" "$EXT_JS.bak-$TS"
    python3 - "$EXT_JS" <<'PY'
import sys

path = sys.argv[1]
src = open(path, encoding="utf-8").read()
old = "global.backend.lock_layout_group(idx)"
new = ('(typeof global.backend.lock_layout_group === "function" '
       '&& global.backend.lock_layout_group(idx))')
if old in src and new not in src:
    open(path, "w", encoding="utf-8").write(src.replace(old, new))
    print("已打补丁：LockXkbGroup 在 GNOME 51+ 下安全跳过")
else:
    print("补丁已存在或无需修改")
PY
fi

# 确保扩展声明支持当前 GNOME Shell 版本
if [ -f "$EXT_DIR/metadata.json" ]; then
    shell_major="$(gnome-shell --version 2>/dev/null | awk '{print $3}' | cut -d. -f1 || true)"
    if [ -n "$shell_major" ]; then
        python3 - "$EXT_DIR/metadata.json" "$shell_major" <<'PY'
import json
import sys

path, version = sys.argv[1], sys.argv[2]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
versions = [str(v) for v in data.get("shell-version", [])]
if version not in versions:
    versions.append(version)
    data["shell-version"] = versions
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")
PY
    fi
fi

# 启用扩展（Wayland 下新扩展需要重新登录才会被 Shell 加载）
if command -v gnome-extensions >/dev/null; then
    gsettings set org.gnome.shell disable-user-extensions false 2>/dev/null || true
    if ! gnome-extensions enable kimpanel@kde.org 2>/dev/null; then
        python3 - <<'PY' 2>/dev/null || true
import ast
import subprocess

uuid = "kimpanel@kde.org"
out = subprocess.check_output(
    ["gsettings", "get", "org.gnome.shell", "enabled-extensions"],
    text=True,
).strip()
current = ast.literal_eval(out) if out else []
if uuid not in current:
    current.append(uuid)
    subprocess.check_call(
        ["gsettings", "set", "org.gnome.shell", "enabled-extensions", str(current)]
    )
PY
        warn "扩展已写入启用列表，重新登录后生效"
    fi
fi

# -----------------------------------------------------------------------------
say "7/8 配置 Microsoft Edge 使用 XWayland（如已安装）"
EDGE_SYS="/usr/share/applications/microsoft-edge.desktop"
if [ -f "$EDGE_SYS" ]; then
    mkdir -p "$HOME/.local/share/applications"
    python3 - "$EDGE_SYS" "$HOME/.local/share/applications/microsoft-edge.desktop" <<'PY'
import sys

src, dst = sys.argv[1], sys.argv[2]
lines = []
for line in open(src, encoding="utf-8").read().splitlines():
    if line.startswith("Exec=/usr/bin/microsoft-edge-stable") and \
            "--ozone-platform" not in line:
        line = line.replace(
            "Exec=/usr/bin/microsoft-edge-stable",
            "Exec=/usr/bin/microsoft-edge-stable --ozone-platform=x11",
            1,
        )
    lines.append(line)
open(dst, "w", encoding="utf-8").write("\n".join(lines) + "\n")
PY

    shopt -s nullglob
    for f in "$HOME"/.local/share/applications/msedge-*.desktop; do
        if grep -q '^Exec=/opt/microsoft/msedge/microsoft-edge' "$f" &&
           ! grep -q -- '--ozone-platform' "$f"; then
            sed -i 's|^Exec=/opt/microsoft/msedge/microsoft-edge |Exec=/opt/microsoft/msedge/microsoft-edge --ozone-platform=x11 |' "$f"
            say "已更新 PWA 快捷方式: $(basename "$f")"
        fi
    done
    shopt -u nullglob

    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
    if grep -q -- '--ozone-platform=x11' "$HOME/.local/share/applications/microsoft-edge.desktop"; then
        say "已写入 Edge 用户级启动覆盖（系统自带 desktop 文件未修改）"
    else
        warn "Edge 启动参数写入失败：desktop 文件格式可能已变化，请检查 $EDGE_SYS"
    fi
else
    say "未检测到 Microsoft Edge，跳过"
fi

# -----------------------------------------------------------------------------
say "8/8 启动 fcitx5 并导入当前会话环境"
export GTK_IM_MODULE=fcitx
export QT_IM_MODULE=fcitx
export QT_IM_MODULES="wayland;fcitx"
export XMODIFIERS=@im=fcitx
export SDL_IM_MODULE=fcitx
export GLFW_IM_MODULE=fcitx
systemctl --user import-environment \
    GTK_IM_MODULE QT_IM_MODULE QT_IM_MODULES XMODIFIERS \
    SDL_IM_MODULE GLFW_IM_MODULE 2>/dev/null || true

if ! pgrep -x fcitx5 >/dev/null; then
    setsid fcitx5 -d >/dev/null 2>&1 || true
    sleep 1
fi
if fcitx5-remote --check >/dev/null 2>&1; then
    say "fcitx5 已运行"
else
    warn "fcitx5 未能启动，请查看: journalctl --user -b | grep -i fcitx"
fi

printf '\n'
say "完成。接下来请："
printf '  1. 注销并重新登录一次（使 environment.d 与 GNOME 扩展生效）\n'
printf '  2. 打开任意输入框测试：默认应为中文；轻按 Shift 或 Ctrl+Space 切英文\n'
printf '  3. 中文状态下按 Ctrl+Alt+Space 在拼音 / 万象之间切换\n'
printf '  4. 首次切换到万象会自动部署词典，可能等待几秒\n'
printf '  5. 若使用 Edge，请完全退出（含后台进程）后重新打开\n'
printf '\n'
printf '验证方法：\n'
printf '  fcitx5-remote -t        # 应能在 1（英文）与 2（中文）之间切换\n'
printf '  fcitx5-remote -s rime   # 切到万象，再执行 fcitx5-remote -n 确认\n'
printf '  fcitx5-diagnose         # 完整诊断\n'
printf '\n'
printf '已备份原配置：%s/{config,profile,conf/*.conf}.bak-%s\n' "$FCITX_DIR" "$TS"
