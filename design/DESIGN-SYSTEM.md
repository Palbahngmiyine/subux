# Subux 디자인 시스템

Subux 테마는 Subux가 만드는 문서·블로그 사이트의 모양이자, 같은 모양을 쓰는 다른 프로젝트의 공통 디자인 시스템이다. 이 테마를 쓰는 곳은 세 가지다. Subux로 빌드한 사이트, `--sx-*` CSS 변수로 꾸민 다른 웹 페이지, 그리고 같은 팔레트를 xterm-256 색으로 그리는 터미널 UI(Hamn의 TUI 등)다.

- 원본은 [tokens.json](tokens.json)이다. 값은 여기서만 바꾼다.
- [COLOR-THEME.md](COLOR-THEME.md)는 주요 색을 요약한다.
- 이 문서는 토큰을 쓰는 규칙과 Subux가 실제로 그리는 컴포넌트를 설명한다.

## 원칙

1. **색이 구분하는 것은 글자로도 구분한다.** 색이 바뀌는 곳에는 굵기, 밑줄, 테두리, 아이콘, 단어 중 하나를 함께 둔다.
   - 링크 알약은 밑줄을 유지한다.
   - 활성 탭은 semibold로 표시한다.
   - 상태는 초록색만으로 나타내지 않고 `✓ Running`처럼 쓴다.
   - 터미널에서 선택된 행은 `> `로 시작한다.
2. **채움색은 배경으로만 쓴다.** `color.primary`, `color.accent`, `color.chip-neutral`은 글자색으로 쓰지 않는다. 파스텔은 페이지 배경과의 명암비가 1.2:1이기 때문이다.
   - 채움 위의 글자는 짝이 되는 `on-*` 토큰을 쓴다.
   - 채움 없이 글자만 있는 링크는 `color.link`를 쓴다.
3. **한 화면에는 영역 톤을 하나만 쓴다.** 톤은 `primary`(하늘색 `#c2e7ff`)나 `accent`(복숭아색 `#ffdac2`) 중 하나이고, `accent`는 `primary`의 정확한 RGB 보색이다.
4. **의미 토큰만 쓴다.** `palette` 그룹은 원재료 척도라서 CSS로 내보내지 않는다. 필요한 역할이 없으면 팔레트 값을 직접 쓰지 말고 `color` 아래에 의미 토큰을 추가한다.

## 색 역할

| 토큰 | 라이트 | 다크 | 쓰임 |
| --- | --- | --- | --- |
| `color.bg` | `#fafafa` | `#171717` | 페이지 배경 |
| `color.text` | `#1f1f1f` | `#ececec` | 본문과 제목. 배경 대비 15.8:1 / 15.2:1 |
| `color.text-muted` | `#666666` | `#a3a3a3` | 날짜, 라벨, 비활성 탭. 5.5:1 / 7.1:1 |
| `color.surface-muted` | 검정 4% | 흰색 6% | 코드 블록, 표 머리글, 콜아웃 배경 |
| `color.border` | 검정 8% | 흰색 12% | 모든 1px 선 |
| `color.primary` / `color.accent` | `#c2e7ff` / `#ffdac2` | 같음 | 채움 전용. `on-*` 글자 `#1f1f1f`는 12.7:1 / 12.6:1 |
| `color.link` | `#1f6f9a` | `#7fcfff` | 채움 없는 글자 링크. 5.3:1 / 10.5:1 |
| `color.focus-ring` | `#2b8cbf` | `#7fcfff` | 2px 외곽선, 간격 2px. 라이트 3.6:1로 비텍스트 기준 3:1을 넘음 |

- **상태와 행 톤.**
  - `color.status.*`(success, warning, danger, info)는 글자·아이콘·테두리용 `fg`와 배경용 `soft`로 이루어진다.
  - `color.row.*`(normal, pending, failed, done)는 표의 행 전체를 상태별로 칠한다.
  - 두 그룹은 테마를 쓰는 애플리케이션을 위한 토큰이다. Subux 페이지는 이 토큰을 그리지 않는다.
  - 상태에는 항상 아이콘과 단어를 붙인다: `✓` 성공, `!` 경고, `✗` 위험, `i` 정보.
- **코드와 콜아웃.**
  - `color.code.*`는 라이트에서 GitHub light, 다크에서 highlight.js github-dark를 따른다.
  - `color.callout.*`은 두 모드에서 같은 값이고, 콜아웃 왼쪽의 3px 테두리에만 쓴다.

