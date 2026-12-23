# MyCloset | SQL Server 물리 사전 v0.16

[설치](README.md) · [논리 관계도](relationships.svg) · [테이블 생성](01-schema.sql) · [연결 점검](04-audit.sql)

화살표는 조회 경로다. 다른 테이블의 행 존재 여부와 소유권은 서비스가 검사한다. SQL의 키와 제약조건은 아래 표의 각 테이블 내부에서만 적용된다.

## MEMBER · 회원과 옷장 버전


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| nickname | NVARCHAR(50) | 아니오 | — |
| preference_type | VARCHAR(20) | 예 | — |
| region_code | VARCHAR(40) | 예 | — |
| wardrobe_version | BIGINT | 아니오 | (0) |
| status | VARCHAR(20) | 아니오 | ('ACTIVE') |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| deleted_at | DATETIME2(3) | 예 | — |

```sql
CONSTRAINT PK_MEMBER PRIMARY KEY ([id]),
CONSTRAINT CK_MEMBER_0 CHECK ([preference_type] IN ('MALE','FEMALE','UNISEX')),
CONSTRAINT CK_MEMBER_1 CHECK (wardrobe_version>=0),
CONSTRAINT CK_MEMBER_2 CHECK (LEN(LTRIM(RTRIM(nickname)))>0),
CONSTRAINT CK_MEMBER_3 CHECK ([status] IN ('ACTIVE','SUSPENDED','WITHDRAWN')),
CONSTRAINT CK_MEMBER_4 CHECK ((status='WITHDRAWN' AND deleted_at IS NOT NULL AND deleted_at>=created_at) OR (status<>'WITHDRAWN' AND deleted_at IS NULL)),
CONSTRAINT CK_MEMBER_5 CHECK (updated_at>=created_at)
```

## LOGIN_ACCOUNT · 로그인 계정

- member_id → MEMBER.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| member_id | BIGINT | 아니오 | — |
| provider | VARCHAR(20) | 아니오 | — |
| subject | NVARCHAR(320) | 아니오 | — |
| password_hash | VARCHAR(255) | 아니오 | — |

```sql
CONSTRAINT PK_LOGIN_ACCOUNT PRIMARY KEY ([id]),
CONSTRAINT UQ_LOGIN_ACCOUNT_0 UNIQUE ([provider], [subject]),
CONSTRAINT CK_LOGIN_ACCOUNT_0 CHECK (provider='EMAIL'),
CONSTRAINT CK_LOGIN_ACCOUNT_1 CHECK (LEN(LTRIM(RTRIM(subject)))>0),
CONSTRAINT CK_LOGIN_ACCOUNT_2 CHECK (LEN(LTRIM(RTRIM(password_hash)))>0)
```

## REFRESH_SESSION · 갱신 세션

- member_id → MEMBER.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| member_id | BIGINT | 아니오 | — |
| family_id | UNIQUEIDENTIFIER | 아니오 | — |
| token_hash | VARBINARY(64) | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| expires_at | DATETIME2(3) | 아니오 | — |
| revoked_at | DATETIME2(3) | 예 | — |

```sql
CONSTRAINT PK_REFRESH_SESSION PRIMARY KEY ([id]),
CONSTRAINT UQ_REFRESH_SESSION_0 UNIQUE ([token_hash]),
CONSTRAINT CK_REFRESH_SESSION_0 CHECK (expires_at>created_at AND expires_at<=DATEADD(day,14,created_at)),
CONSTRAINT CK_REFRESH_SESSION_1 CHECK (revoked_at IS NULL OR revoked_at>=created_at),
CONSTRAINT CK_REFRESH_SESSION_2 CHECK (DATALENGTH(token_hash)>0)
```

