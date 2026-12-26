package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.dto.request.LoginRequest;
import com.mycloset.domain.auth.dto.request.SignupRequest;
import com.mycloset.domain.auth.support.RefreshTokens;
import com.mycloset.global.security.jwt.JwtTokenService;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.doThrow;

// 각 서비스 호출은 실제 커밋한다. 테스트 전체를 @Transactional로 감싸지 않는다.
@SpringBootTest(properties = {
        "spring.jpa.hibernate.ddl-auto=none", "spring.sql.init.mode=never",
        "spring.flyway.enabled=false", "spring.liquibase.enabled=false"
})
@EnabledIfEnvironmentVariable(named = "MYCLOSET_TEST_DB", matches = ".+")
class RefreshSessionDatabaseTest {
    @Autowired SignupService signup;
    @Autowired LoginService login;
    @Autowired RefreshSessionService sessions;
    @Autowired JdbcTemplate jdbc;
    @Autowired TransactionTemplate tx;
    @MockitoSpyBean JwtTokenService jwt;

    private final String email = "session-" + UUID.randomUUID() + "@example.com";
    private final String password = UUID.randomUUID().toString();
    private final String nickname = "갱신테스트-" + UUID.randomUUID();
    private Long memberId;

    @BeforeEach
    void createMember() {
        assertEquals(System.getenv("MYCLOSET_TEST_DB"),
                jdbc.queryForObject("SELECT DB_NAME()", String.class));
        memberId = signup.signup(new SignupRequest(email, password, nickname)).memberId();
    }

    @AfterEach
    void removeOnlyFixture() {
        if (memberId == null) return;
        tx.executeWithoutResult(status -> {
            assertEquals(Integer.valueOf(1), jdbc.queryForObject("""
                    SELECT COUNT(*) FROM dbo.[MEMBER] m JOIN dbo.LOGIN_ACCOUNT a ON m.id=a.member_id
                    WHERE m.id=? AND m.nickname=? AND a.provider='EMAIL' AND a.subject=?
                    """, Integer.class, memberId, nickname, email));
            jdbc.update("DELETE FROM dbo.REFRESH_SESSION WHERE member_id=?", memberId);
            assertEquals(1, jdbc.update("DELETE FROM dbo.LOGIN_ACCOUNT WHERE member_id=? AND subject=?",
                    memberId, email));
            assertEquals(1, jdbc.update("DELETE FROM dbo.[MEMBER] WHERE id=? AND nickname=?",
                    memberId, nickname));
        });
    }

    @Test
    void loginStoresOnlyHashAndLogoutIsPerDevice() {
        assertTrue(login.login(new LoginRequest(email, password + "x")).isEmpty());
        assertEquals(0, activeCount());
        var pc = signIn();
        var mobile = signIn();
        assertEquals(memberId.longValue(), jwt.verifyAndGetMemberId(pc.accessToken()));
        assertEquals(Integer.valueOf(1), jdbc.queryForObject("""
                SELECT COUNT(*) FROM dbo.REFRESH_SESSION WHERE member_id=? AND token_hash=?
                    AND DATALENGTH(token_hash)=64 AND expires_at=DATEADD(day,14,created_at)
                """, Integer.class, memberId, RefreshTokens.hash(pc.refreshToken())));
        sessions.logout(pc.refreshToken());
        sessions.logout(pc.refreshToken());
        assertEquals(1, activeCount());
        assertTrue(sessions.rotate(mobile.refreshToken()).isPresent());
    }

    @Test
    void replayRevocationCommitsAndDoesNotRevokeOtherDevice() {
        var pc = signIn();
        var mobile = signIn();
        var next = sessions.rotate(pc.refreshToken()).orElseThrow();
        assertEquals(pc.refreshExpiresAt(), next.refreshExpiresAt());
        assertEquals(2, activeCount());
        assertTrue(sessions.rotate(pc.refreshToken()).isEmpty());
        assertEquals(1, activeCount());
        assertTrue(sessions.rotate(next.refreshToken()).isEmpty());
        assertTrue(sessions.rotate(mobile.refreshToken()).isPresent());
    }

