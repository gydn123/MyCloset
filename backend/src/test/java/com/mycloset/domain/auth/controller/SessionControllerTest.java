package com.mycloset.domain.auth.controller;

import com.mycloset.domain.auth.dto.request.LoginRequest;
import com.mycloset.domain.auth.service.IssuedTokens;
import com.mycloset.domain.auth.service.LoginService;
import com.mycloset.domain.auth.service.RefreshSessionService;
import com.mycloset.global.config.SecurityConfig;
import com.mycloset.global.controller.CsrfController;
import com.mycloset.global.exception.GlobalExceptionHandler;
import com.mycloset.global.security.jwt.JwtProperties;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import java.time.*;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(properties = "MYCLOSET_LOCAL_HTTP=false")
@ContextConfiguration(classes = {
        SessionController.class, SecurityConfig.class, CsrfController.class, GlobalExceptionHandler.class
})
class SessionControllerTest {
    private static final Instant NOW = Instant.parse("2026-12-24T09:00:00Z");
    private static final String BODY = """
            {"email":" Test@Example.com ","password":"test-only password 42!"}
            """;

    @Autowired MockMvc mvc;
    @MockitoBean LoginService login;
    @MockitoBean RefreshSessionService sessions;
    @MockitoBean Clock clock;
    @MockitoBean JwtProperties properties;

    private ResultActions send(String path, String raw) throws Exception {
        Cookie csrf = mvc.perform(get("/api/auth/csrf").secure(true)).andReturn()
                .getResponse().getCookie("XSRF-TOKEN");
        assertNotNull(csrf);
        var request = post("/api/auth/" + path).secure(true)
                .cookie(csrf).header("X-XSRF-TOKEN", csrf.getValue());
        if (raw != null) request.cookie(new Cookie("MC_REFRESH", raw));
        if (path.equals("login")) request.contentType(MediaType.APPLICATION_JSON).content(BODY);
        return mvc.perform(request);
    }

    private String cookieHeader(ResultActions actions) {
        return actions.andReturn().getResponse().getHeaders(HttpHeaders.SET_COOKIE).stream()
                .filter(value -> value.startsWith("MC_REFRESH=")).findFirst().orElseThrow();
    }

    private IssuedTokens setupSuccess() {
        when(clock.instant()).thenReturn(NOW);
        when(properties.accessTtl()).thenReturn(Duration.ofMinutes(30));
        return new IssuedTokens("access-example", "refresh-example", NOW.plusSeconds(75));
    }

    @Test
    void loginReturnsOnlyAccessTokenInJson() throws Exception {
        var tokens = setupSuccess();
        when(login.login(any())).thenReturn(Optional.of(tokens));
        var response = send("login", null).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.accessToken").value("access-example"))
                .andExpect(jsonPath("$.data.expiresIn").value(1800))
                .andExpect(jsonPath("$.data.refreshToken").doesNotExist());
        verify(login).login(new LoginRequest("test@example.com", "test-only password 42!"));
        String cookie = cookieHeader(response);
        assertTrue(cookie.contains("HttpOnly") && cookie.contains("Secure"));
        assertTrue(cookie.contains("SameSite=Strict") && cookie.contains("Path=/api/auth"));
        assertFalse(response.andReturn().getResponse().getContentAsString().contains("refresh-example"));
    }

    @Test
    void refreshReplacesCookieWithRemainingLifetime() throws Exception {
        var tokens = setupSuccess();
        when(sessions.rotate("old")).thenReturn(Optional.of(tokens));
        var response = send("refresh", "old").andExpect(status().isOk());
        String cookie = cookieHeader(response);
        assertTrue(cookie.startsWith("MC_REFRESH=refresh-example;"));
        assertTrue(cookie.contains("Max-Age=75;"));
    }

    @Test
    void invalidRefreshClearsCookieAndRequestsLogin() throws Exception {
        when(sessions.rotate("old")).thenReturn(Optional.empty());
        var response = send("refresh", "old").andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("AUTH_REQUIRED"));
        assertTrue(cookieHeader(response).contains("Max-Age=0;"));
    }

    @Test
    void logoutExpiresCookieWithoutResponseBody() throws Exception {
        var response = send("logout", "old").andExpect(status().isNoContent())
                .andExpect(content().string(""));
        verify(sessions).logout("old");
        assertTrue(cookieHeader(response).contains("Max-Age=0;"));
    }

    /**
     * CSRF 토큰이 없는 요청을 차단하는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void missingCsrfStopsTheRequest() throws Exception {

        // Refresh Token 쿠키만 포함한 POST 요청을 생성한다.
        mvc.perform(
                        post("/api/auth/refresh")
                                .cookie(new Cookie("MC_REFRESH", "old"))
                )

                // HTTP 403 Forbidden 응답을 검증한다.
                .andExpect(status().isForbidden())

                // 공통 에러 응답에 CSRF 오류 코드가 있는지 확인한다.
                .andExpect(
                        jsonPath("$.error.code")
                                .value("CSRF_INVALID")
                );

        // 보안 필터에서 차단되어 서비스가 호출되지 않았는지 확인한다.
        verifyNoInteractions(sessions);
    }
}
