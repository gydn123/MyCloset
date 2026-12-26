package com.mycloset.domain.member.controller;

import com.mycloset.global.response.ApiResponse;
import com.mycloset.global.security.jwt.ActiveMemberConverter.CurrentMember;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 현재 로그인한 회원의 기본 정보 조회 API를 제공한다.
 * 작성일 2026-12-26
 */
@RestController
public class MeController {

    /**
     * 인증 객체에서 회원 번호와 닉네임을 가져온다.
     * 작성일 2026-12-26
     * @param current Spring Security가 이번 요청에서 인증한 회원
     * @return 본인의 회원 번호와 닉네임
     */
    @GetMapping("/api/me")
    public ApiResponse<MeResponse> me(
            // 현재 인증된 사용자의 Principal을 자동으로 주입받는다.
            @AuthenticationPrincipal(errorOnInvalidType = true) CurrentMember current) {
        // 요청 파라미터로 다른 회원 번호가 들어와도 사용하지 않는다.
        // 로그인 회원의 번호와 닉네임을 응답한다.
        return ApiResponse.ok(new MeResponse(current.memberId(), current.nickname()));
    }

    /**
     * 클라이언트에 공개하는 회원 정보만 정의한다.
     * 작성일 2026-12-26
     * @param memberId 회원 번호
     * @param nickname 닉네임
     */
    public record MeResponse(long memberId, String nickname) {}
}
