package com.mycloset.domain.auth.controller;

import com.mycloset.domain.auth.dto.request.SignupRequest;
import com.mycloset.domain.auth.dto.response.SignupResponse;
import com.mycloset.domain.auth.service.SignupService;
import com.mycloset.global.response.ApiResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class SignupController {

    private final SignupService signupService;

    @PostMapping("/signup")
    @ResponseStatus(HttpStatus.CREATED)
    public ApiResponse<SignupResponse> signup(@Valid @RequestBody SignupRequest request) {
        return ApiResponse.ok(signupService.signup(request));
    }
}
