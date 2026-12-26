package com.mycloset.domain.auth;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.json.JsonMapper;

import java.net.CookieManager;
import java.net.HttpCookie;
import java.net.InetAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 실제 HTTP, Spring Security, JPA, SQL Server를 거쳐 인증 흐름을 확인한다.
 * 서버 스레드가 커밋한 임시 회원은 각 테스트가 끝날 때 별도로 정리한다.
 * 작성일 2026-12-26
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "server.address=127.0.0.1", "MYCLOSET_LOCAL_HTTP=true",
        "spring.jpa.hibernate.ddl-auto=none", "spring.sql.init.mode=never",
        "spring.flyway.enabled=false", "spring.liquibase.enabled=false"
})
@EnabledIfEnvironmentVariable(named = "MYCLOSET_TEST_DB", matches = ".+")
class AuthFlowHttpTest {
    @Value("${local.server.port}") int port;
    @Autowired JdbcTemplate jdbc;
    @Autowired TransactionTemplate tx;
    @Autowired JsonMapper json;

    private static final String REFRESH = "MC_REFRESH";
    private static final String CSRF = "XSRF-TOKEN";
    private static final String FIXTURE = """
            SELECT m.id FROM dbo.[MEMBER] m
            JOIN dbo.LOGIN_ACCOUNT a ON a.member_id = m.id
            WHERE m.nickname = ? AND a.provider = 'EMAIL' AND a.subject = ?
            """;

    // 테스트마다 임의의 회원을 사용한다. 인증값과 응답 본문은 출력하지 않는다.
    private final String key = UUID.randomUUID().toString();
    private final String email = "flow-" + key + "@example.com";
    private final String nickname = "인증확인-" + key;
    private final String password = UUID.randomUUID().toString();
    private final CookieManager cookies = new CookieManager();
    private HttpClient client;
    private URI root;
    private boolean signupAttempted;
    private long memberId;

    /**
     * 로컬 DB와 임시 회원의 식별자를 확인한 뒤 HTTP로 가입한다.
     * 작성일 2026-12-26
     * @throws Exception DB 또는 HTTP 요청이 실패한 경우
     */
    @BeforeEach
    void register() throws Exception {
        // 환경변수는 테스트 허용 조건이다. 실제 연결 대상도 별도로 확인한다.
        assertEquals(System.getenv("MYCLOSET_TEST_DB"),
                jdbc.queryForObject("SELECT DB_NAME()", String.class), "DB 이름이 다릅니다.");
        String address = jdbc.queryForObject(
                "SELECT CONVERT(varchar(48), CONNECTIONPROPERTY('local_net_address'))", String.class);
        assertNotNull(address, "로컬 SQL Server TCP 주소를 확인할 수 없습니다.");
        assertTrue(!address.isBlank() && InetAddress.getByName(address).isLoopbackAddress(),
                "로컬 루프백으로 연결한 SQL Server에서만 실행하세요.");
        assertTrue(jdbc.queryForList(FIXTURE, Long.class, nickname, email).isEmpty());

        // 로컬 임의 포트에만 접속한다. 프록시와 리다이렉트를 사용하지 않는다.
        root = URI.create("http://127.0.0.1:" + port);
        client = HttpClient.newBuilder()
                .proxy(HttpClient.Builder.NO_PROXY)
                .followRedirects(HttpClient.Redirect.NEVER)
                .cookieHandler(cookies)
                .version(HttpClient.Version.HTTP_1_1)
                .connectTimeout(Duration.ofSeconds(5)).build();

        // CSRF 쿠키는 HttpClient가 보관한다. POST 요청에는 대응하는 헤더도 보낸다.
        send(request("/api/auth/csrf").GET(), 204);
        assertTrue(cookie(CSRF).isPresent(), "CSRF 쿠키가 없습니다.");

        // 가입 응답을 읽다가 실패하더라도 정리 단계에서 임시 회원을 찾을 수 있게 한다.
        signupAttempted = true;
        var created = post("signup", Map.of("email", email, "password", password, "nickname", nickname), 201);
        memberId = json.readTree(created.body()).path("data").path("memberId").asLong();
        assertTrue(memberId > 0, "가입 결과에 회원 번호가 없습니다.");
        assertEquals(Long.valueOf(memberId), jdbc.queryForObject(FIXTURE, Long.class, nickname, email));
    }

