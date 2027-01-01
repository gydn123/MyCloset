package com.mycloset.domain.catalog.service;

import com.mycloset.domain.catalog.dto.response.CatalogResponse.Option;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Role;
import com.mycloset.domain.catalog.repository.CatalogRepository;
import com.mycloset.domain.catalog.repository.CatalogRepository.CategoryRow;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/**
 * SQL Server 없이 분류 트리 조립 규칙을 검증한다.
 * 작성일 2026-12-27
 */
class CatalogServiceTest {

    private final CatalogRepository repository = mock(CatalogRepository.class);
    private final CatalogService service = new CatalogService(repository);

    /**
     * 기본 셔츠의 역할 하나에 해당하는 조회 행을 만든다.
     * 작성일 2026-12-27
     * @param role 셔츠와 연결된 역할
     * @return 역할별 테스트 데이터
     */
    private CategoryRow shirt(Role role) {
        return new CategoryRow(new Option(1, "TOP", "상의"), new Option(7, "CAT_007", "셔츠"),
                new Option(8, "CAT_008", "기본 셔츠"), 2, 2, "UPPER", "OPTIONAL", "TOP", null, role);
    }

    /**
     * 같은 셔츠가 세 행으로 조회되어도 소분류 한 개로 표시한다.
     * 작성일 2026-12-27
     */
    @Test
    void groupsRolesWithoutLosingMultipleDefaults() {
        // 두 개의 기본 역할과 한 개의 추가 역할을 준비한다.
        when(repository.findCategoryRows()).thenReturn(List.of(
                shirt(new Role(1, "INNER", "이너", true)),
                shirt(new Role(2, "MAIN_TOP", "단품", true)),
                shirt(new Role(3, "MID_LAYER", "중간 레이어", false))));

        var categories = service.getCatalog().categories();
        var shirts = categories.getFirst().children().getFirst().children();
        assertEquals(1, shirts.size());

        // 전체 허용 역할과 기본 선택 역할을 각각 비교한다.
        var roles = shirts.getFirst().roles();
        assertEquals(List.of("INNER", "MAIN_TOP", "MID_LAYER"), roles.stream().map(Role::code).toList());
        assertEquals(List.of("INNER", "MAIN_TOP"),
                roles.stream().filter(Role::defaultSelected).map(Role::code).toList());
        verify(repository).findCategoryRows();
    }

    /**
     * 기본 역할이 사라진 소분류와 그 결과 비어 버린 부모를 제외한다.
     * 작성일 2026-12-27
     */
    @Test
    void removesPathWithOnlyOptionalRoles() {
        // 추가 역할이 남아 있어도 이를 기본 역할로 승격하지 않는다.
        when(repository.findCategoryRows()).thenReturn(List.of(shirt(new Role(3, "MID_LAYER", "중간 레이어", false))));
        assertTrue(service.getCatalog().categories().isEmpty());
    }

    /**
     * 신발의 빈 보온성 값과 저장소의 표시 순서를 보존한다.
     * 작성일 2026-12-27
     */
    @Test
    void preservesNullsAndDisplayOrder() {
        // ID가 큰 신발을 앞으로 배치해 ID로 다시 정렬하는 오류를 검출한다.
        var sneaker = new CategoryRow(new Option(65, "SHOES", "신발"), new Option(66, "CAT_066", "운동화"),
                new Option(67, "CAT_067", "스니커즈"), null, null, "NONE", "NONE", null, null,
                new Role(6, "SHOES", "신발", true));
        when(repository.findCategoryRows()).thenReturn(List.of(sneaker, shirt(new Role(1, "INNER", "이너", true))));

        var roots = service.getCatalog().categories();
        assertEquals(2, roots.size());
        assertEquals("SHOES", roots.getFirst().code());
        var leaf = roots.getFirst().children().getFirst().children().getFirst();
        assertNull(leaf.defaultThickness());
        assertNull(leaf.defaultWarmth());
        assertEquals("NONE", leaf.lengthMode());
    }
}
