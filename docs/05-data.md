# MyCloset | 논리 ERD와 테이블 정의 초안

SQL Server 기준이다. 아래는 논리 설계다. 실제 키, 추가 컬럼과 제약은 [물리 설계](../db/physical.md)를 기준으로 한다. 기본 키는 별도 표기가 없으면 BIGINT IDENTITY, 시각은 UTC DATETIME2, 한글 표시명은 NVARCHAR를 제안한다. 다이어그램은 핵심 관계를 요약한다.

```mermaid
erDiagram
  MEMBER ||--o| LOGIN_ACCOUNT : owns
  MEMBER ||--o{ REFRESH_SESSION : opens
  MEMBER ||--o{ MEMBER_STYLE : ranks
  STYLE ||--o{ MEMBER_STYLE : selected
  MEMBER ||--o{ CLOTHING : owns
  BRAND ||--o{ PRODUCT : offers
  PRODUCT o|--o{ CLOTHING : selected
  MATERIAL_TYPE o|--o{ CLOTHING : primary_material
  MATERIAL_TYPE o|--o{ CLOTHING : secondary_material
  PATTERN_TYPE ||--o{ CLOTHING : describes
  CATEGORY ||--o{ CATEGORY_ROLE : allows
  WEAR_ROLE ||--o{ CATEGORY_ROLE : defines
  CATEGORY ||--o{ CLOTHING : classifies
  CATEGORY o|--o{ CATEGORY : contains
  CLOTHING ||--o{ CLOTHING_SEASON : tagged
  CLOTHING ||--o{ CLOTHING_STYLE : tagged
  STYLE ||--o{ CLOTHING_STYLE : assigned
  CLOTHING ||--|{ CLOTHING_ROLE : supports
  WEAR_ROLE ||--o{ CLOTHING_ROLE : assigned
  CLOTHING o|--o| IMAGE_UPLOAD : attaches
  MEMBER ||--o{ IMAGE_UPLOAD : uploads
  MEMBER ||--o{ REC_SESSION : requests
  RULE_VERSION ||--o{ REC_SESSION : scores
  REC_SESSION ||--o{ REC_SEEN : remembers
```

## 주요 컬럼과 제약

관계선은 애플리케이션이 관리하는 논리 연결이다. 전체 테이블에 물리 외래 키를 선언하지 않는다. 각 테이블 안의 기본 키와 고유성, 값 범위 제약은 유지한다.

