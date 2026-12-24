package com.mycloset.domain.auth;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.json.JsonMapper;

import java.net.CookieManager;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "server.address=127.0.0.1",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.sql.init.mode=never",
        "spring.flyway.enabled=false",
        "spring.liquibase.enabled=false"
})
@EnabledIfEnvironmentVariable(named = "MYCLOSET_TEST_DB", matches = ".+")
class SignupHttpTest {

    @Value("${local.server.port}") int port;
    @Autowired JdbcTemplate jdbc;
    @Autowired TransactionTemplate transactions;
    @Autowired PasswordEncoder encoder;
    @Autowired JsonMapper json;

    // 실제 HTTP 요청은 테스트 메서드와 다른 트랜잭션에서 커밋된다.
    private final String key = UUID.randomUUID().toString();
    private final String email = "signup-" + key + "@example.com";
    private final String nickname = "가입확인-" + key;
    private final String password = "  " + UUID.randomUUID() + "  ";

    @Test
    @DisplayName("실제 HTTP 회원가입, MSSQL 저장, 중복 방지, 테스트 데이터 정리")
    void signupOverHttp() throws Exception {
        assertEquals(System.getenv("MYCLOSET_TEST_DB"),
                jdbc.queryForObject("SELECT DB_NAME()", String.class), "대상 DB 이름이 다릅니다.");
        checkCounts(0);
        URI root = URI.create("http://127.0.0.1:" + port + "/api/auth/");
        CookieManager cookies = new CookieManager();
        try (HttpClient client = HttpClient.newBuilder()
                .proxy(HttpClient.Builder.NO_PROXY)
                .cookieHandler(cookies)
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(5)).build()) {

            HttpResponse<String> csrf = client.send(
                    HttpRequest.newBuilder(root.resolve("csrf")).timeout(Duration.ofSeconds(15)).GET().build(),
                    HttpResponse.BodyHandlers.ofString());
            assertEquals(204, csrf.statusCode(), "GET /api/auth/csrf 실패");
            String token = cookies.getCookieStore().getCookies().stream()
                    .filter(c -> "XSRF-TOKEN".equals(c.getName()))
                    .findFirst().orElseThrow(() -> new AssertionError("XSRF-TOKEN 쿠키 누락"))
                    .getValue();
            assertFalse(token.isBlank());
            System.out.println("GET /api/auth/csrf -> 204");

            try {
                var created = post(client, root, token, "  " + email.toUpperCase(Locale.ROOT) + "  ");
                assertEquals(201, created.statusCode(), "회원가입 실패");
                var body = json.readTree(created.body());
                assertTrue(body.path("success").asBoolean());
                long id = body.path("data").path("memberId").asLong();
                assertTrue(id > 0, "가입 응답에 회원 번호가 없습니다.");
                assertEquals(1, body.path("data").size(), "응답 data에는 memberId만 필요합니다.");
                assertFalse(created.body().contains(password.strip()));
                System.out.println("POST /api/auth/signup -> 201, memberId=" + id);

                checkCounts(1);
                String hash = jdbc.queryForObject("""
                        SELECT a.password_hash FROM dbo.LOGIN_ACCOUNT a
                        JOIN dbo.[MEMBER] m ON m.id = a.member_id
                        WHERE m.id = ? AND m.nickname = ? AND m.status = 'ACTIVE'
                          AND a.provider = 'EMAIL' AND a.subject = ?
                        """, String.class, id, nickname, email);
                assertNotNull(hash);
                assertTrue(hash.startsWith("$argon2id$"), "Argon2id 해시가 아닙니다.");
                assertTrue(encoder.matches(password, hash), "원본 비밀번호 검증 실패");
                assertFalse(encoder.matches(password.strip(), hash), "비밀번호 공백이 사라졌습니다.");
                // 기본 대소문자 무시 DB에서도 실제 저장된 문자열이 소문자인지 확인한다.
                assertEquals(email, jdbc.queryForObject(
                        "SELECT subject FROM dbo.LOGIN_ACCOUNT WHERE member_id = ? AND provider = 'EMAIL'",
                        String.class, id));
                System.out.println("MSSQL MEMBER + LOGIN_ACCOUNT + Argon2id OK");

                var duplicate = post(client, root, token, email);
                assertEquals(409, duplicate.statusCode(), "중복 이메일 요청이 거부되지 않았습니다.");
                var error = json.readTree(duplicate.body());
                assertFalse(error.path("success").asBoolean());
                assertEquals("EMAIL_EXISTS", error.path("error").path("code").asString());
                checkCounts(1);
                System.out.println("POST /api/auth/signup -> 409 EMAIL_EXISTS, rows=1+1");
            } finally {
                cleanupFixture();
            }
        }
    }

    private HttpResponse<String> post(HttpClient client, URI root, String token, String address)
            throws Exception {
        String body = json.writeValueAsString(Map.of(
                "email", address, "nickname", " " + nickname + " ", "password", password));
        HttpRequest request = HttpRequest.newBuilder(root.resolve("signup"))
                .timeout(Duration.ofSeconds(30))
                .header("Content-Type", "application/json")
                .header("X-XSRF-TOKEN", token)
                .POST(HttpRequest.BodyPublishers.ofString(body)).build();
        return client.send(request, HttpResponse.BodyHandlers.ofString());
    }

    private void checkCounts(int expected) {
        assertEquals(Integer.valueOf(expected), jdbc.queryForObject(
                "SELECT COUNT(*) FROM dbo.[MEMBER] WHERE nickname = ?", Integer.class, nickname));
        assertEquals(Integer.valueOf(expected), jdbc.queryForObject(
                "SELECT COUNT(*) FROM dbo.LOGIN_ACCOUNT WHERE provider = 'EMAIL' AND subject = ?",
                Integer.class, email));
    }

    private void cleanupFixture() {
        // 이번 실행의 무작위 이메일과 닉네임이 모두 일치하는 계정과 회원만 정리한다.
        transactions.executeWithoutResult(status -> {
            var ids = jdbc.queryForList("""
                    SELECT m.id FROM dbo.[MEMBER] m JOIN dbo.LOGIN_ACCOUNT a ON m.id = a.member_id
                    WHERE m.nickname = ? AND a.provider = 'EMAIL' AND a.subject = ?
                    """, Long.class, nickname, email);
            for (Long id : ids) {
                assertEquals(1, jdbc.update("""
                        DELETE FROM dbo.LOGIN_ACCOUNT WHERE member_id = ? AND provider = 'EMAIL' AND subject = ?
                        """, id, email));
                assertEquals(1, jdbc.update("""
                        DELETE FROM dbo.[MEMBER] WHERE id = ? AND nickname = ?
                        AND NOT EXISTS (SELECT 1 FROM dbo.LOGIN_ACCOUNT WHERE member_id = ?)
                        """, id, nickname, id));
            }
        });
        checkCounts(0);
        System.out.println("Test data cleanup OK");
    }
}
