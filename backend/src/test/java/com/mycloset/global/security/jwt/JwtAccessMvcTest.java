package com.mycloset.global.security.jwt;

import com.mycloset.domain.auth.controller.SessionController;
import com.mycloset.domain.auth.service.IssuedTokens;
import com.mycloset.domain.auth.service.LoginService;
import com.mycloset.domain.auth.service.RefreshSessionService;
import com.mycloset.domain.member.controller.MeController;
import com.mycloset.domain.member.entity.Member;
import com.mycloset.domain.member.entity.MemberStatus;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.config.SecurityConfig;
import com.mycloset.global.controller.CsrfController;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.HttpHeaders;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * 실제 JWT 발급기, 디코더, 필터 체인과 컨트롤러를 연결한다.
 * 회원 조회와 로그인 및 갱신 서비스는 DB 없이 검증할 수 있도록 대체한다.
 * 작성일 2026-12-26
 */
@WebMvcTest
@ContextConfiguration(classes = {
        SecurityConfig.class, JwtConfig.class, MeController.class,
        CsrfController.class, SessionController.class
})
class JwtAccessMvcTest {
    @Autowired MockMvc mvc;
    @Autowired JwtTokenService tokens;
    @Autowired JwtEncoder encoder;
    @Autowired JwtDecoder decoder;
    @Autowired JwtProperties properties;
    @MockitoBean MemberRepository members;
    @MockitoBean LoginService login;
    @MockitoBean RefreshSessionService sessions;

    /**
     * 테스트 전용 키를 메모리에서 생성하여 로컬 비밀값과 분리한다.
     * 작성일 2026-12-26
     * @param registry 테스트 설정 저장소
     */
    @DynamicPropertySource
    static void configureJwt(DynamicPropertyRegistry registry) {
        byte[] key = new byte[32];
        new SecureRandom().nextBytes(key);
        String encoded = Base64.getEncoder().encodeToString(key);
        registry.add("mycloset.jwt.secret-base64", () -> encoded);
        registry.add("mycloset.jwt.issuer", () -> "https://auth.mycloset.example");
        registry.add("mycloset.jwt.audience", () -> "mycloset-api");
        registry.add("mycloset.jwt.access-ttl", () -> "30m");
    }

    /**
     * 실제 발급기의 시계만 과거로 지정해 만료된 토큰을 준비한다.
     * 작성일 2026-12-26
     * @return 만료된 토큰이 들어 있는 Authorization 헤더 값
     */
    private String expiredHeader() {
        Clock past = Clock.fixed(Instant.parse("2020-01-01T00:00:00Z"), ZoneOffset.UTC);
        var oldIssuer = new JwtTokenService(encoder, decoder, properties, past);
        return "Bearer " + oldIssuer.issueAccessToken(7);
    }