    /**
     * 로그인부터 로그아웃까지 검증하고 로그아웃 전에 저장한 쿠키의 갱신도 거부되는지 확인한다.
     * 작성일 2026-12-26
     * @throws Exception 실제 요청이 실패한 경우
     */
    @Test
    @DisplayName("회원가입 → 로그인 → 내 정보 → 갱신 → 내 정보 → 로그아웃 → 갱신 거부")
    void loginRefreshAndLogout() throws Exception {
        // 액세스 토큰이 없으면 내 정보를 조회할 수 없다.
        unauthorized(send(request("/api/me").GET(), 401));

        // 잘못된 비밀번호로는 갱신 세션을 만들 수 없다.
        unauthorized(post("login", Map.of("email", email, "password", password + "x"), 401));
        assertTrue(cookie(REFRESH).isEmpty());
        assertSessions(0, 0);

        String firstAccess = login();
        String firstRefresh = refreshValue();
        assertSessions(1, 1);
        checkMe(firstAccess);

        // 요청 본문과 Bearer 없이 브라우저처럼 쿠키로 갱신한다.
        String nextAccess = readAccess(post("refresh", null, 200));
        String nextRefresh = refreshValue();
        HttpCookie saved = cookie(REFRESH).orElseThrow();
        assertFalse(firstAccess.equals(nextAccess), "액세스 토큰이 교체되지 않았습니다.");
        assertFalse(firstRefresh.equals(nextRefresh), "갱신 쿠키가 교체되지 않았습니다.");
        assertSessions(2, 1);
        checkMe(nextAccess);

        // 응답 본문, 클라이언트 쿠키 삭제 및 서버의 세션 폐기를 각각 확인한다.
        var logout = post("logout", null, 204);
        assertTrue(logout.body().isEmpty());
        assertTrue(cookie(REFRESH).isEmpty(), "로그아웃 후 갱신 쿠키가 남았습니다.");
        assertSessions(2, 0);

        // 쿠키가 지워져서 실패한 것인지 구분하기 위해 같은 테스트의 폐기된 값으로 다시 요청한다.
        cookies.getCookieStore().add(root, saved);
        assertTrue(refreshValue().equals(nextRefresh));
        unauthorized(post("refresh", null, 401));
        assertTrue(cookie(REFRESH).isEmpty());
        assertSessions(2, 0);
    }

    /**
     * 유효한 JWT를 그대로 유지한 채 DB에서 임시 회원만 정지하고 다음 요청을 검증한다.
     * 작성일 2026-12-26
     * @throws Exception DB 변경 또는 HTTP 요청이 실패한 경우
     */
    @Test
    @DisplayName("정지 회원은 기존 JWT로 내 정보를 볼 수 없고 갱신 세션도 폐기된다")
    void suspensionBlocksExistingJwtAndRefresh() throws Exception {
        String bearer = login();
        checkMe(bearer);
        assertSessions(1, 1);

        // 테스트가 생성한 회원 번호, 닉네임, 이메일이 모두 일치할 때만 상태를 변경한다.
        assertEquals(1, jdbc.update("""
                UPDATE m SET status = 'SUSPENDED', updated_at = SYSUTCDATETIME()
                FROM dbo.[MEMBER] m JOIN dbo.LOGIN_ACCOUNT a ON a.member_id = m.id
                WHERE m.id = ? AND m.nickname = ? AND m.status = 'ACTIVE'
                  AND a.provider = 'EMAIL' AND a.subject = ?
                """, memberId, nickname, email));

        // 같은 토큰의 검증은 통과하지만 ActiveMemberConverter가 정지 상태를 거절한다.
        unauthorized(send(request("/api/me").header("Authorization", "Bearer " + bearer).GET(), 401));
        // 직접 SQL로 정지했으므로 이번 흐름에서는 rotate()가 잔여 세션을 폐기한다.
        unauthorized(post("refresh", null, 401));
        assertTrue(cookie(REFRESH).isEmpty());
        assertSessions(1, 0);
    }

