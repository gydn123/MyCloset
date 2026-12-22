# MyCloset | 기장

기장은 옷을 입었을 때 밑단이 오는 위치다. 소매 길이, 제품 실측 총장, 옷의 너비를 나타내는 핏과 분리한다. 따로 측정할 필요 없이 평소 입었을 때를 기준으로 선택한다.

## 입력 방식

| 방식 | 소분류 수 | 예시 |
|---|---:|---|
| OPTIONAL | 38 | 상의 17종, 숏·롱패딩을 제외한 아우터 12종, 반바지를 제외한 바지 9종 |
| FIXED | 11 | 숏·롱패딩 2종, 반바지 3종, 스커트 3종, 원피스 3종 |
| NONE | 13 | 신발 11종과 점프슈트·오버롤 |

## 사용자 안내 문구

| 구분 | 선택 기준 |
|---|---|
| 상의 | 크롭은 허리선 위, 세미크롭은 허리선 부근, 레귤러는 골반 부근, 롱은 엉덩이를 덮는 길이 |
| 아우터 | 숏은 허리·골반 부근, 미들은 엉덩이에서 허벅지 부근, 롱은 무릎에서 종아리 부근, 맥시는 발목 부근 |
| 바지 | 숏은 무릎 부근 또는 그 위, 앵클은 발목이 보이는 길이, 레귤러는 발목을 덮고 신발에 닿는 길이, 롱은 신발 위에 밑단이 쌓이는 길이 |

반바지의 숏은 넓은 분류다. 버뮤다팬츠라는 소분류 이름은 유지한다. 일반 데님의 숏과 데님 쇼츠가 중복될 때는 데님 쇼츠를 우선 안내한다. 핏과 기장은 별개라서 와이드 데님에 앵클과 롱 모두 선택할 수 있다. 상품에 적힌 총장 수치만으로 사용자 착용 기장을 결정하지 않는다.

## 구현용 매핑

[기장 선택지와 62개 분류 경로](length-options.json)를 사용한다. 경로는 초기 데이터 연결용이다. 실제 요청에서는 소분류 ID를 쓴다. 착용 역할이 바뀌어도 등록한 카테고리의 기장 그룹을 유지한다.