| 테이블 | 주요 컬럼 | 필수 제약 또는 조회 기준 |
|---|---|---|
| MEMBER | id, nickname, preference_type, region_code, wardrobe_version, status, created_at, updated_at, deleted_at | 유형은 MALE, FEMALE, UNISEX 또는 미설정 |
| LOGIN_ACCOUNT | id, member_id, provider, subject, password_hash | UNIQUE(provider, subject). EMAIL의 subject는 정규화한 이메일. 1차는 회원당 이메일 계정 하나, 해시 필수 |
| REFRESH_SESSION | id, member_id, family_id, token_hash, expires_at, revoked_at | 해시 고유, 만료 또는 폐기된 세션은 갱신 불가 |
| STYLE | id, code, name, active, sort_order, created_at, updated_at | code 고유, 초기 9개 |
| MEMBER_STYLE | member_id, style_id, priority | 복합 PK(member_id, style_id), 회원별 순위 고유, 1~3 |
| CATEGORY | id, parent_id, code, name, depth, active, default_thickness, default_warmth, fit_group, length_mode, length_group, fixed_length_code, sort_order, created_at, updated_at | 서비스에서 부모와 깊이를 확인 |
| WEAR_ROLE | id, code, name, active, sort_order, created_at, updated_at | 코드 고유, 초기 7개 |
| CATEGORY_ROLE | category_id, role_id, is_default | 복합 PK(category_id, role_id) |
| COLOR | id, code, name, hex, hue_group, lightness, saturation, quick_order, active, sort_order, created_at, updated_at | code 고유, HEX는 CHAR(7), HSL 명도·채도는 0~100, 빠른 선택 순서는 선택값 |
| PATTERN_TYPE | id, code, name, default_strength, active, sort_order, created_at, updated_at | id PK, code 고유. 무지 ID 1 고정 |
| MATERIAL_TYPE | id, code, name, active, sort_order, created_at, updated_at | id PK, code 고유. 초기 14종 |
| BRAND | id, code, name, active, sort_order, created_at, updated_at | 공용 브랜드 |
| PRODUCT | id, brand_id, product_code, variant_code, name, category_id, color_id, material_id, secondary_material_id, attributes_json, image_url | 브랜드·품번·색상 옵션별 한 행 |
| CLOTHING | id, member_id, category_id, name, type_code, color_id, secondary_color_id, thickness, warmth, season_mode, pattern_id, pattern_strength, fit, length_code, material_id, secondary_material_id, water_resistance, registration_type, product_id, custom_brand, custom_product_code, image_type, size_label, memo, created_at, updated_at | 한 벌마다 독립적으로 저장 |
| CLOTHING_STYLE | clothing_id, style_id | 두 ID를 복합 PK로 설정 |
| CLOTHING_ROLE | clothing_id, role_id | 복합 PK(clothing_id, role_id). 소분류 허용 역할은 서비스에서 검증 |
| CLOTHING_SEASON | clothing_id, season_code | 복합 PK(clothing_id, season_code). SPRING, SUMMER, FALL, WINTER만 허용 |
| IMAGE_UPLOAD | id, member_id, clothing_id, object_key, state, expires_at | 키 고유. 연결 전 clothing_id는 NULL, 연결 후에는 의류당 한 건만 허용하는 필터 인덱스 |
| RULE_VERSION | id, version_name, active, published_at, config_json | 적용 시 활성 버전 하나만 선택 |
| RULE_WEIGHT | version_id, factor, points | 복합 PK(version_id, factor). 활성화 전 합계 100 검증 |
| COLOR_PAIR | version_id, color_a_id, color_b_id, score | 세 ID를 복합 PK로 사용. a ≤ b 순서, 0~10점 |
| REC_SESSION | id, member_id, version_id, wardrobe_version, conditions_json, expires_at | 조건에 날씨·지역·선호 순위 저장. 소유자와 만료 확인 |
| REC_SEEN | session_id, combination_key | 복합 PK. 조합 키는 의류 ID를 오름차순으로 연결한 VARCHAR(128) |

## 정합성 검토

- 스타일 순위 변경은 한 트랜잭션에서 교체한다. 동일 의류의 복수 역할은 별도 행으로 저장한다.
- 한 회원이 타인 사진을 연결할 수 없게 업로드와 의류의 소유자를 함께 검사한다. 의류 변경 시 wardrobe_version을 증가시킨다.
- 추천 세션별로 반환 기록을 한 번에 저장한다. 동시에 두 요청이 들어오면 세션 단위로 순차 처리한다.
- 초기 1차 범위에서 코디 영구 저장과 최근 추천 중복 방지는 별도 기능이다. 만료한 추천 기록은 정리한다.

## 이미지 출처와 저장 규칙

상품 사진은 PRODUCT.image_url에만 저장한다. CLOTHING.image_type은 필수이며 기본값은 DEFAULT다. 상품 식별 정보는 사진 선택과 별개로 유지한다. 품번은 여러 회원과 색상에서 공유할 수 있다.

| 값 | 저장 기준 | 표시 방법 |
|---|---|---|
| DEFAULT | 상품 사진 미사용, 업로드 연결 없음 | 소분류와 대표색으로 공용 이미지 선택 |
| PRODUCT | 제공처와 색상별 상품 참조 보관이 허용될 때 사용 | 저장이 허용된 URL 또는 제공처에서 다시 조회한 주소 사용 |
| UPLOAD | 본인 소유 IMAGE_UPLOAD 한 건 연결 | object_key로 임시 조회 주소 발급 |

직접 사진의 키는 IMAGE_UPLOAD.object_key 한 곳에서 관리한다. 출처 교체 시 기존 연결을 같은 트랜잭션에서 해제하고 커밋 후 미사용 파일을 정리한다. 2차 자체 상품 DB에는 재사용이 허용된 정보만 수집한다.

COLOR의 두 연결 컬럼는 CLOTHING.color_id(필수)와 secondary_color_id(선택)다. CHECK (secondary_color_id IS NULL OR secondary_color_id <> color_id)를 적용한다. COLOR_PAIR 적재 시 코드로 ID를 조회한 뒤 작은 ID부터 정렬한다.

## 두께와 보온성 저장