    /**
     * 이번 테스트에서 가입한 계정으로 로그인한다.
     * 작성일 2026-12-26
     * @return 본인의 액세스 토큰
     * @throws Exception 로그인 요청이 실패한 경우
     */
    private String login() throws Exception {
        return readAccess(post("login", Map.of("email", email, "password", password), 200));
    }

    /**
     * 가입 응답의 회원 정보와 실제 API의 반환값을 비교한다.
     * 작성일 2026-12-26
     * @param bearer 이번 테스트에서 발급받은 액세스 토큰
     * @throws Exception 조회 또는 응답 검증이 실패한 경우
     */
    private void checkMe(String bearer) throws Exception {
        var response = send(request("/api/me").header("Authorization", "Bearer " + bearer).GET(), 200);
        var body = json.readTree(response.body());
        assertTrue(body.path("success").asBoolean());
        var data = body.path("data");
        assertEquals(memberId, data.path("memberId").asLong());
        assertEquals(nickname, data.path("nickname").asString());
        assertEquals(2, data.size(), "회원 번호와 닉네임만 응답해야 합니다.");
    }

    /**
     * 로그인 및 갱신 성공 시 JSON과 HttpOnly 쿠키를 확인한다.
     * 작성일 2026-12-26
     * @param response 서버 응답
     * @return JSON에서 읽은 액세스 토큰
     * @throws Exception JSON을 해석할 수 없는 경우
     */
    private String readAccess(HttpResponse<String> response) throws Exception {
        var body = json.readTree(response.body());
        assertTrue(body.path("success").asBoolean());
        var data = body.path("data");
        assertTrue(data.path("expiresIn").asLong() > 0);
        assertFalse(data.has("refreshToken"));
        assertFalse(response.body().contains(refreshValue()), "JSON에 갱신 토큰이 노출됐습니다.");
        String access = data.path("accessToken").asString();
        assertFalse(access.isBlank());
        return access;
    }

    /**
     * 인증 거부 시 공통 오류 코드도 검사한다.
     * 작성일 2026-12-26
     * @param response 401 응답
     * @throws Exception JSON을 해석할 수 없는 경우
     */
    private void unauthorized(HttpResponse<String> response) throws Exception {
        var body = json.readTree(response.body());
        assertFalse(body.path("success").asBoolean());
        assertEquals("AUTH_REQUIRED", body.path("error").path("code").asString());
    }

    /**
     * 갱신 쿠키의 범위와 값을 검사한다.
     * 작성일 2026-12-26
     * @return 현재 클라이언트가 보관하는 갱신 쿠키 값
     */
    private String refreshValue() {
        HttpCookie value = cookie(REFRESH).orElseThrow(() -> new AssertionError("갱신 쿠키 누락"));
        assertEquals("/api/auth", value.getPath());
        assertTrue(value.isHttpOnly(), "갱신 쿠키의 HttpOnly 누락");
        assertFalse(value.getValue().isBlank());
        return value.getValue();
    }

    /**
     * 현재 클라이언트의 쿠키를 이름으로 찾는다.
     * 작성일 2026-12-26
     * @param name 조회할 쿠키 이름
     * @return 일치하는 쿠키
     */
    private Optional<HttpCookie> cookie(String name) {
        return cookies.getCookieStore().getCookies().stream()
                .filter(c -> name.equals(c.getName())).findFirst();
    }

