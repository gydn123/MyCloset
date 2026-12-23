# MyCloset | HTTP API 초안

Axios의 baseURL은 /api다. 아래 표는 /api 뒤의 상대 경로만 표시한다. 회원가입·로그인 외에는 인증이 필요하다. 갱신과 로그아웃은 갱신 쿠키를 검증한다. 일반 요청에서는 서버가 액세스 토큰에서 회원을 식별한다.

| 메서드 | 경로 | 요청 또는 주요 처리 | 성공 |
|---|---|---|---|
| POST | /auth/signup | email, password, nickname | 201 memberId |
| POST | /auth/login | email, password | 200 accessToken, 갱신 쿠키 |
| POST | /auth/refresh | 갱신 쿠키 검증 및 교체 | 200 새 토큰 |
| POST | /auth/logout | 갱신 세션 폐기와 쿠키 제거 | 204 |
| GET / PUT | /me/preferences | preferenceType, regionCode, orderedStyleIds | 200 설정 |
| GET | /catalog | 3단계 분류와 소분류별 허용·기본 역할, 색상, 계절, 핏, 스타일 등 | 200 선택지 |
| POST | /images/presign | contentType, sizeBytes | 201 uploadId, putUrl, expiresAt |
| GET | /brands | 선택적 keyword, page, size | 200 활성 브랜드 목록 |
| GET | /products/search | brandId 필수, productCode 또는 productName 선택, page, size | 200 items, 색상별 후보와 자동 입력 가능 속성 |
| POST | /clothing | 등록 폼, registrationType, imageType, 필요 시 productId 또는 uploadId | 201 id |
| GET | /clothing | categoryId, colorId, season, styleId, page, size | 200 items, total, categoryCounts |
| GET | /clothing/{id} | 소유자 확인, 이미지 조회 URL 발급 | 200 상세 |
| PUT | /clothing/{id} | 전체 수정 폼 및 선택적 이미지 교체 | 200 상세 |
| DELETE | /clothing/{id} | 연관 정보 정리 | 204 |
| POST | /clothing/style-suggestions | 등록 전 속성으로 스타일 조회 | 200 제안 목록 |
| POST | /recommendations | regionCode, 선택적 styleId | 200 추천 세션과 목록 |
| POST | /recommendations/{sessionId}/next | 동일 조건에서 미노출 후보 조회 | 200 추가 목록 |

S3 전송은 putUrl로 직접 PUT한다. 이 요청에 서비스용 Authorization 헤더를 전송하지 않는다. 서명된 URL은 응답에서만 사용하고 저장하지 않는다.

## 의류 등록 요청 예시

숫자 ID는 설명용이다. 실제 선택값은 catalog 응답을 사용한다.

```json
{
  "registrationType": "CUSTOM",
  "name": "화이트 셔츠",
  "categoryId": 9,
  "typeCode": "UNISEX",
  "colorId": 5,
  "thickness": 2,
  "warmth": 2,
  "material": "COTTON",
  "secondaryMaterial": "POLYESTER",
  "waterResistance": "UNKNOWN",
  "pattern": "SOLID",
  "patternStrength": 0,
  "fit": "REGULAR",
  "lengthCode": null,
  "roles": ["INNER", "MAIN_TOP"],
  "styleIds": [1, 2],
  "seasonMode": "MANUAL",
  "seasons": ["SPRING", "FALL"],
  "imageType": "DEFAULT"
}
```

## 추천 응답 예시

```json
{
  "sessionId": 302,
  "weather": {"region": "서울", "temperatureC": 13, "condition": "CLEAR", "observedAt": "2026-10-15T08:00:00+09:00"},
  "items": [{
    "score": 94,
    "pieces": [
      {"id": 7, "role": "MAIN_TOP", "name": "아이보리 니트"},
      {"id": 11, "role": "BOTTOM", "name": "차콜 슬랙스"},
      {"id": 18, "role": "OUTER", "name": "블랙 블루종"},
      {"id": 20, "role": "SHOES", "name": "블랙 더비슈즈"}
    ],
    "reasons": ["밝은 상의와 어두운 하의가 대비돼요.", "선호하는 미니멀 스타일에 맞아요."]
  }],
  "hasMore": false,
  "warnings": []
}
```