| 대분류 | 중분류 | 소분류 | 입력 방식 | 그룹 | 고정값 |
|---|---|---|---|---|---|
| 상의 | 티셔츠 | 반팔티 | OPTIONAL | TOP | — |
| 상의 | 티셔츠 | 긴팔티 | OPTIONAL | TOP | — |
| 상의 | 티셔츠 | 민소매 | OPTIONAL | TOP | — |
| 상의 | 티셔츠 | 폴로티 | OPTIONAL | TOP | — |
| 상의 | 셔츠 | 기본 셔츠 | OPTIONAL | TOP | — |
| 상의 | 셔츠 | 옥스퍼드 셔츠 | OPTIONAL | TOP | — |
| 상의 | 셔츠 | 데님 셔츠 | OPTIONAL | TOP | — |
| 상의 | 셔츠 | 오버셔츠 | OPTIONAL | TOP | — |
| 상의 | 니트 | 라운드넥 | OPTIONAL | TOP | — |
| 상의 | 니트 | 브이넥 | OPTIONAL | TOP | — |
| 상의 | 니트 | 터틀넥 | OPTIONAL | TOP | — |
| 상의 | 니트 | 니트 베스트 | OPTIONAL | TOP | — |
| 상의 | 스웨트 | 맨투맨 | OPTIONAL | TOP | — |
| 상의 | 스웨트 | 후드티 | OPTIONAL | TOP | — |
| 상의 | 스웨트 | 후드집업 | OPTIONAL | TOP | — |
| 상의 | 가디건 | 기본 가디건 | OPTIONAL | TOP | — |
| 상의 | 가디건 | 집업 가디건 | OPTIONAL | TOP | — |
| 아우터 | 코트 | 싱글코트 | OPTIONAL | OUTER | — |
| 아우터 | 코트 | 더블코트 | OPTIONAL | OUTER | — |
| 아우터 | 코트 | 더플코트 | OPTIONAL | OUTER | — |
| 아우터 | 코트 | 트렌치코트 | OPTIONAL | OUTER | — |
| 아우터 | 자켓 | 블레이저 | OPTIONAL | OUTER | — |
| 아우터 | 자켓 | 데님자켓 | OPTIONAL | OUTER | — |
| 아우터 | 자켓 | 가죽자켓 | OPTIONAL | OUTER | — |
| 아우터 | 자켓 | 봄버자켓 | OPTIONAL | OUTER | — |
| 아우터 | 패딩 | 숏패딩 | FIXED | OUTER | SHORT |
| 아우터 | 패딩 | 롱패딩 | FIXED | OUTER | LONG |
| 아우터 | 패딩 | 경량패딩 | OPTIONAL | OUTER | — |
| 아우터 | 점퍼 | 바람막이 | OPTIONAL | OUTER | — |
| 아우터 | 점퍼 | 야상 | OPTIONAL | OUTER | — |
| 아우터 | 점퍼 | 플리스 | OPTIONAL | OUTER | — |
| 하의 | 데님 | 일반 데님 | OPTIONAL | PANTS | — |
| 하의 | 데님 | 생지 데님 | OPTIONAL | PANTS | — |
| 하의 | 데님 | 워싱 데님 | OPTIONAL | PANTS | — |
| 하의 | 슬랙스 | 일반 슬랙스 | OPTIONAL | PANTS | — |
| 하의 | 슬랙스 | 밴딩 슬랙스 | OPTIONAL | PANTS | — |
| 하의 | 코튼 팬츠 | 치노팬츠 | OPTIONAL | PANTS | — |
| 하의 | 코튼 팬츠 | 카고팬츠 | OPTIONAL | PANTS | — |
| 하의 | 트레이닝 | 스웨트팬츠 | OPTIONAL | PANTS | — |
| 하의 | 트레이닝 | 조거팬츠 | OPTIONAL | PANTS | — |
| 하의 | 반바지 | 데님 쇼츠 | FIXED | PANTS | SHORT |
| 하의 | 반바지 | 코튼 쇼츠 | FIXED | PANTS | SHORT |
| 하의 | 반바지 | 버뮤다팬츠 | FIXED | PANTS | SHORT |
| 하의 | 스커트 | 미니 | FIXED | SKIRT_DRESS | MINI |
| 하의 | 스커트 | 미디 | FIXED | SKIRT_DRESS | MIDI |
| 하의 | 스커트 | 롱 | FIXED | SKIRT_DRESS | LONG |
| 신발 | 운동화 | 스니커즈 | NONE | — | — |
| 신발 | 운동화 | 러닝화 | NONE | — | — |
| 신발 | 운동화 | 캔버스화 | NONE | — | — |
| 신발 | 구두 | 더비슈즈 | NONE | — | — |
| 신발 | 구두 | 로퍼 | NONE | — | — |
| 신발 | 구두 | 옥스퍼드화 | NONE | — | — |
| 신발 | 부츠 | 첼시부츠 | NONE | — | — |
| 신발 | 부츠 | 워커 | NONE | — | — |
| 신발 | 샌들 | 샌들 | NONE | — | — |
| 신발 | 샌들 | 슬리퍼 | NONE | — | — |
| 신발 | 샌들 | 쪼리 | NONE | — | — |
| 일체형 | 원피스 | 미니 | FIXED | SKIRT_DRESS | MINI |
| 일체형 | 원피스 | 미디 | FIXED | SKIRT_DRESS | MIDI |
| 일체형 | 원피스 | 롱 | FIXED | SKIRT_DRESS | LONG |
| 일체형 | 점프슈트 | 점프슈트 | NONE | — | — |
| 일체형 | 점프슈트 | 오버롤 | NONE | — | — |
