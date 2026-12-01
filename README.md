<!-- leeo-readme:v1 -->
<div align="center">

<img src="https://is1-ssl.mzstatic.com/image/thumb/Purple221/v4/f3/6a/38/f36a38d0-57fa-ebd6-d233-47fa361cffbe/AppIcon-0-0-85-220-0-5-0-2x-P3.png/512x512bb.png" width="120" alt="TetraTint 아이콘">

# TetraTint

**커스텀 색상·폰트를 다크·고대비에 맞춰 변환**

*Dark & High-Contrast Colors*

<a href="https://apps.apple.com/kr/app/id6789206198"><img src="https://developer.apple.com/assets/elements/badges/download-on-the-mac-app-store.svg" height="44" alt="App Store에서 받기"></a>
&nbsp;&nbsp;<a href="https://m1zz.github.io/tetratint/ko/"><img src="https://img.shields.io/badge/소개_페이지-보기-1f6feb?style=for-the-badge" height="44" alt="소개 페이지"></a>

Mac

<img src="docs/screenshots/marketing/ko/01-generator.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/02-contrast.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/03-color-vision.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/04-dynamic-type.png" width="150" alt="스크린샷"> <img src="docs/screenshots/marketing/ko/05-system-colors.png" width="150" alt="스크린샷">

</div>

## 소개

시스템이 자동으로 해 주지 않는 접근성 작업을 대신해 주는 Mac용 개발자 도구입니다.  
커스텀 컬러와 커스텀 폰트에서도 다크 모드, 고대비, 색각이상, 글자 크기 대응을 시스템 값처럼 갖출 수 있습니다.

시스템 컬러는 다크 모드와 고대비 설정에 맞춰 알아서 바뀌지만, 직접 정한 브랜드 컬러는 그렇지 않습니다. 시스템 폰트는 글자 크기 설정을 따라 커지지만, 커스텀 폰트는 따로 코드를 써야 합니다. TetraTint는 이 빈자리를 채워, 내 디자인을 접근성 기준에 맞춰 줍니다. App Store 접근성 표기의 충분한 대비 항목을 준비할 때도 바로 쓸 수 있습니다.

#### 변형 만들기

- 라이트 모드 색 하나만 넣으면 라이트, 라이트 고대비, 다크, 다크 고대비 4가지 변형을 자동으로 만들어 줍니다. 4가지 모드를 한 화면에서 동시에 미리 보고, 브랜드 톤과 맞지 않는 변형은 컬러 피커로 하나씩 다듬을 수 있습니다. 언제든 전체를 다시 생성해 처음 상태로 되돌릴 수도 있습니다. 결과는 Contents.json, .colorset, UIKit 코드, SwiftUI 코드로 내보낼 수 있습니다.

#### 대비 검사하기

- 앱에서 쓰는 hex 색상 목록을 통째로 붙여 넣으면, 색마다 그대로 써도 되는지, 고대비 변형이 필요한지, 장식용으로만 써야 하는지 판정해 줍니다. 문제가 있는 색은 클릭 한 번으로 4가지 변형을 만들 수 있습니다. 팔레트 전체에 대해 모드별 WCAG 배지도 함께 보여 줍니다.

#### 색각 확인하기

- 팔레트가 적색맹, 녹색맹, 청색맹, 흑백 환경에서 어떻게 보이는지 시뮬레이션합니다. 서로 구분하기 어려운 색상 쌍은 경고로 알려 주고, Okabe–Ito, IBM, Paul Tol 색맹 안전 팔레트를 클릭 한 번으로 가져올 수 있습니다.

#### 다이나믹 타입

- 11개 텍스트 스타일과 7개 크기 단계의 표를 제공하고, 슬라이더로 크기 단계를 바꾸며 실시간으로 미리 볼 수 있습니다. 커스텀 폰트가 글자 크기 설정을 따르도록 UIKit, SwiftUI, @ScaledMetric 코드와 큰 글자에서 레이아웃을 바꾸는 코드를 만들어 줍니다.

#### 시스템 색상