    /**
     * Refresh Token 쿠키만으로 보호 API에 접근할 수 없는지 확인한다.
     * 작성일 2026-12-26
     */
    @Test
    void refreshCookieCannotAuthenticateMe() throws Exception {
        mvc.perform(get("/api/me").cookie(new Cookie("MC_REFRESH", "old")))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string(HttpHeaders.WWW_AUTHENTICATE, "Bearer"))
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));
        verifyNoInteractions(members, sessions);
    }

    /**
     * 인증된 본인의 정보만 반환하고 다음 요청에는 인증이 남지 않는지 확인한다.
     * 작성일 2026-12-26
     */
    @Test
    void usesVerifiedSubjectAndDoesNotCreateSession() throws Exception {
        // 파라미터로 다른 회원 번호를 보내도 토큰에 있는 7번만 조회해야 한다.
        var active = Member.register("closet-user", Instant.now());
        when(members.findById(7L)).thenReturn(Optional.of(active));
        var result = mvc.perform(get("/api/me").param("memberId", "99")
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokens.issueAccessToken(7)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.memberId").value(7))
                .andExpect(jsonPath("$.data.nickname").value("closet-user"))
                .andExpect(jsonPath("$.data.accessToken").doesNotExist())
                .andExpect(jsonPath("$.data.status").doesNotExist())
                .andReturn();
        assertNull(result.getRequest().getSession(false));
        mvc.perform(get("/api/me")).andExpect(status().isUnauthorized());
        verify(members).findById(7L);
        verify(members, never()).findById(99L);
    }

    /**
     * 형식이 잘못된 토큰은 회원 조회 전에 거부한다.
     * 작성일 2026-12-26
     */
    @Test
    void rejectsMalformedBearer() throws Exception {
        mvc.perform(get("/api/me").header(HttpHeaders.AUTHORIZATION, "Bearer malformed"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));
        verifyNoInteractions(members);
    }

    /**
     * 만료된 서명 토큰은 회원 조회 전에 거부한다.
     * 작성일 2026-12-26
     */
    @Test
    void rejectsExpiredBearer() throws Exception {
        mvc.perform(get("/api/me").header(HttpHeaders.AUTHORIZATION, expiredHeader()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));
        verifyNoInteractions(members);
    }

    /**
     * 회원이 사라졌다면 유효한 서명이 있어도 거부한다.
     * 작성일 2026-12-26
     */
    @Test
    void rejectsMissingMember() throws Exception {
        when(members.findById(7L)).thenReturn(Optional.empty());
        mvc.perform(get("/api/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + tokens.issueAccessToken(7)))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));
        verify(members).findById(7L);
    }

    /**
     * 토큰 만료 전 정지 및 탈퇴를 다음 요청에 반영한다.
     * 작성일 2026-12-26
     * @param changed 두 번째 요청에서 사용할 회원 상태
     */
    @ParameterizedTest
    @EnumSource(value = MemberStatus.class, names = {"SUSPENDED", "WITHDRAWN"})
    void rechecksStatusOnEveryRequest(MemberStatus changed) throws Exception {
        var member = mock(Member.class);
        when(member.getNickname()).thenReturn("closet-user");
        when(member.getStatus()).thenReturn(MemberStatus.ACTIVE, changed);
        when(members.findById(7L)).thenReturn(Optional.of(member));
        String bearer = "Bearer " + tokens.issueAccessToken(7);
        // 같은 토큰을 두 번 제출하고 회원 상태만 변경한다.
        mvc.perform(get("/api/me").header(HttpHeaders.AUTHORIZATION, bearer))
                .andExpect(status().isOk());
        mvc.perform(get("/api/me").header(HttpHeaders.AUTHORIZATION, bearer))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));
        verify(members, times(2)).findById(7L);
    }

    /**
     * 만료된 Bearer 헤더가 있어도 갱신 서비스로 요청을 전달한다.
     * 작성일 2026-12-26
     */
    @Test
    void expiredBearerDoesNotBlockRefresh() throws Exception {
        // 기존 CSRF 발급 경로에서 실제 쿠키를 얻는다.
        Cookie csrf = mvc.perform(get("/api/auth/csrf").secure(true))
                .andExpect(status().isNoContent()).andReturn().getResponse().getCookie("XSRF-TOKEN");
        assertNotNull(csrf);
        when(sessions.rotate("old")).thenReturn(Optional.of(
                new IssuedTokens("new-access", "new-refresh", Instant.now().plusSeconds(90))));
        mvc.perform(post("/api/auth/refresh").secure(true)
                        .header(HttpHeaders.AUTHORIZATION, expiredHeader())
                        .cookie(csrf, new Cookie("MC_REFRESH", "old"))
                        .header("X-XSRF-TOKEN", csrf.getValue()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.accessToken").value("new-access"));
        verify(sessions).rotate("old");
        verifyNoInteractions(members);
    }

    /**
     * Bearer 헤더를 추가해도 공개 갱신 경로의 CSRF 검사를 우회할 수 없다.
     * 작성일 2026-12-26
     */
    @Test
    void refreshStillRequiresCsrfWithBearer() throws Exception {
        mvc.perform(post("/api/auth/refresh").secure(true)
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + tokens.issueAccessToken(7))
                        .cookie(new Cookie("MC_REFRESH", "old")))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("CSRF_INVALID"));
        verifyNoInteractions(members, sessions);
    }
}
