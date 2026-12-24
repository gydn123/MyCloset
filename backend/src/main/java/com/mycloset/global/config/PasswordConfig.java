package com.mycloset.global.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.crypto.argon2.Argon2PasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

@Configuration(proxyBeanMethods = false)
public class PasswordConfig {

    @Bean
    public PasswordEncoder passwordEncoder() {
        // 솔트 길이(바이트), 해시 길이(바이트), 병렬도, 메모리(KiB), 반복 횟수
        return new Argon2PasswordEncoder(16, 32, 1, 19 * 1024, 2);
    }
}
