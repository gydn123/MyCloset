package com.mycloset.domain.catalog.controller;

import com.mycloset.domain.catalog.dto.response.CatalogOptions;
import com.mycloset.domain.catalog.dto.response.CatalogResponse;
import com.mycloset.domain.catalog.dto.response.CatalogResponse.Color;
import com.mycloset.domain.catalog.service.CatalogService;
import com.mycloset.domain.member.entity.Member;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.config.SecurityConfig;
import com.mycloset.global.security.jwt.JwtConfig;
import com.mycloset.global.security.jwt.JwtTokenService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.HttpHeaders;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;

import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * 실제 보안 필터와 JWT 발급기를 사용해 카탈로그 요청을 검증한다.
 * 작성일 2026-12-27
 */
@WebMvcTest
@ContextConfiguration(classes = {CatalogController.class, SecurityConfig.class, JwtConfig.class})
class CatalogControllerTest {

    @Autowired MockMvc mvc;
    @Autowired JwtTokenService tokens;
    @MockitoBean MemberRepository members;
    @MockitoBean CatalogService service;

    /**
     * 로컬 환경변수에 의존하지 않는 테스트용 JWT 설정을 등록한다.
     * 작성일 2026-12-27
     * @param registry 테스트 컨텍스트의 동적 설정 저장소
     */
    @DynamicPropertySource
    static void configureJwt(DynamicPropertyRegistry registry) {
        // 테스트가 실행될 때마다 메모리에서만 사용할 키를 생성한다.
        byte[] key = new byte[32];
        new SecureRandom().nextBytes(key);
        String encoded = Base64.getEncoder().encodeToString(key);
        registry.add("mycloset.jwt.secret-base64", () -> encoded);
        registry.add("mycloset.jwt.issuer", () -> "https://auth.mycloset.example");
        registry.add("mycloset.jwt.audience", () -> "mycloset-api");
        registry.add("mycloset.jwt.access-ttl", () -> "30m");
    }

    /**
     * 토큰이 없으면 서비스 호출 전에 요청을 차단한다.
     * 작성일 2026-12-27
     * @throws Exception MVC 요청 처리에 실패한 경우
     */
    @Test
    void requiresAccessToken() throws Exception {
        mvc.perform(get("/api/catalog"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));

        // 인증되지 않은 요청은 회원 정보와 선택지를 조회하지 않는다.
        verifyNoInteractions(members, service);
    }

    /**
     * 유효한 토큰도 회원이 조회되지 않으면 거절한다.
     * 작성일 2026-12-27
     * @throws Exception MVC 요청 처리에 실패한 경우
     */
    @Test
    void rejectsMissingMember() throws Exception {
        when(members.findById(7L)).thenReturn(Optional.empty());

        // 실제 서명된 토큰으로 요청해서 회원 확인 단계까지 진행한다.
        mvc.perform(get("/api/catalog")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokens.issueAccessToken(7)))
                .andExpect(status().isUnauthorized());
        verify(members).findById(7L);
        verifyNoInteractions(service);
    }

    /**
     * 활성 회원에게 공통 응답 형식으로 선택지를 전달한다.
     * 작성일 2026-12-27
     * @throws Exception MVC 요청 처리에 실패한 경우
     */
    @Test
    void returnsCatalogForActiveMember() throws Exception {
        // DB 대신 회원과 화면에 표시할 화이트 색상을 준비한다.
        when(members.findById(7L)).thenReturn(Optional.of(Member.register("closet-user", Instant.now())));
        Color white = new Color(5, "WHITE", "화이트", "#FFFFFF", 2);
        when(service.getCatalog()).thenReturn(new CatalogResponse(List.of(), List.of(white),
                List.of(), List.of(), List.of(), CatalogOptions.STANDARD));

        // JWT 인증 결과와 JSON에 포함된 색상, 핏, 자동 계절을 함께 검사한다.
        mvc.perform(get("/api/catalog")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokens.issueAccessToken(7)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.colors[0].hex").value("#FFFFFF"))
                .andExpect(jsonPath("$.data.options.fitGroups.UPPER[1].code").value("REGULAR"))
                .andExpect(jsonPath("$.data.options.defaultsByWarmth['2'][1]").value("SUMMER"));
        verify(service).getCatalog();
    }
}