## 영역 톤

`subux.json`의 `areaTone`이나 CLI의 `--tone`이 사이트의 채움색을 정한다. 이 색은 링크 알약, 대표 버튼, 키캡, 활성 탭 밑줄에 쓰인다.

컴파일러는 이 선택을 변수 세 개로 연결한다.

| 변수 | `primary` | `accent` |
| --- | --- | --- |
| `--sx-active-fill` | `color.primary` | `color.accent` |
| `--sx-active-fill-hover` | `color.primary-hover` | `color.accent-hover` |
| `--sx-on-active-fill` | `color.on-primary` | `color.on-accent` |

컴포넌트는 이 세 변수만 읽고 `color.primary`를 직접 읽지 않는다. 그래야 톤을 바꿀 때 컴포넌트 규칙을 고치지 않아도 된다. 제품 안에 두 번째 영역(두 번째 작업 공간 등)이 있을 때만 `accent`를 쓴다.

## 글꼴

- **글꼴 토큰.**
  - `font.sans`는 Pretendard를 먼저 쓴다. 없으면 크기를 보정한 한글 대체 글꼴(`Subux Gothic Fallback`)과 시스템 글꼴을 차례로 쓴다.
  - `font.mono`는 코드와 키캡에 쓴다.
- **제목 굵기.** 제목은 **보통 굵기**로 두고 크기로 위계를 만든다.
  - h1: 1.75rem에서 2.25rem까지 화면 폭에 따라 커진다.
  - h2: 1.375rem에서 1.5rem까지 커진다.
  - h3: 처음으로 semibold를 쓰는 단계다.
- **본문.** 1rem(1024px부터 1.0625rem), 줄 높이 1.625다. `word-break: keep-all`로 한국어를 어절 단위로 줄바꿈한다.
- **강조.** semibold(600)는 라벨과 활성 탭에, bold(700)는 키캡에 쓴다.

## 간격, 모양, 깊이, 움직임

- **간격**은 8px 단위다. `space.1`은 8px, `space.10`은 80px이다. 누를 수 있는 요소는 높이가 `size.touch-target-min`(44px) 이상이다.
- **모서리.**
  - `radius.sm` 8px: 링크 알약, 인라인 코드, 키캡.
  - `radius.md` 12px: 버튼, 카드, 코드 블록, 표, 콜아웃.
  - `radius.lg` 16px: 검색 대화상자.
  - `radius.xl` 20px: 정의만 있고 Subux 페이지는 쓰지 않는다.
- **그림자.**
  - `shadow.sm`: 마우스를 올린 글 목록 링크와 영상.
  - `shadow.md`: 각주 툴팁, 열린 모바일 목차 같은 팝오버.
  - `shadow.lg`: 검색 대화상자.
  - 다크 모드에서는 그림자가 더 진하다. 터미널에는 그림자가 없다.
- **움직임.**
  - 마우스 올림과 포커스에는 `duration.fast`(150ms)를 쓴다.
  - 큰 전환에는 `normal`(250ms)과 `slow`(350ms)를 쓴다.
  - 곡선은 항상 `easing.standard` 하나다.
  - `prefers-reduced-motion`이 켜지면 전환을 끈다.

## 컴포넌트

Subux가 실제로 그리는 요소다. 스타일은 [token_compiler.ml](../lib/token_compiler.ml)에 있다.

| 컴포넌트 | 마크업 | 토큰 |
| --- | --- | --- |
| 링크 알약 | 본문 `.article-content a` | 활성 채움 + `on-*` 글자, 밑줄, `radius.sm`. 여러 줄에 걸쳐도 줄마다 알약 모양을 유지한다 |
| 글자 링크 | 각주 번호 `sup a`, 목차 `.jt-outline a` | `color.link`, 밑줄 |
| 버튼 | 홈 히어로의 `jt-btn jt-btn-brand` / `jt-btn-alt` | brand는 활성 채움, alt는 `chip-neutral`. 높이 44px 이상, `radius.md` |
| 탭 | 블로그 모드의 `tabs-nav` / `a.tab-link` | 비활성은 `text-muted`. 활성(`aria-current="page"`)은 `text`, semibold, 활성 채움 밑줄 |
| 콜아웃 | `> [!NOTE]`가 만드는 `[data-callout]` | `surface-muted` 배경, 종류별 3px 왼쪽 테두리, semibold 제목 |
| 코드 블록 | `.sx-code-block` 안의 `pre` | `surface-muted`, `border`, `radius.md`, `color.code.*` |
| 표 | `.table-wrapper` | `border`, `radius.md`, 머리글은 `surface-muted`에 semibold |
| 키캡 | `.keycap-pill` | 활성 채움 위의 `font.mono` 0.75rem bold, `radius.sm` |