## STYLE · 스타일


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT | 아니오 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(60) | 아니오 | — |
| active | BIT | 아니오 | (1) |
| sort_order | INT | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_STYLE PRIMARY KEY ([id]),
CONSTRAINT UQ_STYLE_0 UNIQUE ([code]),
CONSTRAINT CK_STYLE_0 CHECK (sort_order>=0),
CONSTRAINT CK_STYLE_1 CHECK (updated_at>=created_at),
CONSTRAINT CK_STYLE_2 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
```

## MEMBER_STYLE · 선호 순위

- member_id → MEMBER.id
- style_id → STYLE.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| member_id | BIGINT | 아니오 | — |
| style_id | BIGINT | 아니오 | — |
| priority | TINYINT | 아니오 | — |

```sql
CONSTRAINT PK_MEMBER_STYLE PRIMARY KEY ([member_id], [style_id]),
CONSTRAINT UQ_MEMBER_STYLE_0 UNIQUE ([member_id], [priority]),
CONSTRAINT CK_MEMBER_STYLE_0 CHECK (priority BETWEEN 1 AND 3)
```

## CATEGORY · 3단계 분류와 기본값

- parent_id → CATEGORY.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT | 아니오 | — |
| parent_id | BIGINT | 예 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(60) | 아니오 | — |
| depth | TINYINT | 아니오 | — |
| active | BIT | 아니오 | (1) |
| default_thickness | TINYINT | 예 | — |
| default_warmth | TINYINT | 예 | — |
| fit_group | VARCHAR(20) | 예 | — |
| length_mode | VARCHAR(20) | 예 | — |
| length_group | VARCHAR(20) | 예 | — |
| fixed_length_code | VARCHAR(20) | 예 | — |
| sort_order | INT | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_CATEGORY PRIMARY KEY ([id]),
CONSTRAINT UQ_CATEGORY_0 UNIQUE ([code]),
CONSTRAINT UQ_CATEGORY_2 UNIQUE ([parent_id], [name]),
CONSTRAINT CK_CATEGORY_0 CHECK ((depth=1 AND parent_id IS NULL) OR (depth IN (2,3) AND parent_id IS NOT NULL AND parent_id<>id)),
CONSTRAINT CK_CATEGORY_1 CHECK ((default_thickness IS NULL AND default_warmth IS NULL) OR (default_thickness IS NOT NULL AND default_warmth IS NOT NULL AND default_thickness BETWEEN 1 AND 5 AND default_warmth BETWEEN 1 AND 5)),
CONSTRAINT CK_CATEGORY_2 CHECK ((depth<3 AND fit_group IS NULL AND length_mode IS NULL AND length_group IS NULL AND fixed_length_code IS NULL AND default_warmth IS NULL) OR (depth=3 AND fit_group IS NOT NULL AND length_mode IS NOT NULL AND ((length_mode='FIXED' AND length_group IS NOT NULL AND fixed_length_code IS NOT NULL) OR (length_mode='OPTIONAL' AND length_group IS NOT NULL AND fixed_length_code IS NULL) OR (length_mode='NONE' AND length_group IS NULL AND fixed_length_code IS NULL)))),
CONSTRAINT CK_CATEGORY_3 CHECK ([fit_group] IN ('UPPER','PANTS','SKIRT','NONE')),
CONSTRAINT CK_CATEGORY_4 CHECK ([length_group] IN ('TOP','OUTER','PANTS','SKIRT_DRESS')),
CONSTRAINT CK_CATEGORY_5 CHECK (sort_order>=0),
CONSTRAINT CK_CATEGORY_6 CHECK (updated_at>=created_at),
CONSTRAINT CK_CATEGORY_7 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
```

## WEAR_ROLE · 착용 역할


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT | 아니오 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(60) | 아니오 | — |
| active | BIT | 아니오 | (1) |
| sort_order | INT | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_WEAR_ROLE PRIMARY KEY ([id]),
CONSTRAINT UQ_WEAR_ROLE_0 UNIQUE ([code]),
CONSTRAINT CK_WEAR_ROLE_0 CHECK (sort_order>=0),
CONSTRAINT CK_WEAR_ROLE_1 CHECK (updated_at>=created_at),
CONSTRAINT CK_WEAR_ROLE_2 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
```

## CATEGORY_ROLE · 허용·기본 역할

- category_id → CATEGORY.id
- role_id → WEAR_ROLE.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| category_id | BIGINT | 아니오 | — |
| role_id | BIGINT | 아니오 | — |
| is_default | BIT | 아니오 | — |

```sql
CONSTRAINT PK_CATEGORY_ROLE PRIMARY KEY ([category_id], [role_id])
```

## COLOR · 대표색과 HSL


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT | 아니오 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(60) | 아니오 | — |
| hex | CHAR(7) | 아니오 | — |
| hue_group | VARCHAR(20) | 아니오 | — |
| lightness | TINYINT | 아니오 | — |
| saturation | TINYINT | 아니오 | — |
| quick_order | TINYINT | 예 | — |
| active | BIT | 아니오 | (1) |
| sort_order | INT | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_COLOR PRIMARY KEY ([id]),
CONSTRAINT UQ_COLOR_0 UNIQUE ([code]),
CONSTRAINT CK_COLOR_0 CHECK (lightness<=100 AND saturation<=100),
CONSTRAINT CK_COLOR_1 CHECK (quick_order>=1),
CONSTRAINT CK_COLOR_2 CHECK (sort_order>=0),
CONSTRAINT CK_COLOR_3 CHECK (updated_at>=created_at),
CONSTRAINT CK_COLOR_4 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
```

