# MyCloset | HTTP API 초안

Axios의 baseURL은 /api다. 아래 표는 /api 뒤의 상대 경로만 표시한다. 회원가입·로그인 외에는 인증이 필요하다. 갱신과 로그아웃은 갱신 쿠키를 검증한다. 일반 요청에서는 서버가 액세스 토큰에서 회원을 식별한다.

| 메서드 | 경로 | 요청 또는 주요 처리 | 성공 |
|---|---|---|---|
| POST | /auth/signup | email, password, nickname | 201 memberId |
| POST | /auth/login | email, password | 200 accessToken, 갱신 쿠키 |
| POST | /auth/refresh | 갱신 쿠키 검증 및 교체 | 200 새 토큰 |
| POST | /auth/logout | 갱신 세션 폐기와 쿠키 제거 | 204 |
| GET / PUT | /me/preferences | preferenceType, regionCode, orderedStyleIds | 200 설정 |
| GET | /catalog | 분류별 역할, 색상, 계절, 핏, 스타일 등 | 200 선택지 |
| POST | /images/presign | contentType, sizeBytes | 201 uploadId, putUrl, expiresAt |
| POST | /clothing | 등록 폼, 선택한 uploadId | 201 id |
| GET | /clothing | categoryId, colorId, season, styleId, page, size | 200 items, total, categoryCounts |
| GET | /clothing/{id} | 소유자 확인, 이미지 조회 URL 발급 | 200 상세 |
| PUT | /clothing/{id} | 전체 수정 폼 및 선택적 이미지 교체 | 200 상세 |
| DELETE | /clothing/{id} | 연관 정보 정리 | 204 |
| POST | /recommendations | regionCode, 선택적 styleId | 200 추천 세션과 목록 |
| POST | /recommendations/{sessionId}/next | 동일 조건에서 미노출 후보 조회 | 200 추가 목록 |

S3 전송은 putUrl로 직접 PUT한다. 이 요청에 서비스용 Authorization 헤더를 전송하지 않는다. 서명된 URL은 응답에서만 사용하고 저장하지 않는다.

## 의류 등록 요청 예시

숫자 ID는 설명용이다. 실제 선택값은 catalog 응답을 사용한다.

```json
{
  "name": "화이트 셔츠",
  "categoryId": 21,
  "typeCode": "UNISEX",
  "colorId": 2,
  "thickness": "LIGHT",
  "pattern": "SOLID",
  "fit": "REGULAR",
  "roles": ["INNER", "MAIN_TOP"],
  "styleIds": [1, 2],
  "seasons": ["SPRING", "FALL"],
  "uploadId": 31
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
