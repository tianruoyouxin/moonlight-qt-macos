#!/bin/bash
# =========================================================================
# Moonlight-Qt macOS 一键构建 + DMG 打包脚本
# 用法:  bash scripts/build-macos-dmg.sh
# 要求:  Qt 6.8+ (通过 Qt 官方安装器或 Homebrew)
#         Xcode Command Line Tools
# =========================================================================

set -euo pipefail

# ---------- 可配置变量 ----------
QT_DIR="${QT_DIR:-/Users/tianruo/Qt/6.8.3/macos}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${PROJECT_DIR}/build-release"
DMG_NAME="Moonlight-$(date +%Y%m%d).dmg"
# --------------------------------

QMAKE="${QT_DIR}/bin/qmake"
MACDEPLOYQT="${QT_DIR}/bin/macdeployqt"

# 步骤 1: 检查工具
echo "=== [1/6] 检查工具链 ==="
if [ ! -f "$QMAKE" ]; then
    echo "错误: 未找到 qmake (期望路径: $QMAKE)"
    echo "请设置 QT_DIR 环境变量指向正确的 Qt 目录"
    exit 1
fi
if [ ! -f "$MACDEPLOYQT" ]; then
    echo "错误: 未找到 macdeployqt"
    exit 1
fi
echo "  qmake: $($QMAKE --version | head -1)"
echo "  Xcode: $(xcode-select -p)"

# 步骤 2: 初始化子模块
echo "=== [2/6] 初始化子模块 ==="
cd "$PROJECT_DIR"
git submodule update --init --recursive

# 步骤 3: qmake 生成 Makefile
echo "=== [3/6] qmake 生成 Makefile ==="
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"
"$QMAKE" "$PROJECT_DIR/moonlight-qt.pro" -config release

# 步骤 4: 并行编译
echo "=== [4/6] 编译 (并行) ==="
make -j"$(sysctl -n hw.ncpu)"

APP_PATH="$BUILD_DIR/app/Moonlight.app"
if [ ! -d "$APP_PATH" ]; then
    echo "错误: 编译产物 Moonlight.app 未生成"
    exit 1
fi
echo "  ✅ 编译成功: $APP_PATH"

# 步骤 5: macdeployqt 注入框架
echo "=== [5/6] macdeployqt 注入 Qt 框架 ==="
"$MACDEPLOYQT" "$APP_PATH" -qmldir="$PROJECT_DIR/app"

# 步骤 6: ad-hoc 签名（macdeployqt 修改 install name 后签名失效，需重签）
echo "=== [6/7] ad-hoc 代码签名 ==="
codesign --force --deep --sign - "$APP_PATH"
echo "  ✅ 签名完成: $APP_PATH"

# 步骤 7: 生成 DMG
echo "=== [7/7] 创建 DMG ==="
DMG_TMP="${BUILD_DIR}/dmg-tmp"
mkdir -p "$DMG_TMP"
cp -R "$APP_PATH" "$DMG_TMP/"
ln -s /Applications "$DMG_TMP/Applications"

if command -v create-dmg &>/dev/null; then
    echo "  ➜ 使用 create-dmg..."
    create-dmg --volname "Moonlight" \
               "$BUILD_DIR/$DMG_NAME" \
               "$DMG_TMP"
else
    echo "  ➜ 使用 hdiutil..."
    hdiutil create -volname "Moonlight" \
                   -srcfolder "$DMG_TMP" \
                   -ov -format UDZO \
                   "$BUILD_DIR/$DMG_NAME"
fi

rm -rf "$DMG_TMP"
echo ""
echo "============================================"
echo "  ✅ 全部完成!"
echo "  输出: $BUILD_DIR/$DMG_NAME"
echo "============================================"
