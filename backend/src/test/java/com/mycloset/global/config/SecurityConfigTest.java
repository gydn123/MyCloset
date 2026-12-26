package com.mycloset.global.config;

import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.controller.CsrfController;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

// MVC 테스트에서는 JWT 검증기와 회원 조회를 격리한다. 작성일 2026-12-26
@MockitoBean(types = {JwtDecoder.class, MemberRepository.class})
@WebMvcTest
@ContextConfiguration(classes = {
    SecurityConfig.class, CsrfController.class, SecurityConfigTest.ProbeController.class
})
class SecurityConfigTest {

    @Autowired
    MockMvc mvc;

    // 테스트에서만 사용한다. 실제 회원가입, 로그인, 토큰 갱신을 구현하지 않는다.
    @RestController
    static class ProbeController {
        @PostMapping({"/api/auth/signup", "/api/auth/login", "/api/auth/refresh", "/api/auth/logout"})
        public String auth() {
            return "reached";
        }

        @GetMapping("/api/clothing")
        public String clothing() {
            return "wardrobe";
        }
    }

    private Cookie issueCsrfCookie() throws Exception {
        var result = mvc.perform(get("/api/auth/csrf"))
            .andExpect(status().isNoContent())
            .andExpect(cookie().exists("XSRF-TOKEN"))
            .andReturn();
        assertNull(result.getRequest().getSession(false));
        Cookie token = result.getResponse().getCookie("XSRF-TOKEN");
        assertNotNull(token);
        return token;
    }

    @ParameterizedTest
    @ValueSource(strings = {"signup", "login", "refresh", "logout"})
    @DisplayName("CSRF 쿠키와 헤더가 일치하면 Access Token 없이 인증 컨트롤러까지 도달한다")
    void authRoute(String action) throws Exception {
        Cookie token = issueCsrfCookie();
        mvc.perform(post("/api/auth/" + action)
                .cookie(token).header("X-XSRF-TOKEN", token.getValue()))
            .andExpect(status().isOk())
            .andExpect(content().string("reached"));
    }

    @Test
    @DisplayName("로그인 요청에서 CSRF 쿠키만 보내면 403을 반환한다")
    void missingCsrfHeader() throws Exception {
        mvc.perform(post("/api/auth/login").cookie(issueCsrfCookie()))
            .andExpect(status().isForbidden())
            .andExpect(jsonPath("$.success").value(false))
            .andExpect(jsonPath("$.error.code").value("CSRF_INVALID"));
    }

    @Test
    @DisplayName("갱신 요청에서 CSRF 헤더 값이 다르면 403을 반환한다")
    void invalidCsrfHeader() throws Exception {
        mvc.perform(post("/api/auth/refresh")
                .cookie(issueCsrfCookie()).header("X-XSRF-TOKEN", "wrong"))
            .andExpect(status().isForbidden())
            .andExpect(jsonPath("$.error.code").value("CSRF_INVALID"));
    }

    @ParameterizedTest
    @ValueSource(strings = {"/api/clothing", "/api/auth/login", "/api/auth/other"})
    @DisplayName("보호 경로와 허용하지 않은 인증 경로의 GET 요청은 인증이 필요하다")
    void anonymousGet(String path) throws Exception {
        var result = mvc.perform(get(path))
            .andExpect(status().isUnauthorized())
            .andExpect(header().string(HttpHeaders.WWW_AUTHENTICATE, "Bearer"))
            .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
            .andExpect(jsonPath("$.success").value(false))
            .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"))
            .andReturn();
        assertNull(result.getRequest().getSession(false));
    }

    @Test
    @DisplayName("인증된 모의 회원은 옷장에 접근하며 다음 요청에는 인증이 유지되지 않는다")
    void authenticatedRequestIsStateless() throws Exception {
        mvc.perform(get("/api/clothing").with(user("member")))
            .andExpect(status().isOk())
            .andExpect(content().string("wardrobe"));
        mvc.perform(get("/api/clothing")).andExpect(status().isUnauthorized());
    }
}