## 오류와 빈 결과

| HTTP | 코드 | 처리 |
|---|---|---|
| 400 | INVALID_FIELD | 오류 필드와 사유 반환 |
| 401 | AUTH_REQUIRED | 갱신 실패 시 로그인 유도 |
| 404 | RESOURCE_NOT_FOUND | 대상이 없거나 다른 회원의 리소스 |
| 409 | EMAIL_EXISTS / WARDROBE_CHANGED | 이메일 수정 또는 추천 새로 시작 |
| 410 | SESSION_EXPIRED | 만료된 추천 세션 재생성 |
| 503 | WEATHER_UNAVAILABLE | 날씨 조회 재시도 |

조합이 없으면 200과 빈 items를 반환한다. 첫 요청의 구성 부족은 INSUFFICIENT_ITEMS, 다음 요청의 소진은 EXHAUSTED, 신발 미보유는 NO_SHOES로 구분한다.

## 상품 검색과 저장

GET /api/brands?keyword=예시 → GET /api/products/search?brandId=1&productCode=SH-01 순서로 호출한다. 아래는 개발 샘플을 빈 상품 테이블에 한 번 적재한 예시다. 실제 ID는 응답에서 읽는다.

```json
{"items":[
{"productId":1,"brandId":1,"brand":"예시브랜드","productCode":"SH-01","variantCode":"WH","productName":"옥스퍼드 셔츠","categoryId":9,"colorId":5,"material":"COTTON","imageUrl":null},
{"productId":2,"brandId":1,"brand":"예시브랜드","productCode":"SH-01","variantCode":"NV","productName":"옥스퍼드 셔츠","categoryId":9,"colorId":13,"material":"COTTON","imageUrl":null}
],"total":2}
```

브랜드 등록 요청 예시다. 사진이 없는 상품도 등록할 수 있다.

```json
{"registrationType":"BRAND","productId":1,"imageType":"DEFAULT","name":"화이트 셔츠","categoryId":9,"typeCode":"UNISEX","colorId":5,"thickness":2,"warmth":2,"pattern":"SOLID","patternStrength":0,"fit":"REGULAR","roles":["INNER","MAIN_TOP"],"material":"COTTON"}
```

- POST와 PUT은 [등록 규칙](20-registration.md)을 따른다. 서버는 productId로 브랜드와 옵션을 재조회한다. 요청에서 임의 상품 URL이나 공유 데이터 변경을 받지 않는다.
- CUSTOM은 productId가 없으며 customBrand, customProductCode를 선택 입력한다. PRODUCT 사진은 BRAND 전용이다. UPLOAD는 새 사진에 uploadId가 필요하고 기존 사진은 소유권을 확인한다.
- 잘못된 조합은 400 INVALID_FIELD, 없는 상품은 404 PRODUCT_NOT_FOUND, 신규 연결 시 비활성 상품은 409 PRODUCT_UNAVAILABLE이다. 검색 결과가 없으면 200과 빈 목록을 반환한다.
- 목록과 상세에서 상품 정보는 필요 시 LEFT JOIN으로 조회한다. 브랜드나 상품이 누락돼도 보유 의류를 숨기지 않는다. 표시 가능한 사진이 없으면 기본 이미지를 쓴다.

## 분류 API 계약

GET /catalog의 categories 배열은 id, parentId, depth, code, name을 제공한다. 소분류에는 allowedRoles와 defaultRoles를 제공한다. 아래 ID는 예시다.

```json
{"id":9,"parentId":7,"depth":3,"code":"OXFORD_SHIRT","fitGroup":"UPPER","lengthMode":"OPTIONAL","lengthGroup":"TOP","fixedLengthCode":null,"defaultThickness":2,"defaultWarmth":2,"name":"옥스퍼드 셔츠","allowedRoles":["INNER","MAIN_TOP","MID_LAYER"],"defaultRoles":["INNER","MAIN_TOP"]}
```

