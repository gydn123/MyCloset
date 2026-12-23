package com.mycloset.global.exception;

import com.mycloset.global.response.ApiResponse;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultHandlers.print;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class GlobalExceptionHandlerTest {

    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        mvc = MockMvcBuilders.standaloneSetup(new ExampleController())
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("200 · 성공 응답에 요청한 ID가 담긴다")
    void success() throws Exception {
        mvc.perform(get("/example").param("id", "1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data").value(1));
    }

    @Test
    @DisplayName("409 · 이메일 중복 예외를 공통 오류 응답으로 변환한다")
    void duplicateEmail() throws Exception {
        mvc.perform(get("/example").param("id", "2"))
                .andDo(print())
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("EMAIL_EXISTS"))
                .andExpect(jsonPath("$.error.message").value("이미 사용 중인 이메일입니다."));
    }

    @Test
    @DisplayName("400 · 필수 파라미터가 빠지면 INVALID_FIELD를 반환한다")
    void missingParameter() throws Exception {
        mvc.perform(get("/example"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("INVALID_FIELD"));
    }

    @Test
    @DisplayName("405 · 지원하지 않는 메서드는 Allow 헤더를 유지한다")
    void unsupportedMethod() throws Exception {
        mvc.perform(post("/example"))
                .andExpect(status().isMethodNotAllowed())
                .andExpect(header().string("Allow", containsString("GET")))
                .andExpect(jsonPath("$.error.code").value("METHOD_NOT_ALLOWED"));
    }

    @Test
    @DisplayName("500 · 내부 예외 메시지를 응답에 노출하지 않는다")
    void unexpectedExceptionDoesNotExposeMessage() throws Exception {
        mvc.perform(get("/example").param("id", "3"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.error.code").value("INTERNAL_SERVER_ERROR"))
                .andExpect(content().string(not(containsString("internal-detail"))));
    }

    @RestController
    static class ExampleController {
        @GetMapping("/example")
        public ApiResponse<Integer> example(@RequestParam("id") int id) {
            if (id == 2) throw new BusinessException(ErrorCode.EMAIL_EXISTS);
            if (id == 3) throw new IllegalStateException("internal-detail");
            return ApiResponse.ok(id);
        }
    }
}
