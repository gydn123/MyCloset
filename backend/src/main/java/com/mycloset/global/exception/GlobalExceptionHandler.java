package com.mycloset.global.exception;

import com.mycloset.global.response.ApiResponse;
import lombok.extern.slf4j.Slf4j;
import org.jspecify.annotations.Nullable;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.servlet.mvc.method.annotation.ResponseEntityExceptionHandler;

@Slf4j
@RestControllerAdvice
public class GlobalExceptionHandler extends ResponseEntityExceptionHandler {

    @ExceptionHandler(BusinessException.class)
    public ResponseEntity<ApiResponse<Void>> handleBusiness(BusinessException ex) {
        return failure(ex.getErrorCode());
    }

    @Override
    protected ResponseEntity<Object> createResponseEntity(
            @Nullable Object body, HttpHeaders headers,
            HttpStatusCode statusCode, WebRequest request) {

        ApiResponse<Void> error = switch (statusCode.value()) {
            case 400 -> errorBody(ErrorCode.INVALID_FIELD);
            case 404 -> errorBody(ErrorCode.RESOURCE_NOT_FOUND);
            case 405 -> errorBody(ErrorCode.METHOD_NOT_ALLOWED);
            case 500 -> errorBody(ErrorCode.INTERNAL_SERVER_ERROR);
            default -> ApiResponse.fail("HTTP_" + statusCode.value(), "요청을 처리할 수 없습니다.");
        };
        return new ResponseEntity<>(error, headers, statusCode);
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiResponse<Void>> handleUnexpected(Exception ex) {
        log.error("처리하지 못한 예외 유형: {}", ex.getClass().getName());
        return failure(ErrorCode.INTERNAL_SERVER_ERROR);
    }

    private ResponseEntity<ApiResponse<Void>> failure(ErrorCode code) {
        return ResponseEntity.status(code.getStatus()).body(errorBody(code));
    }

    private ApiResponse<Void> errorBody(ErrorCode code) {
        return ApiResponse.fail(code.name(), code.getMessage());
    }
}