## PATTERN_TYPE · 패턴 기본 강도


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT | 아니오 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(60) | 아니오 | — |
| default_strength | TINYINT | 아니오 | — |
| active | BIT | 아니오 | (1) |
| sort_order | INT | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_PATTERN_TYPE PRIMARY KEY ([id]),
CONSTRAINT UQ_PATTERN_TYPE_0 UNIQUE ([code]),
CONSTRAINT CK_PATTERN_TYPE_0 CHECK ((code='SOLID' AND default_strength=0) OR (code<>'SOLID' AND default_strength BETWEEN 1 AND 3)),
CONSTRAINT CK_PATTERN_TYPE_1 CHECK (sort_order>=0),
CONSTRAINT CK_PATTERN_TYPE_2 CHECK (updated_at>=created_at),
CONSTRAINT CK_PATTERN_TYPE_3 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0),
CONSTRAINT CK_PATTERN_TYPE_4 CHECK ((id=1 AND code='SOLID') OR (id<>1 AND code<>'SOLID'))
```

## MATERIAL_TYPE · 소재


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT | 아니오 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(60) | 아니오 | — |
| active | BIT | 아니오 | (1) |
| sort_order | INT | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_MATERIAL_TYPE PRIMARY KEY ([id]),
CONSTRAINT UQ_MATERIAL_TYPE_0 UNIQUE ([code]),
CONSTRAINT CK_MATERIAL_TYPE_0 CHECK (sort_order>=0),
CONSTRAINT CK_MATERIAL_TYPE_1 CHECK (updated_at>=created_at),
CONSTRAINT CK_MATERIAL_TYPE_2 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
```

## BRAND · 공용 브랜드


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| code | VARCHAR(50) | 아니오 | — |
| name | NVARCHAR(100) | 아니오 | — |
| active | BIT | 아니오 | (1) |
| sort_order | INT | 아니오 | (0) |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_BRAND PRIMARY KEY ([id]),
CONSTRAINT UQ_BRAND_code UNIQUE ([code]),
CONSTRAINT CK_BRAND_fields CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0 AND sort_order>=0)
```

## PRODUCT · 브랜드별 상품 색상 옵션

- brand_id → BRAND.id
- category_id → CATEGORY.id
- color_id → COLOR.id
- material_id → MATERIAL_TYPE.id
- secondary_material_id → MATERIAL_TYPE.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| brand_id | BIGINT | 아니오 | — |
| product_code | NVARCHAR(100) | 아니오 | — |
| variant_code | NVARCHAR(100) | 아니오 | — |
| name | NVARCHAR(250) | 아니오 | — |
| category_id | BIGINT | 예 | — |
| color_id | BIGINT | 예 | — |
| material_id | BIGINT | 예 | — |
| secondary_material_id | BIGINT | 예 | — |
| attributes_json | NVARCHAR(MAX) | 예 | — |
| product_provider | VARCHAR(50) | 예 | — |
| product_ref | NVARCHAR(250) | 예 | — |
| image_url | NVARCHAR(2048) | 예 | — |
| active | BIT | 아니오 | (1) |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_PRODUCT PRIMARY KEY ([id]),
CONSTRAINT UQ_PRODUCT_variant UNIQUE ([brand_id], [product_code], [variant_code]),
CONSTRAINT CK_PRODUCT_fields CHECK (LEN(LTRIM(RTRIM(product_code)))>0 AND LEN(LTRIM(RTRIM(variant_code)))>0 AND LEN(LTRIM(RTRIM(name)))>0),
CONSTRAINT CK_PRODUCT_material CHECK (secondary_material_id IS NULL OR (material_id IS NOT NULL AND material_id<>secondary_material_id)),
CONSTRAINT CK_PRODUCT_json CHECK (attributes_json IS NULL OR ISJSON(attributes_json)=1),
CONSTRAINT CK_PRODUCT_source CHECK ((product_provider IS NULL AND product_ref IS NULL) OR (product_provider IS NOT NULL AND product_ref IS NOT NULL))
```

