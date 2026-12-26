package com.mycloset.domain.auth.controller;

import com.mycloset.domain.auth.dto.request.SignupRequest;
import com.mycloset.domain.auth.dto.response.SignupResponse;
import com.mycloset.domain.auth.service.SignupService;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.config.SecurityConfig;
import com.mycloset.global.controller.CsrfController;
import com.mycloset.global.exception.BusinessException;
import com.mycloset.global.exception.ErrorCode;
import com.mycloset.global.exception.GlobalExceptionHandler;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import tools.jackson.databind.json.JsonMapper;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

// MVC 테스트에서는 JWT 검증기와 회원 조회를 격리한다. 작성일 2026-12-26
@MockitoBean(types = {JwtDecoder.class, MemberRepository.class})
@WebMvcTest
@ContextConfiguration(classes = {
        SignupController.class, CsrfController.class, SecurityConfig.class, GlobalExceptionHandler.class
})
class SignupControllerTest {

    private static final String URL = "/api/auth/signup";
    private static final String SAMPLE = "  test password 42!  ";

    @Autowired MockMvc mvc;
    @Autowired JsonMapper json;
    @MockitoBean SignupService signupService;

    private ResultActions submit(String email, String password, String nickname) throws Exception {
        Cookie token = mvc.perform(get("/api/auth/csrf"))
                .andExpect(status().isNoContent())
                .andReturn().getResponse().getCookie("XSRF-TOKEN");
        assertNotNull(token);
        String body = json.writeValueAsString(Map.of(
                "email", email, "password", password, "nickname", nickname));
        return mvc.perform(post(URL).cookie(token).header("X-XSRF-TOKEN", token.getValue())
                .contentType(MediaType.APPLICATION_JSON).content(body));
    }

    @Test
    void createsMemberAndKeepsPasswordWhitespace() throws Exception {
        when(signupService.signup(any())).thenReturn(new SignupResponse(17L));
        submit("  Member@Example.COM  ", SAMPLE, "  옷장지기  ")
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.memberId").value(17))
                .andExpect(jsonPath("$.data.password").doesNotExist())
                .andExpect(jsonPath("$.data.passwordHash").doesNotExist());

        var input = org.mockito.ArgumentCaptor.forClass(SignupRequest.class);
        verify(signupService).signup(input.capture());
        assertEquals("member@example.com", input.getValue().email());
        assertEquals("옷장지기", input.getValue().nickname());
        assertEquals(SAMPLE, input.getValue().password());
        assertFalse(input.getValue().toString().contains(SAMPLE));
        assertFalse(json.writeValueAsString(input.getValue()).contains(SAMPLE));
    }

    @Test
    void rejectsInvalidInputBeforeService() throws Exception {
        submit("wrong-email", SAMPLE, "옷장지기")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("INVALID_FIELD"));
        submit("member@example.com", SAMPLE, "  ").andExpect(status().isBadRequest());
        submit("member@example.com", SAMPLE, "가".repeat(51)).andExpect(status().isBadRequest());
        submit("member@example.com", " ".repeat(20), "옷장").andExpect(status().isBadRequest());
        submit("member@example.com", "😀".repeat(14), "옷장").andExpect(status().isBadRequest());
        submit("member@example.com", "a".repeat(129), "옷장").andExpect(status().isBadRequest());
        verifyNoInteractions(signupService);
    }

    @Test
    void acceptsPasswordLengthBoundaries() throws Exception {
        when(signupService.signup(any())).thenReturn(new SignupResponse(18L));
        submit("member@example.com", "a".repeat(15), "옷장").andExpect(status().isCreated());
        submit("member@example.com", "😀".repeat(128), "옷장").andExpect(status().isCreated());
    }

    @Test
    void returnsConflictForDuplicateEmail() throws Exception {
        when(signupService.signup(any())).thenThrow(new BusinessException(ErrorCode.EMAIL_EXISTS));
        submit("member@example.com", SAMPLE, "옷장지기")
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("EMAIL_EXISTS"));
    }

    @Test
    void rejectsMissingCsrfToken() throws Exception {
        mvc.perform(post(URL).contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("CSRF_INVALID"));
        verifyNoInteractions(signupService);
    }
}
