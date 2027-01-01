package com.mycloset.domain.catalog.dto.response;

import java.util.List;

/**
 * 브랜드 등록과 커스텀 등록이 공통으로 사용하는 선택지다.
 * 작성일 2026-12-27
 */
public record CatalogResponse(
        List<Group<Group<Leaf>>> categories,
        List<Color> colors,
        List<Option> styles,
        List<Pattern> patterns,
        List<Option> materials,
        CatalogOptions options
) {
    /** 대분류의 자식은 중분류이고, 중분류의 자식은 소분류다. 작성일 2026-12-27 */
    public record Group<T>(long id, String code, String name, List<T> children) {}

    /** 의류 등록 시 categoryId로 보낼 수 있는 소분류다. 작성일 2026-12-27 */
    public record Leaf(long id, String code, String name, Integer defaultThickness,
                       Integer defaultWarmth, String fitGroup, String lengthMode,
                       String lengthGroup, String fixedLengthCode, List<Role> roles) {}

    /** 목록 전체가 허용 역할이며 여러 역할이 기본 선택일 수 있다. 작성일 2026-12-27 */
    public record Role(long id, String code, String name, boolean defaultSelected) {}

    /** 빠른 선택에 없는 색상은 quickOrder가 null이다. 작성일 2026-12-27 */
    public record Color(long id, String code, String name, String hex, Integer quickOrder) {}

    /** 무지는 강도 0만 허용하고 다른 패턴은 1부터 3까지 허용한다. 작성일 2026-12-27 */
    public record Pattern(long id, String code, String name, int defaultStrength,
                          List<Integer> allowedStrengths) {}

    /** 식별자와 코드, 화면 표시명을 함께 전달한다. 작성일 2026-12-27 */
    public record Option(long id, String code, String name) {}
}
