#!/bin/sh
# 배포 전 게이트 — 여기서 실패하면 DeployBar 가 아카이브를 만들지 않는다.
#
# 1) 단위 테스트(색 계산 · 변형 파생 · 색각 시뮬레이션 · 내보내기 · 팔레트 저장)
# 2) Release 빌드가 깨지지 않는지.
#
# ⚠️ CODE_SIGNING_ALLOWED=NO 로 빠르게 만들지 말 것.
#    entitlements(샌드박스 · 사용자 선택 파일 쓰기)가 빠지면 실제 배포 경로에서만 터지는 문제를 놓친다.
#
# -allowProvisioningUpdates: LeeoKit 의 iCloud(CloudKit) entitlement 때문에 앱 타깃은
#    Mac App Development 프로파일이 있어야 서명된다. 이 플래그가 없으면 Xcode 가 프로파일을
#    만들지 못해 "No profiles for 'com.leeo.TetraTint'" 로 빌드가 멈춘다(종료코드 65).
set -e
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"

# Xcode 계정 로그인이 풀려 있어도 서명되게 App Store Connect API 키로 인증한다
# (DeployBar 아카이브와 같은 키 — fastlane-shared/asc.env). 키가 없으면 Xcode 계정에 맡긴다.
AUTH=""
ASC_ENV="$HOME/Documents/workspace/fastlane-shared/asc.env"
if [ -f "$ASC_ENV" ]; then
  . "$ASC_ENV"
  KEY="$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8"
  [ -f "$KEY" ] || KEY="$(eval echo "${ASC_KEY_PATH:-}")"
  if [ -n "$ASC_KEY_ID" ] && [ -n "$ASC_ISSUER_ID" ] && [ -f "$KEY" ]; then
    AUTH="-authenticationKeyPath $KEY -authenticationKeyID $ASC_KEY_ID -authenticationKeyIssuerID $ASC_ISSUER_ID"
  fi
fi

echo "🧪 단위 테스트 (TetraTintTests)"
xcodebuild test \
  -project TetraTint.xcodeproj \
  -scheme TetraTint \
  -destination 'platform=macOS' \
  -allowProvisioningUpdates $AUTH \
  -quiet

echo "🔨 Release 빌드 (TetraTint)"
xcodebuild build \
  -project TetraTint.xcodeproj \
  -scheme TetraTint \
  -configuration Release \
  -destination 'platform=macOS' \
  -allowProvisioningUpdates $AUTH \
  -quiet

echo ""
echo "✅ 게이트 통과 — 배포 가능"