CATEGORY의 두 기본값과 CLOTHING의 두 실제값은 각각 TINYINT다. 각 열은 NULL 또는 1~5만 허용한다. 두 열 모두 NULL이거나 두 열 모두 값이 있도록 CHECK를 설정한다. 서비스에서 상위 분류와 신발은 NULL, 그 외 소분류와 의류는 두 값 필수를 검증한다. 기본값은 등록 시 복사한다. 이후 기준 변경으로 기존 의류를 일괄 수정하지 않는다.

## 핏 저장과 점수표

- CATEGORY.fit_group은 소분류에만 설정한다. CLOTHING.fit은 VARCHAR(20) NOT NULL로 저장한다. 서비스에서 소분류의 그룹별 허용 코드와 대조한다.
- FIT_PAIR(version_id, style_code, upper_fit, lower_group, lower_fit, score)는 앞 다섯 열이 복합 PK다. version_id는 RULE_VERSION 참조, score는 0~15 정수다. style_code는 STYLE.code 또는 공통 규칙 BASE다. BASE는 사용자 선택지가 아니다.
- 활성화 전 버전별 500개 조합의 누락과 중복을 검사한다. 코드와 경로 매핑은 [핏 설계](11-fit.md)를 따른다.

## 기장 저장 규칙

CATEGORY에 length_mode, length_group, fixed_length_code를 추가한다. 세 열은 VARCHAR(20)이며 상위 분류에서는 모두 NULL이다. 소분류에서는 OPTIONAL이면 그룹만, FIXED이면 그룹과 고정 코드 모두, NONE이면 둘 다 비워 둔다. length_mode 자체는 소분류에서 필수다.

CLOTHING.length_code는 VARCHAR(20) NULL이다. 서비스가 분류별 허용 코드를 확인한다. 고정값은 CATEGORY에만 저장한다. 조회 시 FIXED이면 fixed_length_code, OPTIONAL이면 의류의 length_code, NONE이면 NULL을 반환한다. 선택 입력을 생략해도 레귤러로 대체하지 않는다.

## 패턴과 소재 참조

CLOTHING.pattern_id는 PATTERN_TYPE.id를 참조하는 BIGINT NOT NULL이다. 이 버전은 ID 1을 SOLID에 고정한다. 마스터와 의류 양쪽에 CHECK를 두어 코드 변경이나 직접 입력으로 무지의 강도 규칙이 깨지지 않도록 한다. 숫자 1은 애플리케이션이 임의로 대입하지 않는다. 패턴 코드로 해당 ID를 조회한다.

```sql
CHECK ((pattern_id = 1 AND pattern_strength = 0)
    OR (pattern_id <> 1 AND pattern_strength BETWEEN 1 AND 3))
```

CLOTHING.material_id와 secondary_material_id는 MATERIAL_TYPE.id를 참조하는 BIGINT NULL이다. water_resistance는 VARCHAR(20) NOT NULL DEFAULT 'UNKNOWN'이다.

```sql
CHECK (secondary_material_id IS NULL OR
       (material_id IS NOT NULL AND secondary_material_id <> material_id))
```

```sql
CHECK (water_resistance IN ('UNKNOWN','NONE','WATER_REPELLENT','WATERPROOF'))
```

추천 점수는 규칙 버전에 맞춘 JSON에서 읽는다. 소재 마스터의 표시명을 점수 조회 키로 사용하지 않는다.

## 계절 저장

CLOTHING.season_mode는 VARCHAR(6) NOT NULL이며 AUTO와 MANUAL을 허용한다. CLOTHING_SEASON에는 자동·직접 선택 모두 최종 계절별로 한 행씩 저장한다. 미지정은 0행, 사계절은 4행이다. 모드와 계절 행을 한 트랜잭션에서 갱신한다. 기존 데이터의 선택 경위를 모르면 MANUAL로 유지한다. 필터는 EXISTS로 중복을 방지한다.

## 스타일 제안 데이터

STYLE의 기존 9개 코드와 CLOTHING_STYLE을 재사용한다. 의류의 태그에는 우선순위가 없다. 저장 시 소유권과 활성 스타일을 확인한 뒤 최종 선택만 한 트랜잭션에서 교체한다. 빈 선택은 연결 0행이다. MEMBER_STYLE과 회원 선호 순위는 수정하지 않는다. 초기 규칙은 버전이 있는 JSON으로 관리한다. 시작 시 분류 경로를 소분류 ID로 변환하고 누락·중복을 확인한다.
