#!/usr/bin/env bash
# 本地构建（需要 macOS + Xcode + XcodeGen）
set -euo pipefail
cd "$(dirname "$0")/.."

command -v xcodegen >/dev/null || brew install xcodegen
xcodegen generate --spec project.yml

xcodebuild \
  -project FCL.xcodeproj \
  -scheme FCL \
  -configuration Debug \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build

APP=$(find build/DerivedData/Build/Products -maxdepth 3 -name 'FCL.app' -type d | head -1)
echo "APP=$APP"
du -sh "$APP"
