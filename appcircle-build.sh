#!/bin/bash
set -euo pipefail
export BUILD_DIR="$PWD"
export SWIFT_JOBS=4
xcodebuild -version
rm -rf Henge Monolith-TV Husk vphone
unzip -q Monolith-TV-0.1-source.zip
mv Monolith-TV Henge
git clone --depth 1 https://github.com/Leviidev/Husk.git Husk
git clone https://github.com/Lakr233/vphone-cli.git vphone
git -C vphone checkout d1c36fa89e09edab046482b6e88241f1f7288099
cd "$BUILD_DIR/Henge"
swiftc ios/Henge/TVOSInstallProfile.swift tests/test_tvos_install_profile.swift -o "$TMPDIR/tvos-profile-test"
"$TMPDIR/tvos-profile-test"
python3 tests/test_tvos_source.py
cd "$BUILD_DIR/vphone"
mkdir -p .build
xcodebuild -workspace VPhone.xcworkspace -scheme VPhone -configuration Debug \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/XcodeBundle -jobs 4 build
zsh VPhoneExecutable/VPhoneVirtualization/Build/ValidateBundle.sh .build/XcodeBundle/Build/Products/Debug/VPhone.bundle
brew install xcodegen meson ninja pkg-config
rustup target add aarch64-apple-ios || {
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
  source "$HOME/.cargo/env"
  rustup target add aarch64-apple-ios
}
cd "$BUILD_DIR/Husk"
bash scripts/fetch_sources.sh
bash scripts/build_ios.sh libffi glib libslirp
export PATH="$HOME/.cargo/bin:$PATH"
bash scripts/build_rppairing_ios.sh
export HUSK="$BUILD_DIR/Husk"
export IOS_DEPS="$BUILD_DIR/Husk/build/ios-arm64/sysroot"
cd "$BUILD_DIR/Henge"
zsh ios/scripts/fetch_deps.sh
zsh tools/build_ios_restore.sh
make ios-lib
export VPHONE_RESOURCES="$BUILD_DIR/vphone/.build/XcodeBundle/Build/Products/Debug/VPhone.bundle/Contents/Resources"
export HENGE_IPA_OUT="$BUILD_DIR/Monolith-TV.ipa"
export MONOLITH_REQUIRE_TV_RESOURCES=1
mkdir -p "$BUILD_DIR/shim/Foundation.framework/Headers"
printf '#pragma once\n' > "$BUILD_DIR/shim/Foundation.framework/Headers/NSURLHandle.h"
export BUILD_DIR
python3 - <<'PYEOF'
import pathlib, os
build_dir=os.environ['BUILD_DIR']
p=pathlib.Path('ios/scripts/package_ipa.sh')
s=p.read_text()
s=s.replace("CODE_SIGNING_ALLOWED=NO", f"ENABLE_EXPLICIT_MODULES=NO CLANG_ENABLE_EXPLICIT_MODULES=NO SWIFT_ENABLE_EXPLICIT_MODULES=NO SUPPORTS_MACCATALYST=NO FRAMEWORK_SEARCH_PATHS='$(inherited) {build_dir}/shim' OTHER_CFLAGS='$(inherited) -iframework {build_dir}/shim' OTHER_SWIFT_FLAGS='$(inherited) -Xcc -iframework -Xcc {build_dir}/shim' CODE_SIGNING_ALLOWED=NO")
s=s.replace('grep -E "error:|BUILD" "$DD.buildlog" | sort -u', 'grep -E "error:|BUILD" "$DD.buildlog" | sort -u; tail -n 120 "$DD.buildlog"')
p.write_text(s)
PYEOF
export BUILD_DIR
zsh ios/scripts/package_ipa.sh
ls -lh "$BUILD_DIR/Monolith-TV.ipa"
