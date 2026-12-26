package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.entity.RefreshSession;
import com.mycloset.domain.auth.repository.RefreshSessionRepository;
import com.mycloset.domain.auth.support.RefreshTokens;
import com.mycloset.global.security.jwt.JwtTokenService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.Optional;
import java.util.UUID;

@Service
public class RefreshSessionService {
    private final RefreshSessionRepository sessions;
    private final JwtTokenService jwt;
    private final Clock clock;

    public RefreshSessionService(RefreshSessionRepository sessions, JwtTokenService jwt, Clock clock) {
        this.sessions = sessions;
        this.jwt = jwt;
        this.clock = clock;
    }

    // 최초 로그인에 성공했을 때 호출되는 메서드
    // LoginService가 비밀번호를 확인한 뒤에만 호출한다. 요청 본문에서 회원 ID를 받지 않는다.
    @Transactional
    public Optional<IssuedTokens> start(long memberId) {
        if (!"ACTIVE".equals(sessions.lockMemberStatus(memberId).orElse(null))) {
            return Optional.empty();
        }
        LocalDateTime now = nowUtc();
        return Optional.of(issue(memberId, UUID.randomUUID(), now, now.plusDays(14)));
    }

    @Transactional
    public Optional<IssuedTokens> rotate(String raw) {
        if (!RefreshTokens.wellFormed(raw)) {
            return Optional.empty();
        }
        byte[] hash = RefreshTokens.hash(raw);
        Long owner = sessions.findOwner(hash).orElse(null);
        if (owner == null) {
            return Optional.empty();
        }

        String status = sessions.lockMemberStatus(owner).orElse(null);
        if (!"ACTIVE".equals(status)) {
            sessions.revokeAllForMember(owner, nowUtc());
            return Optional.empty();
        }
        RefreshSession old = sessions.lockSession(owner, hash).orElse(null);
        LocalDateTime now = nowUtc(); // 잠금을 기다린 시간도 만료 검사에 반영한다.
        if (old == null || !old.getExpiresAt().isAfter(now)) {
            return Optional.empty();
        }
        if (old.isRevoked() || sessions.consume(old.getId(), owner, hash, now) != 1) {
            // 이 트랜잭션에서 예외를 던지면 폐기까지 롤백된다. 401은 호출자가 처리한다.
            sessions.revokeFamily(owner, old.getFamilyId(), now);
            return Optional.empty();
        }
        // 첫 로그인 만료 시각을 그대로 넘긴다. 새 행 저장 또는 JWT 발급 실패 시 모두 롤백한다.
        return Optional.of(issue(owner, old.getFamilyId(), now, old.getExpiresAt()));
    }

    @Transactional
    public void logout(String raw) {
        if (!RefreshTokens.wellFormed(raw)) {
            return;
        }
        byte[] hash = RefreshTokens.hash(raw);
        Long owner = sessions.findOwner(hash).orElse(null);
        if (owner == null) {
            return;
        }
        sessions.lockMemberStatus(owner);
        sessions.lockSession(owner, hash).ifPresent(session ->
                sessions.revokeFamily(owner, session.getFamilyId(), nowUtc()));
    }

    @Transactional
    public void revokeAll(long memberId) {
        sessions.lockMemberStatus(memberId);
        sessions.revokeAllForMember(memberId, nowUtc());
    }

    private IssuedTokens issue(long memberId, UUID family, LocalDateTime now, LocalDateTime expires) {
        String raw = RefreshTokens.generate();
        sessions.saveAndFlush(RefreshSession.issue(memberId, family, RefreshTokens.hash(raw), now, expires));
        String access = jwt.issueAccessToken(memberId);
        return new IssuedTokens(access, raw, expires.toInstant(ZoneOffset.UTC));
    }

    private LocalDateTime nowUtc() {
        // clock.instant() - 현재 시점
        // ZoneOffset.UTC - 해당 시점을 UTC 기준의 LocalDateTime으로 변환
        // truncatedTo(ChronoUnit.MILLIS) - 밀리초보다 작은 단위를 잘라내는 메서드
        return LocalDateTime.ofInstant(clock.instant(), ZoneOffset.UTC).truncatedTo(ChronoUnit.MILLIS);
    }
}
