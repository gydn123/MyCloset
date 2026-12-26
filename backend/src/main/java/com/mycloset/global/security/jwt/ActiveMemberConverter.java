package com.mycloset.global.security.jwt;

import com.mycloset.domain.member.entity.MemberStatus;
import com.mycloset.domain.member.repository.MemberRepository;
import org.springframework.core.convert.converter.Converter;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.InvalidBearerTokenException;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

import java.security.Principal;
import java.util.List;

/**
 * 검증을 통과한 JWT와 현재 회원 상태로 이번 요청의 인증 정보를 만든다.
 * 작성일 2026-12-26
 */
public final class ActiveMemberConverter implements Converter<Jwt, JwtAuthenticationToken> {
    private final MemberRepository members;

    /**
     * 보호 요청마다 사용할 회원 조회 저장소를 받는다.
     * 작성일 2026-12-26
     * @param members 회원 저장소
     */
    public ActiveMemberConverter(MemberRepository members) {
        this.members = members;
    }

    /**
     * 검증된 회원 번호로 활성 회원을 조회하고 요청에 필요한 정보만 담는다.
     * 작성일 2026-12-26
     * @param jwt 기존 JwtDecoder에서 서명과 필수 클레임을 확인한 토큰
     * @return 활성 회원을 주체로 갖는 인증 객체
     * @throws InvalidBearerTokenException 회원이 없거나 활성 상태가 아닌 경우
     */
    @Override
    public JwtAuthenticationToken convert(Jwt jwt) {
        // AccessTokenValidator에서 subject가 양의 long 범위인지 먼저 확인한다.
        long memberId = Long.parseLong(jwt.getSubject());

        // JWT가 발급된 뒤에도 회원은 정지되거나 탈퇴할 수 있다.
        var member = members.findById(memberId)
                .filter(row -> row.getStatus() == MemberStatus.ACTIVE)
                .orElseThrow(() -> new InvalidBearerTokenException("회원 인증에 실패했습니다."));

        // JPA 엔티티는 인증 객체에 보관하지 않는다.
        var principal = new CurrentMember(memberId, member.getNickname());

        // 회원 역할을 도입하기 전까지 별도 권한을 부여하지 않는다.
        return new JwtAuthenticationToken(jwt, principal, List.of());
    }

    /**
     * 인증이 확인된 현재 회원의 요청 단위 정보다.
     * 작성일 2026-12-26
     * @param memberId JWT에서 검증한 회원 번호
     * @param nickname 이번 요청에서 조회한 닉네임
     */
    public record CurrentMember(long memberId, String nickname) implements Principal {
        /**
         * 인증 주체를 식별할 때 변경 가능한 닉네임 대신 회원 번호를 사용한다.
         * 작성일 2026-12-26
         * @return 회원 번호 문자열
         */
        @Override
        public String getName() {
            return Long.toString(memberId);
        }

        /**
         * 객체 출력에서 사용자 정보를 숨긴다.
         * 작성일 2026-12-26
         * @return 비식별 문자열
         */
        @Override
        public String toString() {
            return "CurrentMember[redacted]";
        }
    }
}