    /**
     * 요청 대상과 제한 시간을 설정한다.
     * 작성일 2026-12-26
     * @param path 서버의 API 절대 경로
     * @return HTTP 요청 빌더
     */
    private HttpRequest.Builder request(String path) {
        return HttpRequest.newBuilder(root.resolve(path)).timeout(Duration.ofSeconds(30));
    }

    /**
     * CSRF 헤더를 설정하고 필요할 때만 JSON 본문을 보낸다.
     * 작성일 2026-12-26
     * @param action 인증 API 이름
     * @param body 입력값 또는 본문이 없으면 null
     * @param expected 기대하는 HTTP 상태
     * @return 수신한 HTTP 응답
     * @throws Exception HTTP 요청 또는 JSON 변환이 실패한 경우
     */
    private HttpResponse<String> post(String action, Map<String, String> body, int expected) throws Exception {
        var builder = request("/api/auth/" + action);
        builder.header("X-XSRF-TOKEN", cookie(CSRF).orElseThrow().getValue());
        if (body == null) {
            builder.POST(HttpRequest.BodyPublishers.noBody());
        } else {
            builder.header("Content-Type", "application/json");
            builder.POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body)));
        }
        return send(builder, expected);
    }

    /**
     * 요청을 실행하고 민감한 정보가 없는 경로와 상태 코드만 비교한다.
     * 작성일 2026-12-26
     * @param builder 준비된 요청
     * @param expected 기대하는 HTTP 상태
     * @return 수신한 응답
     * @throws Exception 서버에 연결할 수 없는 경우
     */
    private HttpResponse<String> send(HttpRequest.Builder builder, int expected) throws Exception {
        var request = builder.build();
        var response = client.send(request, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertEquals(expected, response.statusCode(), request.method() + " " + request.uri().getPath());
        return response;
    }

    /**
     * 임시 회원의 전체 세션 수와 폐기되지 않은 세션 수를 별도로 비교한다.
     * 작성일 2026-12-26
     * @param total 전체 행 수
     * @param active 폐기되지 않은 행 수
     */
    private void assertSessions(int total, int active) {
        assertEquals(Integer.valueOf(total), jdbc.queryForObject(
                "SELECT COUNT(*) FROM dbo.REFRESH_SESSION WHERE member_id = ?", Integer.class, memberId));
        assertEquals(Integer.valueOf(active), jdbc.queryForObject(
                "SELECT COUNT(*) FROM dbo.REFRESH_SESSION WHERE member_id = ? AND revoked_at IS NULL",
                Integer.class, memberId));
    }

    /**
     * 서버가 커밋한 임시 데이터만 별도 트랜잭션에서 정리한다.
     * 작성일 2026-12-26
     */
    @AfterEach
    void cleanup() {
        if (client != null) client.close();
        if (!signupAttempted) return;

        tx.executeWithoutResult(status -> {
            var ids = jdbc.queryForList(FIXTURE, Long.class, nickname, email);
            assertTrue(ids.size() <= 1, "테스트 회원을 고유하게 확인할 수 없습니다.");
            if (ids.isEmpty()) return;
            Long id = ids.getFirst();
            if (memberId > 0) assertEquals(Long.valueOf(memberId), id);
            // 실제 발급 순서의 역순으로 세션, 계정, 회원을 정리한다.
            jdbc.update("DELETE FROM dbo.REFRESH_SESSION WHERE member_id = ?", id);
            assertEquals(1, jdbc.update("""
                    DELETE FROM dbo.LOGIN_ACCOUNT WHERE member_id = ? AND provider = 'EMAIL' AND subject = ?
                    """, id, email));
            assertEquals(1, jdbc.update("""
                    DELETE FROM dbo.[MEMBER] WHERE id = ? AND nickname = ?
                    AND NOT EXISTS (SELECT 1 FROM dbo.LOGIN_ACCOUNT WHERE member_id = ?)
                    """, id, nickname, id));
        });
        assertTrue(jdbc.queryForList(FIXTURE, Long.class, nickname, email).isEmpty());
        if (memberId > 0) assertSessions(0, 0);
    }
}
