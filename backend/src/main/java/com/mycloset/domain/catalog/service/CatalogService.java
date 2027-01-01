package com.mycloset.domain.catalog.service;

import com.mycloset.domain.catalog.dto.response.CatalogOptions;
import com.mycloset.domain.catalog.dto.response.CatalogResponse;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Group;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Leaf;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Option;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Role;
import com.mycloset.domain.catalog.repository.CatalogRepository;
import com.mycloset.domain.catalog.repository.CatalogRepository.CategoryRow;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static java.util.stream.Collectors.groupingBy;
import static java.util.stream.Collectors.toList;

/**
 * 분류와 역할을 등록 화면에서 바로 사용할 수 있는 3단계 트리로 조립한다.
 * 작성일 2026-12-27
 */
@Service
public class CatalogService {

    private final CatalogRepository repository;

    /**
     * 등록 기준 데이터를 읽을 저장소를 주입받는다.
     * 작성일 2026-12-27
     * @param repository 카탈로그 조회 저장소
     */
    public CatalogService(CatalogRepository repository) {
        this.repository = repository;
    }

    /**
     * 의류 수나 분류 수와 무관하게 다섯 번의 조회로 선택지를 만든다.
     * 작성일 2026-12-27
     * @return 분류 트리와 공통 선택지
     */
    @Transactional(readOnly = true)
    public CatalogResponse getCatalog() {
        // 소분류마다 다시 조회하지 않고 역할까지 한꺼번에 읽는다.
        List<CategoryRow> rows = repository.findCategoryRows();

        // DB에서 관리하는 선택지와 설계 문서의 고정 선택지를 한 응답에 담는다.
        return new CatalogResponse(buildTree(rows), repository.findColors(), repository.findStyles(),
                repository.findPatterns(), repository.findMaterials(), CatalogOptions.STANDARD);
    }

    /**
     * 같은 소분류의 역할을 모으고 비어 있는 경로를 제외한다.
     * 작성일 2026-12-27
     * @param rows 분류와 역할의 표시 순서로 정렬된 조회 결과
     * @return 대분류, 중분류, 소분류 순서의 트리
     */
    private List<Group<Group<Leaf>>> buildTree(List<CategoryRow> rows) {
        // 이름이 같은 소분류도 ID가 다르면 구분한다. LinkedHashMap으로 SQL 순서를 유지한다.
        Map<Long, List<CategoryRow>> byLeaf = rows.stream()
                .collect(groupingBy(row -> row.leaf().id(), LinkedHashMap::new, toList()));

        // 대분류마다 중분류를, 중분류마다 소분류 목록을 보관한다.
        Map<Option, Map<Option, List<Leaf>>> tree = new LinkedHashMap<>();
        for (List<CategoryRow> group : byLeaf.values()) {
            // 같은 소분류에 속한 모든 역할을 기본 선택 여부와 함께 유지한다.
            List<Role> roles = group.stream().map(CategoryRow::role).toList();

            // 활성 기본 역할이 사라진 경우 임의의 역할로 대체하지 않는다.
            if (roles.stream().noneMatch(Role::defaultSelected)) {
                continue;
            }

            // 같은 소분류의 모든 행은 역할을 제외한 분류 정보가 같다.
            CategoryRow row = group.getFirst();
            Option item = row.leaf();
            Leaf leaf = new Leaf(item.id(), item.code(), item.name(), row.thickness(), row.warmth(),
                    row.fitGroup(), row.lengthMode(), row.lengthGroup(), row.fixedLengthCode(), roles);

            // 처음 만난 부모만 생성한다. 유효한 소분류가 없는 부모는 만들지 않는다.
            tree.computeIfAbsent(row.top(), key -> new LinkedHashMap<>())
                    .computeIfAbsent(row.middle(), key -> new ArrayList<>())
                    .add(leaf);
        }

        // 조립용 Map을 JSON 배열에 대응하는 목록으로 변환한다.
        List<Group<Group<Leaf>>> result = new ArrayList<>();
        tree.forEach((top, middles) -> {
            List<Group<Leaf>> children = new ArrayList<>();
            middles.forEach((middle, leaves) ->
                    children.add(new Group<>(middle.id(), middle.code(), middle.name(), List.copyOf(leaves))));
            result.add(new Group<>(top.id(), top.code(), top.name(), List.copyOf(children)));
        });
        return List.copyOf(result);
    }
}
