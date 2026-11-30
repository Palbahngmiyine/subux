# Changelog

## [0.4.0](https://github.com/Palbahngmiyine/subux/compare/v0.3.0...v0.4.0) (2026-11-30)


### Features

* 사이드바를 재귀 카테고리와 디렉터리 트리로 확장 ([3aef0b6](https://github.com/Palbahngmiyine/subux/commit/3aef0b6dccf0ae3d99426762353b0130619415d1))
* 사이드바를 재귀 카테고리와 디렉터리 트리로 확장 ([f4e2a80](https://github.com/Palbahngmiyine/subux/commit/f4e2a800412b3626661b210891e3ea2dd0ccd887))


### Bug Fixes

* 같은 페이지 판정을 출력 주소 규칙에 맞추고 pager 자기 참조를 막음 ([930377e](https://github.com/Palbahngmiyine/subux/commit/930377e48d88d0ea3b2b546b7e72785655a81345))
* 닫힌 카테고리 안의 링크를 드로어 포커스 순환에서 제외 ([7408617](https://github.com/Palbahngmiyine/subux/commit/740861729cc78d705c21a2bcfcf7973c8cb68b3d))
* 리뷰 지적에 따라 슬라이스 중복·정렬·링크 비교·설정 검증 보완 ([3394efb](https://github.com/Palbahngmiyine/subux/commit/3394efb539c620e4a6d7aa58c7185f5d55ca2135))
* 반복 링크의 pager 순환을 막고 문서 식별·드라이브 경로 판정을 좁힘 ([5aceacc](https://github.com/Palbahngmiyine/subux/commit/5aceaccdfad3b5425fbd3aa0f6108d92004ec029))
* 파일 이름의 URL 구분 문자를 href에서 퍼센트 인코딩 ([b52f305](https://github.com/Palbahngmiyine/subux/commit/b52f3053ab17934de68d4d2cb608d4457b749bfa))
* 파일 이름의 URL 구분 문자를 href에서 퍼센트 인코딩 ([66c9307](https://github.com/Palbahngmiyine/subux/commit/66c930793703b26117a97699e86b3ef1671c0b66))


### Performance Improvements

* 디렉터리 배치를 한 번의 정렬로 묶고 거부 경로 테스트 보강 ([ffd5543](https://github.com/Palbahngmiyine/subux/commit/ffd554369060840db743d8008b84b19601fa0e3a))

## [0.3.0](https://github.com/Palbahngmiyine/subux/compare/v0.2.0...v0.3.0) (2026-11-13)


### Features

* themeColor·fontDisplay·lazyImages·trailingSlash 설정 추가 ([fab125c](https://github.com/Palbahngmiyine/subux/commit/fab125c26694b06720a661d95ac7e47c4f1bf3ff))
* 릴리스에 npm 형식 패키지(subux-&lt;version&gt;.tgz) 추가 ([91bd3fc](https://github.com/Palbahngmiyine/subux/commit/91bd3fc88edd5ed7b68b8e879ab93f8c6b55aa28))
* 사이트 설정 4종과 npm 형식 릴리스 패키지 추가, 코드 강조 보완 ([5fbec86](https://github.com/Palbahngmiyine/subux/commit/5fbec86faf35dbda1b51e09d0fbc4902a1c7f05f))
* 실행 파일 옆의 design/tokens.json을 기본 토큰으로 사용 ([ef58c48](https://github.com/Palbahngmiyine/subux/commit/ef58c48096bd30cc480f425d331e9b6dd55bdb8d))


### Bug Fixes

* JSON 코드 강조가 구두점을 highlight.js처럼 토큰으로 감싸게 함 ([e8d2440](https://github.com/Palbahngmiyine/subux/commit/e8d244097f366396ecd9813308545cfc81878a75))
* 리뷰에서 나온 토크나이저·토큰 탐색·게시 검증 문제를 보완 ([8f2902b](https://github.com/Palbahngmiyine/subux/commit/8f2902b241dcde008107e4b960794bfbd04a62e5))
* 코드 강조가 셸 URL을 주석으로 칠하지 않게 하고 YAML·JSON 토큰을 보완 ([b240f58](https://github.com/Palbahngmiyine/subux/commit/b240f58a43dc9c85bc90ecd7898bbebfba31be4a))

## [0.2.0](https://github.com/Palbahngmiyine/subux/compare/v0.1.0...v0.2.0) (2026-11-10)


### Features

* headLinks로 아이콘과 manifest 링크 지정 ([faaa754](https://github.com/Palbahngmiyine/subux/commit/faaa754b80362a94ebfed862ab83c04b44df9d42))
* public 디렉터리 파일을 결과물에 그대로 복사 ([2137b2b](https://github.com/Palbahngmiyine/subux/commit/2137b2bc9dba4dfa9fc3c531171c853bb0f198a9))
* public 정적 파일 복사와 headLinks 지원 ([4ab0d62](https://github.com/Palbahngmiyine/subux/commit/4ab0d622cd7b54c7d71ebfc8c013e41ae90bcbbc))


### Bug Fixes

* Markdown 탐색이 끊어진 링크·순환 링크·FIFO에서 멈추지 않게 함 ([72973d9](https://github.com/Palbahngmiyine/subux/commit/72973d9978697a55619849adb059d9c43446ae54))
* public 경로 충돌을 대소문자 무시로 검사 ([f186298](https://github.com/Palbahngmiyine/subux/commit/f186298f9ad798bd53cde8bda97456b742a46f0d))
* public 복사에서 점 파일을 건너뜀 ([e704520](https://github.com/Palbahngmiyine/subux/commit/e7045207f47adf98c1f0f745951b501092229967))

## 0.1.0 (2026-11-04)


### ⚠ BREAKING CHANGES

* **ssg:** site_config 직접 생성 시 custom_css·custom_js 필드가, rendered_markdown 직접 생성 시 page_title_id 필드가 필요합니다.
* **ssg:** rendered_markdown 레코드를 직접 구성하는 호출자는 page_title_id 필드를 추가해야 합니다.
* **ssg:** site_config 레코드를 직접 구성하는 호출자는 custom_css와 custom_js 필드를 추가해야 합니다. 기본 설정에는 두 필드가 None으로 제공됩니다.
* **ssg:** site_config를 직접 생성하는 호출자는 inline_css 필드를 추가해야 한다

### Features

* **adapter:** Cloudflare Workers 정적 사이트 배포 지원 ([ee38d91](https://github.com/Palbahngmiyine/subux/commit/ee38d91d9833918f1e065de18695e9ede662cff2))
* **adapter:** Cloudflare 정적 사이트 배포 adapter 추가 ([a8ec650](https://github.com/Palbahngmiyine/subux/commit/a8ec650577e1459b09510b9cc256ba7170e1022c))
* **ssg:** 사이트별 프로필과 문서 렌더링 호환성 추가 ([781b80a](https://github.com/Palbahngmiyine/subux/commit/781b80a75a042edde075246b022b749a3308f3df))


### Bug Fixes

* **ci:** 릴리스 복구 검증 테스트와 조회 실패 처리 추가 ([4354a7c](https://github.com/Palbahngmiyine/subux/commit/4354a7cb33e904cd38353e655bd75256395f296b))
* **ssg:** Codex 리뷰 수정과 예제·검증 문서 제거 ([e897661](https://github.com/Palbahngmiyine/subux/commit/e8976617f35fe5264c4166eb3bca6f2416d835a1))
* **ssg:** Mermaid 색상과 Markdown 제목 레벨 회귀 수정 ([2de8b75](https://github.com/Palbahngmiyine/subux/commit/2de8b75474e18e6fae1dc95b13b89f2b126f24ad))
* **ssg:** 네비게이션·모바일 메뉴·중첩 프론트매터 리뷰 반영 및 autoSidebar 설정 지원 ([ded212c](https://github.com/Palbahngmiyine/subux/commit/ded212c492e8dd6835937a6686ea794869ee0cd0))
* **ssg:** 문서 기능 복원과 목차 리뷰 수정 ([9dc649e](https://github.com/Palbahngmiyine/subux/commit/9dc649e77d86837a10308e8785f1356108869efb))
* **ssg:** 최신 테마 최적화와 사이트 프로필 통합 ([c27b4ef](https://github.com/Palbahngmiyine/subux/commit/c27b4efdd598a8bb33409c015bffe76ab23191ea))


### Performance Improvements

* **ssg:** Lighthouse 최적화와 페이지별 임계 CSS 적용 ([5052ce6](https://github.com/Palbahngmiyine/subux/commit/5052ce6140f9c5c1eea7766384ea6593df8df512))


### Documentation

* **ssg:** 커스텀 자산 설정의 라이브러리 호환성 명시 ([f65c420](https://github.com/Palbahngmiyine/subux/commit/f65c420feea7632fbf07516ab34c65e54747da9e))
