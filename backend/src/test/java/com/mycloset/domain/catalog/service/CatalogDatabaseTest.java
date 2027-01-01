package com.mycloset.domain.catalog.service;

import com.mycloset.domain.catalog.dto.response.CatalogResponse;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Leaf;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Role;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;

import java.net.InetAddress;
import java.net.UnknownHostException;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 로컬 SQL Server의 v0.16 초기 데이터와 실제 카탈로그 조회 결과를 대조한다.
 * 작성일 2026-12-27
 */
@SpringBootTest(properties = {
        "MYCLOSET_LOCAL_HTTP=true", "spring.jpa.hibernate.ddl-auto=none", "spring.sql.init.mode=never",
        "spring.flyway.enabled=false", "spring.liquibase.enabled=false"
})
@EnabledIfEnvironmentVariable(named = "MYCLOSET_TEST_DB", matches = ".+")
class CatalogDatabaseTest {

    @Autowired JdbcTemplate jdbc;
    @Autowired CatalogService service;
    private CatalogResponse data;

    /**
     * 테스트를 허용한 로컬 DB인지 확인한 다음 카탈로그를 읽는다.
     * 작성일 2026-12-27
     * @throws UnknownHostException SQL Server의 연결 주소를 해석하지 못한 경우
     */
    @BeforeEach
    void loadLocalCatalog() throws UnknownHostException {
        // 운영 데이터가 아닌 지정한 로컬 DB의 초기 데이터만 검증한다.
        assertEquals(System.getenv("MYCLOSET_TEST_DB"), jdbc.queryForObject("SELECT DB_NAME()", String.class));
        String address = jdbc.queryForObject(
                "SELECT CONVERT(varchar(48), CONNECTIONPROPERTY('local_net_address'))", String.class);
        assertNotNull(address);
        assertTrue(!address.isBlank() && InetAddress.getByName(address).isLoopbackAddress());

        // 테스트 데이터를 생성하거나 기존 행을 변경하지 않는다.
        data = service.getCatalog();
    }

    /**
     * 분류 수, 허용 역할 수, 기본 역할 수와 그룹 코드의 연결을 확인한다.
     * 작성일 2026-12-27
     */
    @Test
    void verifiesSeedHierarchyAndRoles() {
        // 단계별 목록을 펼쳐 같은 소분류가 중복되지 않는지 검사한다.
        var middle = data.categories().stream().flatMap(root -> root.children().stream()).toList();
        var leaves = middle.stream().flatMap(group -> group.children().stream()).toList();
        assertEquals(5, data.categories().size());
        assertEquals(21, middle.size());
        assertEquals(62, leaves.size());
        assertEquals(62, leaves.stream().map(Leaf::id).distinct().count());

        // 기본 역할이 여러 개인 소분류와 추가 선택 역할을 검증한다.
        var roles = leaves.stream().flatMap(leaf -> leaf.roles().stream()).toList();
        assertEquals(86, roles.size());
        assertEquals(77, roles.stream().filter(Role::defaultSelected).count());
        assertEquals(15, leaves.stream().filter(leaf ->
                leaf.roles().stream().filter(Role::defaultSelected).count() > 1).count());

        for (Leaf leaf : leaves) {
            // 선택 가능한 소분류는 기본 역할이 있고 핏 선택지와 연결되어야 한다.
            assertTrue(leaf.roles().stream().anyMatch(Role::defaultSelected), leaf.code());
            assertTrue(data.options().fitGroups().containsKey(leaf.fitGroup()), leaf.code());
            if (!"NONE".equals(leaf.lengthMode())) {
                var lengths = data.options().lengthGroups().get(leaf.lengthGroup());
                assertNotNull(lengths, leaf.code());
                if ("FIXED".equals(leaf.lengthMode())) {
                    assertTrue(lengths.stream().anyMatch(item -> item.code().equals(leaf.fixedLengthCode())),
                            leaf.code());
                }
            }
        }

        // 신발의 NULL이 실제 SQL Server 드라이버를 거쳐도 보존되는지 검사한다.
        var sneaker = leaves.stream().filter(leaf -> leaf.id() == 67).findFirst().orElseThrow();
        assertNull(sneaker.defaultThickness());
        assertNull(sneaker.defaultWarmth());
    }

    /**
     * 화면에서 사용할 공통 선택지와 대표 코드의 값을 검증한다.
     * 작성일 2026-12-27
     */
    @Test
    void verifiesRegistrationOptions() {
        assertEquals(30, data.colors().size());
        assertEquals(9, data.styles().size());
        assertEquals(12, data.patterns().size());
        assertEquals(14, data.materials().size());

        // 빠른 선택은 10개만 제공하고 무지의 강도는 0만 허용한다.
        assertEquals(10, data.colors().stream().filter(color -> color.quickOrder() != null).count());
        var solid = data.patterns().stream().filter(p -> "SOLID".equals(p.code())).findFirst().orElseThrow();
        assertEquals(List.of(0), solid.allowedStrengths());
        assertEquals(List.of("SPRING", "SUMMER", "FALL"), data.options().defaultsByWarmth().get(2));
    }
}