- 휴먼 인터페이스 가이드라인의 시스템 컬러를 4가지 모드 값으로 한 화면에 동시에 보여 주고, 클릭하면 바로 복사됩니다.

#### 팔레트

- 저장해 둔 브랜드 컬러 전체를 하나의 .xcassets로 한 번에 내보낼 수 있습니다.

자동 변형은 시스템 컬러가 모드별로 달라지는 실제 패턴을 따라 만들어집니다. 다크 모드에서는 조금 더 밝고 선명하게, 라이트 고대비에서는 흰 배경 대비 4.5:1을, 다크 고대비에서는 검은 배경 대비 7:1을 만족하도록 조정합니다.

시스템 컬러 참고 값은 가이드라인 문서를 기준으로 하며 OS 업데이트에 따라 달라질 수 있습니다. 실제 앱에서는 시스템 컬러 API를 사용하세요.

#### 무료 · Plus · Pro

- 무료로 색 하나의 4가지 모드 변형 만들기, 대비 확인, hex와 코드 복사, 다이나믹 타입 표와 시스템 색상 보기, 팔레트 6색까지 쓸 수 있습니다. 구독이나 한 번 구매로 여는 Plus는 팔레트 무제한, 대비 일괄 검사, 색각 시뮬레이션, 색맹 안전 팔레트를 더합니다. Pro는 .colorset과 .xcassets 내보내기, 다이나믹 타입 코드, 단축어와 Spotlight까지 엽니다.

#### 구독 안내