## 터미널 UI

256색 터미널은 truecolor를 쓰지 않으므로, 채움색을 xterm 큐브에서 가장 가까운 색으로 반올림한다.

| 역할 | xterm-256 | 값 | 토큰 |
| --- | --- | --- | --- |
| primary 채움 | 153 | `#afd7ff` | `palette.sky.xterm` |
| accent 채움 | 223 | `#ffd7af` | `palette.peach.xterm` (153의 보색) |
| 채움 위 글자 | 235 | `#262626` | `palette.gray.800` |
| 영역이 없는 알약 | 254 | `#e4e4e4` | `palette.gray.200` |

- 배경, 본문, 상태 색은 사용자 터미널의 ANSI 색(Reset, DarkGray, Green, Yellow, Red)을 그대로 쓴다.
- 알약은 채움과 글자색을 함께 지정하고 굵게 쓴다. 모서리는 각지고, 한 글자가 한 칸이다.
- 라이트 터미널에서는 파스텔 테두리선의 명암비가 약 1.5:1에 그친다. 그래서 활성 영역은 `[이름]`처럼 대괄호 안의 글자로 표시하고, 키는 `<Tab>`처럼 꺾쇠로 표시한다.

## 토큰 이름과 CSS 변수

`tokens.json`은 W3C Design Tokens 형식(`$value`, `$type`, `$description`)을 따른다. 다른 프로젝트는 아래 규칙으로 토큰을 읽는다.

- **CSS 변수 이름**: `--sx-` 뒤에 토큰 경로를 붙이고, 경로의 `.`은 `-`로 바꾼다. 예를 들어 `color.status.success.fg`는 `--sx-color-status-success-fg`가 된다.
- **모드별 값**: `$value`가 `{"light": …, "dark": …}` 형태이면 모드마다 값이 다르다. 그 밖의 값은 두 모드에 같다.
- **투명도**: 알파 값이 있는 색은 8자리 16진수(`#RRGGBBAA`)로 적는다.
- **팔레트**: `palette` 그룹은 CSS 변수로 내보내지 않는다.

## 다른 프로젝트에서 쓰기

- **정적 사이트**: Subux로 빌드한다. 톤은 `areaTone`으로 고르고, 토큰 파일은 `--tokens <file>`로 바꾼다.
- **다른 웹 페이지**:
  1. `subux tokens --tokens design/tokens.json [--tone accent] -o theme.css`로 만든 스타일시트를 불러온다. 이 파일에는 모든 `--sx-*` 변수가 라이트, 다크, `prefers-color-scheme` 별로 들어 있고 Subux 컴포넌트 규칙도 함께 들어 있다.
  2. 모드를 고정하려면 `<html>`에 `data-theme="light"` 또는 `"dark"`를 둔다. 이 속성이 없으면 시스템 설정을 따른다.
  3. 직접 만드는 컴포넌트는 `var(--sx-…)`와 위의 원칙으로 꾸민다.
- **네이티브·터미널 앱**: `tokens.json`을 직접 읽는다. 값이 `{"light", "dark"}` 형태이면 모드마다 다르고, 그렇지 않으면 두 모드에 같다. 터미널에서는 위 표의 xterm 값을 쓴다.

## 토큰을 바꿀 때

- 값은 [tokens.json](tokens.json)에서만 바꾸고, 바뀐 주요 색은 [COLOR-THEME.md](COLOR-THEME.md)에도 반영한다.
- 새 색은 의미 토큰으로 추가하고, 짝이 되는 배경 위에서 명암비를 확인해 `$description`에 적는다. 기준은 글자 4.5:1, 테두리와 포커스 링 3:1이다.
- 토큰 값은 렌더링 결과를 바꾼다. `dune build`, `dune runtest`, `dune exec subux -- check`와 영향받는 `test/` 브라우저 검사를 실행하고, PR에 변경 전후 스크린숏을 붙인다.