## CLOTHING · 의류 한 벌

- member_id → MEMBER.id
- category_id → CATEGORY.id
- color_id → COLOR.id
- secondary_color_id → COLOR.id
- pattern_id → PATTERN_TYPE.id
- material_id → MATERIAL_TYPE.id
- secondary_material_id → MATERIAL_TYPE.id
- product_id → PRODUCT.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| member_id | BIGINT | 아니오 | — |
| category_id | BIGINT | 아니오 | — |
| name | NVARCHAR(150) | 아니오 | — |
| type_code | VARCHAR(20) | 아니오 | — |
| color_id | BIGINT | 아니오 | — |
| secondary_color_id | BIGINT | 예 | — |
| thickness | TINYINT | 예 | — |
| warmth | TINYINT | 예 | — |
| season_mode | VARCHAR(6) | 아니오 | ('AUTO') |
| pattern_id | BIGINT | 아니오 | — |
| pattern_strength | TINYINT | 아니오 | — |
| fit | VARCHAR(20) | 아니오 | — |
| length_code | VARCHAR(20) | 예 | — |
| material_id | BIGINT | 예 | — |
| secondary_material_id | BIGINT | 예 | — |
| water_resistance | VARCHAR(20) | 아니오 | ('UNKNOWN') |
| registration_type | VARCHAR(10) | 아니오 | — |
| product_id | BIGINT | 예 | — |
| custom_brand | NVARCHAR(100) | 예 | — |
| custom_product_code | NVARCHAR(100) | 예 | — |
| image_type | VARCHAR(20) | 아니오 | ('DEFAULT') |
| size_label | NVARCHAR(50) | 예 | — |
| memo | NVARCHAR(1000) | 예 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| updated_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_CLOTHING PRIMARY KEY ([id]),
CONSTRAINT CK_CLOTHING_1 CHECK ([type_code] IN ('MALE','FEMALE','UNISEX')),
CONSTRAINT CK_CLOTHING_2 CHECK (color_id<>secondary_color_id),
CONSTRAINT CK_CLOTHING_3 CHECK ((thickness IS NULL AND warmth IS NULL) OR (thickness IS NOT NULL AND warmth IS NOT NULL AND thickness BETWEEN 1 AND 5 AND warmth BETWEEN 1 AND 5)),
CONSTRAINT CK_CLOTHING_4 CHECK ([season_mode] IN ('AUTO','MANUAL')),
CONSTRAINT CK_CLOTHING_5 CHECK ((pattern_id=1 AND pattern_strength=0) OR (pattern_id<>1 AND pattern_strength BETWEEN 1 AND 3)),
CONSTRAINT CK_CLOTHING_6 CHECK (secondary_material_id IS NULL OR (material_id IS NOT NULL AND material_id<>secondary_material_id)),
CONSTRAINT CK_CLOTHING_7 CHECK ([water_resistance] IN ('UNKNOWN','NONE','WATER_REPELLENT','WATERPROOF')),
CONSTRAINT CK_CLOTHING_8 CHECK (image_type IN ('DEFAULT','UPLOAD') OR (image_type='PRODUCT' AND registration_type='BRAND')),
CONSTRAINT CK_CLOTHING_9 CHECK ((registration_type='BRAND' AND product_id IS NOT NULL AND custom_brand IS NULL AND custom_product_code IS NULL) OR (registration_type='CUSTOM' AND product_id IS NULL))
```

## CLOTHING_STYLE · 의류 스타일 태그

- clothing_id → CLOTHING.id
- style_id → STYLE.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| clothing_id | BIGINT | 아니오 | — |
| style_id | BIGINT | 아니오 | — |

```sql
CONSTRAINT PK_CLOTHING_STYLE PRIMARY KEY ([clothing_id], [style_id])
```

## CLOTHING_ROLE · 보유 의류의 실제 역할

- clothing_id → CLOTHING.id
- role_id → WEAR_ROLE.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| clothing_id | BIGINT | 아니오 | — |
| role_id | BIGINT | 아니오 | — |

```sql
CONSTRAINT PK_CLOTHING_ROLE PRIMARY KEY ([clothing_id], [role_id])
```

## CLOTHING_SEASON · 착용 계절

- clothing_id → CLOTHING.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| clothing_id | BIGINT | 아니오 | — |
| season_code | VARCHAR(20) | 아니오 | — |

```sql
CONSTRAINT PK_CLOTHING_SEASON PRIMARY KEY ([clothing_id], [season_code]),
CONSTRAINT CK_CLOTHING_SEASON_0 CHECK ([season_code] IN ('SPRING','SUMMER','FALL','WINTER'))
```

## IMAGE_UPLOAD · 직접 업로드와 소유권

- member_id → MEMBER.id
- clothing_id → CLOTHING.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| member_id | BIGINT | 아니오 | — |
| clothing_id | BIGINT | 예 | — |
| object_key | VARCHAR(512) | 아니오 | — |
| state | VARCHAR(20) | 아니오 | — |
| expires_at | DATETIME2(3) | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |

```sql
CONSTRAINT PK_IMAGE_UPLOAD PRIMARY KEY ([id]),
CONSTRAINT UQ_IMAGE_UPLOAD_0 UNIQUE ([object_key]),
CONSTRAINT CK_IMAGE_UPLOAD_0 CHECK ((state='ATTACHED' AND clothing_id IS NOT NULL) OR (state IN ('PENDING','EXPIRED','DETACHED') AND clothing_id IS NULL))
```

## RULE_VERSION · 추천 규칙 버전


| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| version_name | VARCHAR(50) | 아니오 | — |
| active | BIT | 아니오 | (0) |
| published_at | DATETIME2(3) | 예 | — |
| config_json | NVARCHAR(MAX) | 아니오 | — |

```sql
CONSTRAINT PK_RULE_VERSION PRIMARY KEY ([id]),
CONSTRAINT UQ_RULE_VERSION_0 UNIQUE ([version_name]),
CONSTRAINT CK_RULE_VERSION_0 CHECK (ISJSON(config_json)=1),
CONSTRAINT CK_RULE_VERSION_1 CHECK (active=0 OR published_at IS NOT NULL)
```

## RULE_WEIGHT · 추천 항목별 배점

- version_id → RULE_VERSION.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| version_id | BIGINT | 아니오 | — |
| factor | VARCHAR(20) | 아니오 | — |
| points | TINYINT | 아니오 | — |

```sql
CONSTRAINT PK_RULE_WEIGHT PRIMARY KEY ([version_id], [factor]),
CONSTRAINT CK_RULE_WEIGHT_0 CHECK ([factor] IN ('COLOR','TONE','TEMPERATURE','STYLE','FIT','WEATHER','PATTERN')),
CONSTRAINT CK_RULE_WEIGHT_1 CHECK (points<=100)
```

## COLOR_PAIR · 색상 궁합

- version_id → RULE_VERSION.id
- color_a_id → COLOR.id
- color_b_id → COLOR.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| version_id | BIGINT | 아니오 | — |
| color_a_id | BIGINT | 아니오 | — |
| color_b_id | BIGINT | 아니오 | — |
| score | TINYINT | 아니오 | — |

```sql
CONSTRAINT PK_COLOR_PAIR PRIMARY KEY ([version_id], [color_a_id], [color_b_id]),
CONSTRAINT CK_COLOR_PAIR_0 CHECK (color_a_id<=color_b_id AND score<=10)
```

## FIT_PAIR · 스타일별 핏 점수

- version_id → RULE_VERSION.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| version_id | BIGINT | 아니오 | — |
| style_code | VARCHAR(50) | 아니오 | — |
| upper_fit | VARCHAR(20) | 아니오 | — |
| lower_group | VARCHAR(20) | 아니오 | — |
| lower_fit | VARCHAR(20) | 아니오 | — |
| score | TINYINT | 아니오 | — |

```sql
CONSTRAINT PK_FIT_PAIR PRIMARY KEY ([version_id], [style_code], [upper_fit], [lower_group], [lower_fit]),
CONSTRAINT CK_FIT_PAIR_0 CHECK (score<=15),
CONSTRAINT CK_FIT_PAIR_1 CHECK ([lower_group] IN ('PANTS','SKIRT'))
```

## REC_SESSION · 추천 조건 스냅샷

- member_id → MEMBER.id
- version_id → RULE_VERSION.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| id | BIGINT IDENTITY(1,1) | 아니오 | — |
| member_id | BIGINT | 아니오 | — |
| version_id | BIGINT | 아니오 | — |
| wardrobe_version | BIGINT | 아니오 | — |
| conditions_json | NVARCHAR(MAX) | 아니오 | — |
| created_at | DATETIME2(3) | 아니오 | (SYSUTCDATETIME()) |
| expires_at | DATETIME2(3) | 아니오 | — |

```sql
CONSTRAINT PK_REC_SESSION PRIMARY KEY ([id]),
CONSTRAINT CK_REC_SESSION_0 CHECK (ISJSON(conditions_json)=1),
CONSTRAINT CK_REC_SESSION_1 CHECK (expires_at>created_at AND wardrobe_version>=0)
```

## REC_SEEN · 세션별 노출 이력

- session_id → REC_SESSION.id

| 컬럼 | 타입 | NULL 허용 | 기본값 |
|---|---|---|---|
| session_id | BIGINT | 아니오 | — |
| combination_key | VARCHAR(128) | 아니오 | — |

```sql
CONSTRAINT PK_REC_SEEN PRIMARY KEY ([session_id], [combination_key]),
CONSTRAINT CK_REC_SEEN_0 CHECK (LEN(combination_key)>0)
```

## 추가 인덱스

```sql
CREATE UNIQUE INDEX IX_IMAGE_UPLOAD_clothing_id ON dbo.[IMAGE_UPLOAD] ([clothing_id]) WHERE clothing_id IS NOT NULL;
CREATE UNIQUE INDEX IX_RULE_VERSION_active ON dbo.[RULE_VERSION] ([active]) WHERE active=1;
CREATE UNIQUE INDEX IX_COLOR_quick_order ON dbo.[COLOR] ([quick_order]) WHERE quick_order IS NOT NULL;
CREATE INDEX IX_CLOTHING_member_id_category_id_id ON dbo.[CLOTHING] ([member_id], [category_id], [id]);
CREATE INDEX IX_CLOTHING_member_id_color_id_id ON dbo.[CLOTHING] ([member_id], [color_id], [id]);
CREATE INDEX IX_CLOTHING_STYLE_style_id_clothing_id ON dbo.[CLOTHING_STYLE] ([style_id], [clothing_id]);
CREATE INDEX IX_CLOTHING_SEASON_season_code_clothing_id ON dbo.[CLOTHING_SEASON] ([season_code], [clothing_id]);
CREATE UNIQUE INDEX IX_LOGIN_ACCOUNT_member_id ON dbo.[LOGIN_ACCOUNT] ([member_id]) WHERE provider='EMAIL';
CREATE UNIQUE INDEX IX_REFRESH_SESSION_member_id_family_id ON dbo.[REFRESH_SESSION] ([member_id], [family_id]) WHERE revoked_at IS NULL;
CREATE INDEX IX_REFRESH_SESSION_member_id_expires_at ON dbo.[REFRESH_SESSION] ([member_id], [expires_at]);
CREATE INDEX IX_IMAGE_UPLOAD_state_expires_at ON dbo.[IMAGE_UPLOAD] ([state], [expires_at]);
CREATE INDEX IX_REC_SESSION_expires_at ON dbo.[REC_SESSION] ([expires_at]);
CREATE INDEX IX_BRAND_name ON dbo.[BRAND] ([name], [id]);
CREATE INDEX IX_PRODUCT_search ON dbo.[PRODUCT] ([brand_id], [active], [name]);
CREATE INDEX IX_CLOTHING_product ON dbo.[CLOTHING] ([product_id]) WHERE product_id IS NOT NULL;
```
