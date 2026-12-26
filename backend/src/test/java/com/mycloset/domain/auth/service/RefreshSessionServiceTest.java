package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.entity.RefreshSession;
import com.mycloset.domain.auth.repository.RefreshSessionRepository;
import com.mycloset.domain.auth.support.RefreshTokens;
import com.mycloset.global.security.jwt.JwtTokenService;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.time.*;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class RefreshSessionServiceTest {
    private static final Instant NOW = Instant.parse("2026-12-24T01:02:03.456Z");
    private static final LocalDateTime UTC = LocalDateTime.ofInstant(NOW, ZoneOffset.UTC);
    private final RefreshSessionRepository repo = mock(RefreshSessionRepository.class);
    private final JwtTokenService jwt = mock(JwtTokenService.class);
    private final RefreshSessionService service = new RefreshSessionService(repo, jwt,
            Clock.fixed(NOW, ZoneOffset.UTC));
    private final String raw = RefreshTokens.generate();
    private final byte[] hash = RefreshTokens.hash(raw);
    private final UUID family = UUID.randomUUID();

    /**
     * 최초 로그인 시 14일의 갱신 유효기간이 설정되는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void startsWithFixedFourteenDayLimit() {

        // 회원 번호 7번의 상태를 ACTIVE로 반환하도록 설정한다.
        when(repo.lockMemberStatus(7))
                .thenReturn(Optional.of("ACTIVE"));

        // JWT 발급을 요청하면 테스트용 문자열을 반환하도록 설정한다.
        when(jwt.issueAccessToken(7))
                .thenReturn("test-jwt");

        // 실제 로그인 세션 생성 메서드를 호출한다.
        IssuedTokens pair = service.start(7)
                .orElseThrow();

        // Refresh Token 만료일이 정확히 14일 후인지 검증한다.
        assertEquals(
                NOW.plus(Duration.ofDays(14)),
                pair.refreshExpiresAt()
        );

        // toString()으로 Refresh Token이 노출되지 않는지 검증한다.
        assertFalse(
                pair.toString().contains(pair.refreshToken())
        );

        // 세션 저장 메서드가 정확히 한 번 호출됐는지 검증한다.
        verify(repo).saveAndFlush(any(RefreshSession.class));
    }

    /**
     * 정지된 회원은 로그인 세션을 생성할 수 없는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void onlyActiveMemberCanStart() {

        // 회원 상태를 정지 상태로 설정한다.
        when(repo.lockMemberStatus(7))
                .thenReturn(Optional.of("SUSPENDED"));

        // 로그인 세션 생성 결과가 비어 있는지 검증한다.
        assertTrue(service.start(7).isEmpty());

        // DB 저장 메서드가 호출되지 않았는지 검증한다.
        verify(repo, never())
                .saveAndFlush(any(RefreshSession.class));
    }

    @Test
    void emptyOrBadCookieDoesNotQueryDatabase() {
        assertTrue(service.rotate(null).isEmpty());
        assertTrue(service.rotate("oops").isEmpty());
        service.logout(null);
        verifyNoInteractions(repo, jwt);
    }

    @Test
    void expiresAtExactBoundary() {
        arrange(UTC, false);
        assertTrue(service.rotate(raw).isEmpty());
        verify(repo, never()).consume(anyLong(), anyLong(), any(), any());
        verifyNoInteractions(jwt);
    }

    /**
     * 토큰 갱신 시 최초 만료 시간이 유지되고,
     * 기존 토큰 폐기 후 신규 토큰이 저장되는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void rotationDoesNotExtendOriginalLifetime() {

        // 만료까지 12분 남은 정상 세션을 준비한다.
        arrange(UTC.plusMinutes(12), false);

        // 기존 토큰 폐기 UPDATE 결과를 1건으로 설정한다.
        when(repo.consume(13, 7, hash, UTC))
                .thenReturn(1);

        // 신규 JWT 발급 결과를 설정한다.
        when(jwt.issueAccessToken(7))
                .thenReturn("test-jwt");

        // 실제 토큰 갱신 메서드를 호출한다.
        IssuedTokens pair = service.rotate(raw)
                .orElseThrow();

        // 새로운 Refresh Token이 발급됐는지 검증한다.
        assertFalse(raw.equals(pair.refreshToken()));

        // 기존 만료 시간인 12분이 유지되는지 검증한다.
        assertEquals(
                NOW.plusSeconds(720),
                pair.refreshExpiresAt()
        );

        // Repository에 전달되는 엔티티를 캡처할 객체를 생성한다.
        var next = ArgumentCaptor.forClass(
                RefreshSession.class
        );

        // Repository 메서드의 호출 순서를 검증할 객체를 생성한다.
        var order = inOrder(repo);

        // 첫 번째로 회원 잠금을 획득했는지 확인한다.
        order.verify(repo).lockMemberStatus(7);

        // 그다음 갱신 세션 잠금을 획득했는지 확인한다.
        order.verify(repo).lockSession(7, hash);

        // 기존 토큰을 먼저 폐기했는지 확인한다.
        order.verify(repo).consume(13, 7, hash, UTC);

        // 신규 세션 저장 시 전달된 객체를 캡처한다.
        order.verify(repo).saveAndFlush(next.capture());

        // 기존 familyId가 유지됐는지 확인한다.
        assertEquals(
                family,
                next.getValue().getFamilyId()
        );

        // DB 저장 대상으로 전달된 만료 시각을 검증한다.
        assertEquals(
                UTC.plusMinutes(12),
                next.getValue().getExpiresAt()
        );
    }

    @Test
    void replayRevokesOnlyOneFamily() {
        arrange(UTC.plusHours(1), true);
        assertTrue(service.rotate(raw).isEmpty());
        verify(repo).revokeFamily(7, family, UTC);
        verify(repo, never()).revokeAllForMember(anyLong(), any());
        verifyNoInteractions(jwt);
    }

    @Test
    void zeroUpdatedRowsCannotStartReplacement() {
        arrange(UTC.plusHours(1), false);
        when(repo.consume(13, 7, hash, UTC)).thenReturn(0);
        assertTrue(service.rotate(raw).isEmpty());
        verify(repo).revokeFamily(7, family, UTC);
        verify(repo, never()).saveAndFlush(any(RefreshSession.class));
    }

    @Test
    void withdrawnMemberCannotRefresh() {
        when(repo.findOwner(hash)).thenReturn(Optional.of(7L));
        when(repo.lockMemberStatus(7)).thenReturn(Optional.of("WITHDRAWN"));
        assertTrue(service.rotate(raw).isEmpty());
        verify(repo).revokeAllForMember(7, UTC);
        verifyNoInteractions(jwt);
    }

    private void arrange(LocalDateTime expiry, boolean revoked) {
        var row = mock(RefreshSession.class);
        when(row.getId()).thenReturn(13L);
        when(row.getFamilyId()).thenReturn(family);
        when(row.getExpiresAt()).thenReturn(expiry);
        when(row.isRevoked()).thenReturn(revoked);
        when(repo.findOwner(hash)).thenReturn(Optional.of(7L));
        when(repo.lockMemberStatus(7)).thenReturn(Optional.of("ACTIVE"));
        when(repo.lockSession(7, hash)).thenReturn(Optional.of(row));
    }
}