- TetraTint Plus와 Pro 구독은 자동 갱신 구독입니다. 갱신일 24시간 전까지 해지하지 않으면 Apple 계정으로 자동 결제되며, 설정의 구독 관리에서 언제든 해지할 수 있습니다.
- 이용약관(EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
- 개인정보처리방침: https://m1zz.github.io/tetratint/ko/privacy.html

## English

<details>
<summary><b>TetraTint: Accessible Design</b> — Dark & High-Contrast Colors</summary>

A Mac developer tool that handles the accessibility work the system won't do for you.  
Give your custom colors and custom fonts the same Dark Mode, Increased Contrast, color blindness, and text size support that system values get for free.

System colors automatically adjust for Dark Mode and Increased Contrast, but the brand colors you define don't. System fonts scale with the user's text size setting, but custom fonts need extra code. TetraTint fills that gap and brings your design up to accessibility standards. It's also a quick way to prepare for the Sufficient Contrast item in App Store Accessibility Nutrition Labels.

#### Generator

- Enter a single Light Mode color and TetraTint automatically creates four variants: Light, Light High Contrast, Dark, and Dark High Contrast. Preview all four modes side by side, and fine-tune any variant that doesn't match your brand with the color picker. You can regenerate everything at any time to start fresh. Export the results as Contents.json, a .colorset, UIKit code, or SwiftUI code.

#### Contrast Checker

- Paste in the full list of hex colors your app uses, and TetraTint tells you whether each color is fine as is, needs a high-contrast variant, or should be used for decoration only. Generate four variants for any problem color with a single click. You'll also see WCAG badges for every mode across your entire palette.

#### Color Blindness Simulation

- See how your palette looks to people with protanopia, deuteranopia, tritanopia, or monochromacy. TetraTint flags color pairs that are hard to tell apart, and lets you import the Okabe–Ito, IBM, and Paul Tol colorblind-safe palettes with one click.

#### Dynamic Type

- Browse a table of 11 text styles across 7 size categories, and drag a slider to preview size changes in real time. TetraTint generates UIKit, SwiftUI, and @ScaledMetric code so your custom fonts follow the user's text size setting, plus code that adapts your layout at larger sizes.

#### System Colors

- View the system colors from the Human Interface Guidelines in all four modes on a single screen. Click any value to copy it instantly.

#### Palette

- Export all of your saved brand colors to a single .xcassets file in one step.

Automatic variants follow the same patterns system colors use from mode to mode. In Dark Mode, colors become slightly brighter and more vivid. In Light High Contrast, they're adjusted to meet 4.5:1 against a white background, and in Dark High Contrast, 7:1 against a black background.

System color reference values are based on the Human Interface Guidelines and may change with OS updates. In your shipping app, use the system color APIs.

#### Free, Plus, and Pro

- Free: make four mode variants of a color, check its contrast, copy hex and code, browse Dynamic Type and system colors, and keep up to 6 colors in your palette. Plus, by subscription or one-time purchase, adds an unlimited palette, bulk contrast audits, color blindness simulation, and colorblind-safe palettes. Pro adds .colorset and .xcassets export, Dynamic Type code, and Shortcuts and Spotlight.

#### Subscriptions

- TetraTint Plus and Pro subscriptions renew automatically. Payment is charged to your Apple Account, and a subscription renews unless canceled at least 24 hours before the end of the current period. Manage or cancel anytime in Settings.
- Terms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
- Privacy Policy: https://m1zz.github.io/tetratint/en/privacy.html

</details>

## 만든 방식

- macOS · Swift · SwiftUI
- 지원: Mac
- 소개 페이지: https://m1zz.github.io/tetratint/ko/
- App Store: https://apps.apple.com/kr/app/id6789206198

## 개발 노트

<details>
<summary>이전 README · 개발 기록</summary>

<!-- leeo-readme:old -->
# TetraTint

애플 시스템이 자동으로 해주지 **않는** 접근성 개발 작업을 대신해주는 macOS 개발자 도구입니다. 시스템 컬러와 시스템 폰트를 쓰면 공짜로 얻는 적응성을, 커스텀 컬러와 커스텀 폰트에서도 얻을 수 있게 해줍니다.

**링크** · [지원 / Support](https://m1zz.github.io/tetratint/support.html) · [개인정보처리방침 / Privacy](https://m1zz.github.io/tetratint/privacy.html)

## 포지셔닝: "애플이 안 해주는 것"

| 애플이 해주는 것 | 애플이 안 해주는 것 → TetraTint가 해주는 것 |
|---|---|
| 시스템 컬러의 다크/고대비 자동 전환 | **커스텀 컬러**의 4종 변형 자동 파생 + .colorset 내보내기 (Generator) |
| Increase Contrast 설정 제공 | 기존 앱 색상 중 **어떤 색이 고대비 대응이 필요한지 선별** (Contrast audit) |
| — | **색각이상 시뮬레이션** + 구분 불가 색상 쌍 경고 + 색맹 안전 팔레트 제안 (Color vision) |
| 시스템 폰트의 Dynamic Type 자동 스케일 | **커스텀 폰트**의 Dynamic Type 대응 코드 생성 — UIFontMetrics, relativeTo, @ScaledMetric, AX 레이아웃 전환 (Dynamic Type) |
| Xcode의 2색 대비 계산기 | 팔레트 전체의 모드별 WCAG 배지, ΔE 기반 구분 가능성 검사 |

Adaptivity(Geoff Hackworth)가 시스템 값을 "보여주는" 레퍼런스라면, TetraTint는 커스텀 디자인을 접근성 기준에 "맞춰주는" 도구입니다. App Store Connect Accessibility Nutrition Label의 Sufficient Contrast 항목 대응이 직접적인 사용 시나리오입니다.

## 모듈

1. **Generator** — 라이트 색 1개 → Light / Light·HC / Dark / Dark·HC 4종 파생. 4모드 동시 미리보기, 변형별 수동 미세조정, Contents.json·.colorset·UIKit·SwiftUI 내보내기.
2. **Contrast audit** — 앱에서 쓰는 hex 목록을 통째로 붙여넣으면 색마다 "그대로 사용 가능 / 고대비 변형 필요 / 장식용으로만" 판정. 문제 색상은 원클릭으로 4종 변형 생성.
3. **Color vision** — 팔레트를 적색맹·녹색맹·청색맹·흑백으로 시뮬레이션(Machado 행렬), ΔE < 12인 구분 불가 쌍 경고, Okabe–Ito·IBM·Paul Tol 안전 팔레트 원클릭 도입.
4. **Dynamic Type** — 11개 텍스트 스타일 × 7개 카테고리 크기 표, 카테고리 슬라이더 실시간 프리뷰, 커스텀 폰트용 UIKit/SwiftUI/@ScaledMetric/AX 레이아웃 전환 코드 생성.
5. **System colors** — HIG 시스템 컬러의 4가지 appearance 값을 한 화면에 동시 표시, 클릭 복사.
6. **Palette** — 저장한 브랜드 컬러 전체를 하나의 .xcassets로 일괄 내보내기.

## 프로젝트 열기

### 방법 1 — Xcode에서 직접 생성 (권장)

1. Xcode → File → New → Project → **macOS App**
2. Product Name: `TetraTint`, Interface: SwiftUI, Language: Swift
3. 생성된 프로젝트의 `ContentView.swift`와 `TetraTintApp.swift`를 삭제
4. 이 저장소의 `TetraTint/` 폴더 안 파일 전체(`Models/`, `Views/`, `Export/`, `TetraTintApp.swift`)를 프로젝트 네비게이터로 드래그 (Copy items if needed 체크)
5. Signing & Capabilities에서 App Sandbox의 **User Selected File: Read/Write** 권한 추가 (내보내기용) — 또는 로컬 테스트라면 Sandbox 비활성화
6. Run (⌘R)

### 방법 2 — XcodeGen

```bash
brew install xcodegen
cd TetraTint
xcodegen generate
open TetraTint.xcodeproj
```

## 요구 사항

- macOS 14.0+ (LeeoKit · TipKit)
- Xcode 15+

## 구조

```
TetraTint/
├── TetraTintApp.swift          # 앱 진입점 + 사이드바 네비게이션
├── Models/
│   ├── ColorMath.swift         # RGB/HSL 변환, WCAG 대비 계산
│   ├── AppearanceSet.swift     # 4종 변형 모델 + 파생 엔진
│   ├── CVDSimulation.swift     # 색각이상 시뮬레이션(Machado), Lab ΔE, 안전 팔레트
│   ├── DynamicTypeData.swift   # 텍스트 스타일 크기 표 + 코드 스니펫 생성
│   ├── SystemColorData.swift   # HIG 시스템 컬러 레퍼런스 값
│   └── PaletteStore.swift      # 저장 팔레트 (UserDefaults 영속화)
├── Views/
│   ├── GeneratorView.swift     # 색상 입력 → 4패널 미리보기 → 내보내기
│   ├── AuditView.swift         # hex 일괄 붙여넣기 → 고대비 대응 선별
│   ├── ColorVisionView.swift   # CVD 시뮬레이션 그리드 + 충돌 경고 + 안전 팔레트
│   ├── DynamicTypeView.swift   # 크기 표 + 스케일 프리뷰 + 코드 생성
│   ├── VariantCard.swift       # 모드별 고정 배경 카드 + 컴포넌트 프리뷰
│   ├── SystemColorsView.swift  # 시스템 컬러 4모드 동시 레퍼런스
│   └── PaletteView.swift       # 저장 색상 관리 + .xcassets 일괄 내보내기
└── Export/
    └── Exporters.swift         # Contents.json, UIKit/SwiftUI 코드, 파일 쓰기
```

## 파생 알고리즘

애플 시스템 컬러의 실제 이동 패턴을 근사합니다.

- **Dark**: 명도 +5, 채도 +3 (systemBlue #007AFF → #0A84FF 패턴)
- **Light·HC**: 채도 +8 후, 흰색 배경 대비 4.5:1을 만족할 때까지 명도 하향
- **Dark·HC**: Dark 값에서 검정 배경 대비 7:1을 만족할 때까지 명도 상향

자동 파생 결과가 브랜드 톤과 안 맞으면 각 카드의 컬러 피커로 개별 수정할 수 있고, "Regenerate all"로 언제든 초기화됩니다.

## 주의

시스템 컬러 레퍼런스 값은 HIG 문서 기준이며 OS 릴리스마다 달라질 수 있습니다. 실제 앱에서는 항상 `UIColor` / `Color` API를 사용하세요.
<!-- /leeo-readme:old -->

</details>

---

<p align="center">만든 사람 <a href="https://github.com/M1zz">Leeo</a> · 다른 앱도 보러 오세요</p>