POST와 PUT은 활성 소분류의 categoryId와 사용자가 확정한 roles를 받는다. 역할은 중복 없이 한 개 이상이며 모두 허용 목록에 있어야 한다. 기장 lengthCode는 선택이다. 목록 필터는 상위 분류 선택 시 모든 하위 소분류를 포함한다.

## 색상 계약

GET /catalog의 colors 배열은 id, code, name, hex, quickOrder를 제공한다. POST와 PUT은 colorId 필수, secondaryColorId 선택이다. PUT에서 null은 보조색 삭제다. 상품 검색에서 색상이 불명확하면 colorId를 null로 반환하고 사용자 선택을 기다린다. 목록 색상 필터는 대표색 기준이다.

## 두께와 보온성 계약 변경

v0.4의 문자열 예시 LIGHT는 v0.5에서 정수 2로 변경한다. GET /catalog의 소분류는 defaultThickness와 defaultWarmth를 반환한다. 등록·전체 수정 요청과 상세 응답은 thickness와 warmth를 사용한다. 신발은 둘 다 null, 나머지는 각각 1~5 정수다. 잘못된 입력은 400 INVALID_FIELD로 반환한다. 외부 상품명에서 임의로 등급을 추론하지 않는다.

## 핏 계약

GET /catalog의 소분류에는 fitGroup을 포함한다. 최상위 fitGroups는 그룹별 코드와 표시명 목록이다. POST·PUT /clothing과 상세 응답은 fit 문자열 하나를 사용한다. UI는 입력을 건너뛴 경우 UNKNOWN을, NONE 그룹이면 NOT_APPLICABLE을 보낸다. 누락 또는 그룹과 맞지 않는 값은 400 INVALID_FIELD로 응답한다.

## 기장 API

GET /catalog는 lengthGroups와 소분류별 lengthMode, lengthGroup, fixedLengthCode를 제공한다. POST 및 전체 수정 PUT에서 lengthCode는 선택형의 사용자 입력 전용이다. 생략 또는 null은 선택 해제다. 허용 목록 밖의 코드 또는 고정·미사용 분류의 null 이외 입력은 400 INVALID_FIELD로 반환한다.

상세 응답에서 lengthCode는 저장된 사용자 값, effectiveLengthCode는 표시용 계산값이다. 수정 요청에 계산값을 복사하지 않는다. 롱패딩의 응답 예시는 아래와 같다.

```json
{"lengthMode":"FIXED","lengthGroup":"OUTER","lengthCode":null,"effectiveLengthCode":"LONG"}
```

## 패턴 API

GET /catalog의 patterns 배열은 code, name, defaultStrength, allowedStrengths를 제공한다. POST·PUT /clothing에 pattern은 필수다. patternStrength는 정수이며 POST에서 생략하거나 PUT에서 종류를 바꾸며 생략하면 해당 기본값을 적용한다. PUT에서 종류가 같고 강도를 생략하면 저장값을 유지한다. 명시적 null과 허용되지 않는 조합은 400 INVALID_FIELD다. 상세 응답은 두 필드를 모두 반환한다.

```json
{"pattern":"LOGO","patternStrength":3}
```

## 소재와 방수 API

GET /catalog는 materials와 waterResistanceOptions를 반환한다. 각 항목은 code, name으로 구성한다. POST·전체 수정 PUT /clothing, 상품 검색과 상세 응답에서 material, secondaryMaterial, waterResistance를 사용한다. 등록·전체 수정에서 생략한 소재는 null, 생략한 방수는 UNKNOWN으로 처리한다. 수정 폼은 유지할 값을 다시 전송한다. 방수에 명시적 null, 잘못된 코드, 중복 소재, 보조 소재 단독 입력은 400 INVALID_FIELD다.

## 계절 API

