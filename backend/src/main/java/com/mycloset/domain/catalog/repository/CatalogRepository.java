package com.mycloset.domain.catalog.repository;

import com.mycloset.domain.catalog.dto.response.CatalogResponse.Color;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Option;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Pattern;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Role;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.List;

/**
 * 등록 화면에 표시할 활성 데이터만 조회한다. 모든 정렬은 동순위일 때 ID를 사용한다.
 * 작성일 2026-12-27
 */
@Repository
public class CatalogRepository {

    private final JdbcTemplate jdbc;

    /** 역할 한 개에 대응하는 조회 결과다. 같은 소분류가 여러 행에 나타날 수 있다. 작성일 2026-12-27 */
    public record CategoryRow(Option top, Option middle, Option leaf, Integer thickness,
                              Integer warmth, String fitGroup, String lengthMode,
                              String lengthGroup, String fixedLengthCode, Role role) {}

    /**
     * 프로젝트에 설정된 데이터 소스를 사용하는 JDBC 도구를 주입받는다.
     * 작성일 2026-12-27
     * @param jdbc SQL 실행과 결과 매핑을 담당하는 객체
     */
    public CatalogRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * 대분류부터 소분류까지 경로가 완전한 항목과 활성 역할을 한 번에 읽는다.
     * 작성일 2026-12-27
     * @return 분류별 표시 순서로 정렬한 경로와 역할
     */
    public List<CategoryRow> findCategoryRows() {
        // 물리 FK가 없으므로 부모 ID, 단계, 활성 여부를 각 단계에서 함께 확인한다.
        String sql = """
                SELECT t.id AS top_id, t.code AS top_code, t.name AS top_name,
                       m.id AS mid_id, m.code AS mid_code, m.name AS mid_name,
                       c.id, c.code, c.name, c.default_thickness, c.default_warmth,
                       c.fit_group, c.length_mode, c.length_group, c.fixed_length_code,
                       r.id AS role_id, r.code AS role_code, r.name AS role_name, cr.is_default
                FROM dbo.[CATEGORY] c
                JOIN dbo.[CATEGORY] m ON m.id = c.parent_id AND m.depth = 2 AND m.active = 1
                JOIN dbo.[CATEGORY] t ON t.id = m.parent_id AND t.depth = 1 AND t.active = 1
                JOIN dbo.[CATEGORY_ROLE] cr ON cr.category_id = c.id
                JOIN dbo.[WEAR_ROLE] r ON r.id = cr.role_id AND r.active = 1
                WHERE c.depth = 3 AND c.active = 1 AND t.parent_id IS NULL
                ORDER BY t.sort_order, t.id, m.sort_order, m.id, c.sort_order, c.id, r.sort_order, r.id
                """;

        // 신발에는 두께와 보온성이 없다. getObject로 SQL NULL과 숫자 0을 구분한다.
        // SQL을 실행하고 조회 결과의 각 행을 CategoryRow 객체로 변환
        return jdbc.query(sql, (rs, rowNum) -> new CategoryRow(
                // 대분류 객체 생성
                new Option(rs.getLong("top_id"), rs.getString("top_code"), rs.getString("top_name")),
                // 중분류 객체 생성
                new Option(rs.getLong("mid_id"), rs.getString("mid_code"), rs.getString("mid_name")),
                // 소분류 객체 생성
                new Option(rs.getLong("id"), rs.getString("code"), rs.getString("name")),
                // 기본 두께
                rs.getObject("default_thickness", Integer.class),
                // 기본 보온성
                rs.getObject("default_warmth", Integer.class),
                // 핏 그룹
                rs.getString("fit_group"),
                // 기장 입력 방식
                rs.getString("length_mode"),
                // 기장 그룹
                rs.getString("length_group"),
                // 고정 기장 코드
                rs.getString("fixed_length_code"),
                // 착용 역할 객체 생성
                new Role(rs.getLong("role_id"), rs.getString("role_code"),
                        rs.getString("role_name"), rs.getBoolean("is_default"))));
    }

    /**
     * 전체 색상 순서와 빠른 선택 순서를 분리해서 읽는다.
     * 작성일 2026-12-27
     * @return 화면용 색상과 빠른 선택 순번
     */
    public List<Color> findColors() {
        // 빠른 선택에 없는 색상도 전체 팔레트에는 남긴다.
        return jdbc.query("""
                SELECT id, code, name, hex, quick_order FROM dbo.[COLOR]
                WHERE active = 1 ORDER BY sort_order, id
                """, (rs, rowNum) -> new Color(rs.getLong("id"), rs.getString("code"),
                rs.getString("name"), rs.getString("hex"), rs.getObject("quick_order", Integer.class)));
    }

    /**
     * 추천 계산용 BASE는 선택지에서 제외한다.
     * 작성일 2026-12-27
     * @return 선택 가능한 스타일
     */
    public List<Option> findStyles() {
        return jdbc.query("""
                SELECT id, code, name FROM dbo.[STYLE]
                WHERE active = 1 AND code <> 'BASE' ORDER BY sort_order, id
                """, (rs, rowNum) -> new Option(rs.getLong("id"), rs.getString("code"), rs.getString("name")));
    }

    /**
     * 패턴별 기본 강도와 의류 테이블에서 허용하는 강도를 함께 제공한다.
     * 작성일 2026-12-27
     * @return 활성 패턴과 강도
     */
    public List<Pattern> findPatterns() {
        return jdbc.query("""
                SELECT id, code, name, default_strength FROM dbo.[PATTERN_TYPE]
                WHERE active = 1 ORDER BY sort_order, id
                """, (rs, rowNum) -> {
            // 무지 이외의 패턴에는 0을 선택할 수 없다.
            String code = rs.getString("code");
            List<Integer> strengths = "SOLID".equals(code) ? List.of(0) : List.of(1, 2, 3);
            return new Pattern(rs.getLong("id"), code, rs.getString("name"),
                    rs.getInt("default_strength"), strengths);
        });
    }

    /**
     * 주 소재와 보조 소재가 공유하는 목록을 읽는다.
     * 작성일 2026-12-27
     * @return 기타를 포함한 활성 소재
     */
    public List<Option> findMaterials() {
        return jdbc.query("""
                SELECT id, code, name FROM dbo.[MATERIAL_TYPE]
                WHERE active = 1 ORDER BY sort_order, id
                """, (rs, rowNum) -> new Option(rs.getLong("id"), rs.getString("code"), rs.getString("name")));
    }
}
