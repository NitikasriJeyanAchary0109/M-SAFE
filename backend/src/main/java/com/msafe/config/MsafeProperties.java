package com.msafe.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "msafe")
public record MsafeProperties(
    Jwt jwt,
    Hardware hardware,
    Rag rag,
    Notifications notifications
) {
    public record Jwt(String secret, long expirationMs) {}
    public record Hardware(String apiKey, boolean requireKey) {}
    public record Rag(String knowledgeDir, String geminiApiKey, String geminiModel) {}
    public record Notifications(String smsWebhookUrl) {}
}
