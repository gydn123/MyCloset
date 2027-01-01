package com.mycloset.domain.catalog.controller;

import com.mycloset.domain.catalog.dto.response.CatalogResponse;
import com.mycloset.domain.catalog.service.CatalogService;
import com.mycloset.global.response.ApiResponse;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 인증된 회원에게 의류 등록 선택지를 제공한다.
 * 작성일 2026-12-27
 */
@RestController
public class CatalogController {

    private final CatalogService service;

    /**
     * 등록 선택지를 조립하는 서비스를 주입받는다.
     * 작성일 2026-12-27
     * @param service 카탈로그 조회 서비스
     */
    public CatalogController(CatalogService service) {
        this.service = service;
    }

    /**
     * 브랜드와 커스텀 등록 화면에서 사용할 공통 데이터를 조회한다.
     * 작성일 2026-12-27
     * @return 공통 성공 응답으로 감싼 선택지
     */
    @GetMapping("/api/catalog")
    public ApiResponse<CatalogResponse> catalog() {
        // 기존 SecurityConfig가 인증을 확인한다. 공용 목록이므로 회원 ID는 받지 않는다.
        CatalogResponse data = service.getCatalog();

        // 다른 API와 같은 형식으로 data에 담아 반환한다.
        return ApiResponse.ok(data);
    }
}
