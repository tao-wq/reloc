#!/usr/bin/env bash
# Reloc 源码 -> 未签名 IPA（需在 macOS 上运行）
# 用法：把本脚本放到 Reloc-1.0.7 目录（与 project.yml 同级），双击或 ./build-ipa.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

APP="Reloc"
VER="1.0.7"

echo "==> 环境检查"
command -v xcodebuild >/dev/null 2>&1 || {
  echo "[!] 没有找到 xcodebuild，请先安装 Xcode（App Store），再执行："
  echo "    sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
  exit 1
}
xcodebuild -version

echo
echo "==> [1/4] 准备工程"
if [ -f project.yml ] && command -v xcodegen >/dev/null 2>&1; then
  echo "    使用 XcodeGen 重新生成工程"
  xcodegen generate
else
  if [ -d "${APP}.xcodeproj" ]; then
    echo "    使用仓库内已有的 ${APP}.xcodeproj"
    echo "    （装了 XcodeGen 会更保险：brew install xcodegen）"
  else
    echo "[!] 既没有 project.yml 生成的工程，也没有 ${APP}.xcodeproj"
    exit 1
  fi
fi

echo
echo "==> [2/4] 编译 Release（不签名）"
rm -rf build
xcodebuild build \
  -project "${APP}.xcodeproj" \
  -target "$APP" \
  -configuration Release \
  -sdk iphoneos \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  -quiet 2>&1 | tail -n 30

echo
echo "==> [3/4] 定位产物"
APP_PATH="$(find . -type d -name "${APP}.app" -path "*Release-iphoneos*" -maxdepth 8 2>/dev/null | head -n 1)"
if [ -z "${APP_PATH}" ]; then
  echo "[!] 没找到 ${APP}.app，编译可能失败了，请把上面的报错发出来"
  exit 1
fi
echo "    $APP_PATH"

echo
echo "==> [4/4] 打包 Payload"
rm -rf build/Payload
mkdir -p build/Payload
ditto "$APP_PATH" "build/Payload/${APP}.app"
rm -f "build/${APP}-${VER}.ipa"
( cd build && zip -qry "${APP}-${VER}.ipa" Payload )

SIZE="$(du -h "build/${APP}-${VER}.ipa" | cut -f1)"
echo
echo "================================================"
echo " 生成完成：$(pwd)/build/${APP}-${VER}.ipa  (${SIZE})"
echo " Bundle ID : dev.reloc.ios"
echo " 版本      : ${VER}"
echo "================================================"
echo
echo "下一步（任选其一）："
echo "  · Sideloadly / AltStore / SideStore 签名后安装"
echo "  · Xcode 里配置自己的开发者证书直接 Run 到设备"
echo "  · 越狱/TrollStore 环境需另行注入 entitlements 后再签名"
echo
echo "注意：该应用是 MFi-v3 配件类工具，运行时会读取"
echo "      Reloc/Resources/MFi/certificate.p7b 与 identity.pk8，"
echo "      源码包里这两项为空（.gitkeep），缺少时定位注入功能不可用。"