GET /catalog는 [계절 코드와 기본값](season-options.json)을 제공한다. 상세 응답에는 seasonMode와 최종 seasons 배열을 포함한다.

| 요청 | 처리 |
|---|---|
| POST에서 두 필드 생략 | AUTO로 등록 |
| PUT에서 두 필드 생략 | 기존 모드 유지. AUTO는 보온성이 변경되면 다시 계산하고 MANUAL은 기존 배열 유지 |
| seasonMode가 AUTO | 서버가 보온성으로 계산한다. 함께 보낸 seasons 배열은 사용하지 않는다 |
| seasonMode가 MANUAL 또는 모드 없이 seasons만 전달 | 중복 없는 배열을 저장한다. 빈 배열은 직접 해제다 |
| MANUAL에서 배열 누락, 명시적 null, 잘못된 모드 또는 직접 선택 배열의 중복·미등록 코드 | 400 INVALID_FIELD |

GET /clothing?season=SPRING&season=FALL은 봄 또는 가을 의류를 조회한다. 다른 필터와는 AND로 결합한다. season을 생략하면 계절 제한이 없다. 미등록 필터 코드는 400 INVALID_FIELD다.

## 의류 스타일 제안 API

POST /api/clothing/style-suggestions는 저장 없이 실행한다. 기존 catalog의 ID와 핏·패턴 규칙을 검증한다. 잘못된 조합은 400 INVALID_FIELD다. 응답 순서는 제안 순위다. 점수는 내부 비교용이며 화면에는 근거만 표시한다. 아래 ID는 예시다.

```json
{"categoryId":9,"colorId":5,"fit":"REGULAR","pattern":"SOLID","patternStrength":0}
```

```json
{"ruleVersion":"style-1","suggestions":[
 {"styleId":1,"code":"MINIMAL","score":9,"reasons":["화이트 무지","레귤러핏"]},
 {"styleId":6,"code":"BUSINESS_CASUAL","score":8,"reasons":["옥스퍼드 셔츠","레귤러핏"]},
 {"styleId":9,"code":"CLASSIC","score":7,"reasons":["옥스퍼드 셔츠","무지"]}
]}
```

기준을 넘는 후보가 없으면 200과 빈 suggestions 배열을 반환한다. 등록과 전체 수정에서는 최종 styleIds 배열을 보낸다. 빈 배열은 미지정이다. 중복 또는 비활성 ID는 거부한다. 제안 결과를 따로 저장하거나 회원 선호 API를 호출하지 않는다.

## 회원 상태와 인증

가입 시 email, password, nickname이 필수다. 중복 닉네임은 허용한다. 로그인과 갱신의 accessToken 유효기간은 1,800초이며 갱신 쿠키는 로그인에서 시작한 14일의 남은 기간만 사용한다. 로그인 기기별로 별도 세션을 생성한다. POST /auth/logout은 현재 로그인만 종료한다. DELETE /me는 본인 재인증 후 탈퇴로 전환하고 모든 갱신 세션을 폐기하며 성공 시 204를 반환한다. 실패한 갱신은 401, 인증된 상태에서 정지·탈퇴가 확인된 보호 요청은 403으로 처리한다. 자세한 규칙은 [회원 정책](17-account.md)을 따른다.

## v0.14 패턴·소재 저장 매핑

등록·수정·조회 JSON 키와 문자열 값은 유지한다. 서비스가 패턴·소재 코드와 ID를 상호 변환한다.

| API | CLOTHING | 참조 |
|---|---|---|
| pattern | pattern_id | PATTERN_TYPE.id |
| material | material_id | MATERIAL_TYPE.id |
| secondaryMaterial | secondary_material_id | MATERIAL_TYPE.id |

해당 코드를 찾지 못하거나 새로 선택한 코드가 비활성이면 400 INVALID_FIELD를 반환한다. 기존 의류에 저장된 비활성 항목을 그대로 유지하는 수정은 허용한다. 소재가 없으면 ID도 null이다. 추천 규칙은 조회한 코드로 평가한다.
