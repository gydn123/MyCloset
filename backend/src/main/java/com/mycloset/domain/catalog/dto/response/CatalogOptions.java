package com.mycloset.domain.catalog.dto.response;

import java.util.List;
import java.util.Map;

/**
 * v0.16 설계에서 별도 DB 테이블이 없는 등록 선택지다.
 * 핏과 기장은 소분류에 있는 그룹 코드로 찾는다.
 * 작성일 2026-12-27
 */
public record CatalogOptions(
        List<Choice> types,
        List<Level> thicknessLevels,
        List<Level> warmthLevels,
        List<Choice> waterResistanceOptions,
        List<Choice> seasonModes,
        List<Choice> seasons,
        Map<Integer, List<String>> defaultsByWarmth,
        Map<String, List<Choice>> fitGroups,
        Map<String, List<Choice>> lengthGroups
) {
    /** 등록 요청에는 code, 화면 표시에는 name을 사용한다. 작성일 2026-12-27 */
    public record Choice(String code, String name) {}

    /** 두께와 보온성은 각각 독립적인 숫자 단계다. 작성일 2026-12-27 */
    public record Level(int value, String name) {}

    // 모든 목록을 불변으로 구성해 요청마다 같은 선택지를 다시 만들지 않는다.
    public static final CatalogOptions STANDARD = new CatalogOptions(
            List.of(new Choice("MALE", "남성"), new Choice("FEMALE", "여성"), new Choice("UNISEX", "공용")),
            List.of(new Level(1, "매우 얇음"), new Level(2, "얇음"), new Level(3, "보통"),
                    new Level(4, "두꺼움"), new Level(5, "매우 두꺼움")),
            List.of(new Level(1, "매우 낮음"), new Level(2, "낮음"), new Level(3, "보통"),
                    new Level(4, "높음"), new Level(5, "매우 높음")),
            List.of(new Choice("UNKNOWN", "모름"),
                    new Choice("NONE", "방수 기능 없음"),
                    new Choice("WATER_REPELLENT", "발수·생활방수"),
                    new Choice("WATERPROOF", "방수")),
            List.of(new Choice("AUTO", "자동"), new Choice("MANUAL", "직접 선택")),
            List.of(new Choice("SPRING", "봄"),
                    new Choice("SUMMER", "여름"),
                    new Choice("FALL", "가을"),
                    new Choice("WINTER", "겨울")),
            // AUTO에서만 보온성별 계절을 제안한다. 보온성이 없는 신발은 빈 목록으로 시작한다.
            Map.of(1, List.of("SUMMER"),
                   2, List.of("SPRING", "SUMMER", "FALL"),
                   3, List.of("SPRING", "FALL"),
                   4, List.of("FALL", "WINTER"),
                   5, List.of("WINTER")),
            // NONE 그룹은 핏 입력을 생략하고 NOT_APPLICABLE을 사용한다.
            Map.of(
                    "UPPER", List.of(new Choice("SLIM", "슬림"),
                            new Choice("REGULAR", "레귤러"),
                            new Choice("SEMI_OVER", "세미오버"),
                            new Choice("OVER", "오버"),
                            new Choice("LOOSE", "루즈"),
                            new Choice("UNKNOWN", "잘 모르겠어요")),
                    "PANTS", List.of(new Choice("SKINNY", "스키니"),
                            new Choice("SLIM", "슬림"),
                            new Choice("STRAIGHT", "스트레이트"),
                            new Choice("TAPERED", "테이퍼드"),
                            new Choice("SEMI_WIDE", "세미와이드"),
                            new Choice("WIDE", "와이드"),
                            new Choice("BALLOON", "벌룬"),
                            new Choice("UNKNOWN", "잘 모르겠어요")),
                    "SKIRT", List.of(new Choice("H_LINE", "H라인"),
                            new Choice("A_LINE", "A라인"),
                            new Choice("FLARE", "플레어"),
                            new Choice("UNKNOWN", "잘 모르겠어요")),
                    "NONE", List.of(new Choice("NOT_APPLICABLE", "해당 없음"))),
            // FIXED인 경우 소분류의 fixedLengthCode를 사용한다.
            Map.of(
                    "TOP", List.of(new Choice("CROP", "크롭"),
                            new Choice("SEMI_CROP", "세미크롭"),
                            new Choice("REGULAR", "레귤러"),
                            new Choice("LONG", "롱")),
                    "OUTER", List.of(new Choice("SHORT", "숏"),
                            new Choice("MIDDLE", "미들"),
                            new Choice("LONG", "롱"),
                            new Choice("MAXI", "맥시")),
                    "PANTS", List.of(new Choice("SHORT", "숏"),
                            new Choice("ANKLE", "앵클"),
                            new Choice("REGULAR", "레귤러"),
                            new Choice("LONG", "롱")),
                    "SKIRT_DRESS", List.of(new Choice("MINI", "미니"),
                            new Choice("MIDI", "미디"),
                            new Choice("LONG", "롱")))
    );
}
