# MyCloset | 논리 ERD와 테이블 정의 초안

SQL Server 기준이다. 기본 키는 별도 표기가 없으면 BIGINT IDENTITY, 시각은 UTC DATETIME2, 한글 표시명은 NVARCHAR를 제안한다. 다이어그램은 핵심 관계를 요약한다.

```mermaid
erDiagram
  MEMBER ||--|{ LOGIN_ACCOUNT : owns
  MEMBER ||--o{ REFRESH_SESSION : opens
  MEMBER ||--o{ MEMBER_STYLE : ranks
  STYLE ||--o{ MEMBER_STYLE : selected
  MEMBER ||--o{ CLOTHING : owns
  CATEGORY ||--o{ CLOTHING : classifies
  CATEGORY o|--o{ CATEGORY : contains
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

표에서 id는 해당 테이블의 PK, 참조 대상이 분명한 *_id는 FK다. 복합 키는 별도로 표시했다.

| 테이블 | 주요 컬럼 | 필수 제약 또는 조회 기준 |
|---|---|---|
| MEMBER | id, nickname, preference_type, region_code, wardrobe_version | 유형은 MALE, FEMALE, UNISEX 또는 미설정 |
| LOGIN_ACCOUNT | id, member_id, provider, subject, password_hash | UNIQUE(provider, subject). EMAIL의 subject는 정규화한 이메일 |
| REFRESH_SESSION | id, member_id, token_hash, expires_at, revoked_at | 해시 고유, 만료 또는 폐기된 세션은 갱신 불가 |
| STYLE | id, code, name, active | code 고유, 초기 9개 |
| MEMBER_STYLE | member_id, style_id, priority | 복합 PK(member_id, style_id), 회원별 순위 고유, 1~3 |
| CATEGORY | id, parent_id, code, name, active | parent_id는 자기 참조. 대분류·소분류 두 단계 |
| WEAR_ROLE | id, code, name | 코드 고유, 초기 7개 |
| CATEGORY_ROLE | category_id, role_id | 두 FK를 복합 PK로 설정. 소분류별 허용 역할 |
| COLOR | id, name, hex, hue_group, lightness, saturation | 대표 색상표, 무채색은 별도 그룹 |
| CLOTHING | id, member_id, category_id, name, type_code, color_id, secondary_color_id, thickness, pattern, fit, material, brand, size_label, memo, created_at, updated_at | 소분류만 참조. 목록 인덱스(member_id, category_id, id) |
| CLOTHING_STYLE | clothing_id, style_id | 두 FK를 복합 PK로 설정 |
| CLOTHING_ROLE | clothing_id, role_id | 두 FK를 복합 PK로 설정. 저장 시 허용 역할 검증 |
| CLOTHING_SEASON | clothing_id, season_code | 복합 PK. 계절 중복 방지 |
| IMAGE_UPLOAD | id, member_id, clothing_id, object_key, state, expires_at | 키 고유. 연결 전 clothing_id는 NULL, 연결 후에는 의류당 한 건만 허용하는 필터 인덱스 |
| RULE_VERSION | id, version_name, active, published_at | 적용 시 활성 버전 하나만 선택 |
| RULE_WEIGHT | version_id, factor, points | 복합 PK(version_id, factor). 활성화 전 합계 100 검증 |
| COLOR_PAIR | version_id, color_a_id, color_b_id, score | 세 FK를 복합 PK로 사용. a ≤ b 순서, 0~10점 |
| REC_SESSION | id, member_id, version_id, wardrobe_version, conditions_json, expires_at | 조건에 날씨·지역·선호 순위 저장. 소유자와 만료 확인 |
| REC_SEEN | session_id, combination_key | 복합 PK. 조합 키는 의류 ID를 오름차순으로 연결한 VARCHAR(128) |

## 정합성 검토

- 스타일 순위 변경은 한 트랜잭션에서 교체한다. 동일 의류의 복수 역할은 별도 행으로 저장한다.
- 한 회원이 타인 사진을 연결할 수 없게 업로드와 의류의 소유자를 함께 검사한다. 의류 변경 시 wardrobe_version을 증가시킨다.
- 추천 세션별로 반환 기록을 한 번에 저장한다. 동시에 두 요청이 들어오면 세션 단위로 순차 처리한다.
- 초기 1차 범위에서 코디 영구 저장과 최근 추천 중복 방지는 별도 기능이다. 만료한 추천 기록은 정리한다.