    /**
     * 동일한 토큰으로 두 건의 갱신 요청이 들어왔을 때
     * 한 건만 성공하고 이후 재사용 방어가 적용되는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void twoConcurrentRequestsYieldOneSuccessThenFamilyIsRevoked()
            throws Exception {

        // 최초 로그인 토큰을 발급한다.
        var first = signIn();

        // 두 스레드가 모두 준비될 때까지 대기하도록 설정한다.
        var barrier = new CyclicBarrier(2);

        // 두 스레드가 실행할 공통 작업을 생성한다.
        Callable<Optional<IssuedTokens>> job = () -> {

            // 두 스레드가 준비될 때까지 최대 10초간 대기한다.
            barrier.await(10, TimeUnit.SECONDS);

            // 동일한 Refresh Token으로 갱신을 요청한다.
            return sessions.rotate(first.refreshToken());
        };

        // 두 개의 스레드를 사용하는 스레드 풀을 생성한다.
        try (var workers = Executors.newFixedThreadPool(2)) {

            // 첫 번째 갱신 작업을 제출한다.
            Future<Optional<IssuedTokens>> a = workers.submit(job);

            // 두 번째 갱신 작업을 제출한다.
            Future<Optional<IssuedTokens>> b = workers.submit(job);

            // 첫 번째 결과를 최대 30초간 기다린다.
            boolean aOk = a.get(30, TimeUnit.SECONDS).isPresent();

            // 두 번째 결과를 최대 30초간 기다린다.
            boolean bOk = b.get(30, TimeUnit.SECONDS).isPresent();

            // 두 요청 중 하나만 성공했는지 검증한다.
            assertNotEquals(aOk, bOk);
        }

        // 재사용 감지로 해당 로그인 묶음이 폐기됐는지 확인한다.
        assertEquals(0, activeCount());
    }

    /**
     * JWT 발급 실패 시 기존 토큰 폐기와 신규 토큰 저장이
     * 함께 롤백되는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void jwtFailureRollsBackBothChanges() {

        // 실제 로그인하여 최초 토큰을 발급한다.
        var first = signIn();

        // 첫 번째 JWT 발급 호출에서 강제로 예외를 발생시킨다.
        doThrow(new IllegalStateException("simulated failure"))

                // 다음 호출부터는 실제 메서드를 실행한다.
                .doCallRealMethod()

                // JWT 발급 메서드에 Stub을 적용한다.
                .when(jwt).issueAccessToken(memberId);

        // 토큰 갱신 시 지정한 예외가 발생하는지 검증한다.
        assertThrows(
                IllegalStateException.class,
                () -> sessions.rotate(first.refreshToken())
        );

        // 기존 세션이 아직 활성 상태로 남아 있는지 확인한다.
        assertEquals(1, activeCount());

        // 신규 세션 INSERT가 롤백되어 전체 데이터가 1건인지 확인한다.
        assertEquals(
                Integer.valueOf(1),
                jdbc.queryForObject(
                        "SELECT COUNT(*) FROM dbo.REFRESH_SESSION WHERE member_id=?",
                        Integer.class,
                        memberId
                )
        );

        // 기존 토큰을 다시 사용할 수 있는지 확인한다.
        assertTrue(
                sessions.rotate(first.refreshToken()).isPresent()
        );
    }

    @Test
    void suspendedMemberLosesEveryRefreshSession() {
        var first = signIn();
        signIn();
        jdbc.update("UPDATE dbo.[MEMBER] SET status='SUSPENDED', updated_at=SYSUTCDATETIME() WHERE id=?",
                memberId);
        assertTrue(sessions.rotate(first.refreshToken()).isEmpty());
        assertEquals(0, activeCount());
        assertTrue(login.login(new LoginRequest(email, password)).isEmpty());
    }

    private IssuedTokens signIn() {
        return login.login(new LoginRequest(email, password)).orElseThrow();
    }

    private int activeCount() {
        return jdbc.queryForObject("""
                SELECT COUNT(*) FROM dbo.REFRESH_SESSION WHERE member_id=? AND revoked_at IS NULL
                """, Integer.class, memberId);
    }
}
