package com.mycloset.domain.auth.repository;

import com.mycloset.domain.auth.entity.RefreshSession;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

public interface RefreshSessionRepository extends JpaRepository<RefreshSession, Long> {

    // 잠금 전에 소유자 번호만 읽는다. 폐기된 행도 재사용 판정에 필요하다.
    @Query("select s.memberId from RefreshSession s where s.tokenHash = :hash")
    Optional<Long> findOwner(@Param("hash") byte[] hash);

    // SQL Server에서 같은 회원에 대한 로그인, 갱신, 로그아웃의 잠금 순서를 통일한다.
    @Query(value = """
            SELECT status FROM dbo.[MEMBER] WITH (UPDLOCK, HOLDLOCK)
            WHERE id = :memberId
            """, nativeQuery = true)
    Optional<String> lockMemberStatus(@Param("memberId") long memberId);

    @Query(value = """
            SELECT s.* FROM dbo.REFRESH_SESSION AS s WITH (UPDLOCK, HOLDLOCK)
            WHERE s.member_id = :memberId AND s.token_hash = :hash
            """, nativeQuery = true)
    Optional<RefreshSession> lockSession(@Param("memberId") long memberId, @Param("hash") byte[] hash);

    @Modifying
    @Query("""
            update RefreshSession s set s.revokedAt = :now
            where s.id = :id and s.memberId = :memberId and s.tokenHash = :hash
              and s.revokedAt is null and s.expiresAt > :now
            """)
    int consume(@Param("id") long id, @Param("memberId") long memberId,
                @Param("hash") byte[] hash, @Param("now") LocalDateTime now);

    @Modifying
    @Query("""
            update RefreshSession s set s.revokedAt = :now
            where s.memberId = :memberId and s.familyId = :familyId and s.revokedAt is null
            """)
    int revokeFamily(@Param("memberId") long memberId, @Param("familyId") UUID familyId,
                     @Param("now") LocalDateTime now);

    @Modifying
    @Query("""
            update RefreshSession s set s.revokedAt = :now
            where s.memberId = :memberId and s.revokedAt is null
            """)
    int revokeAllForMember(@Param("memberId") long memberId, @Param("now") LocalDateTime now);
}
