package com.msafe.notifications;

import com.msafe.config.MsafeProperties;
import com.msafe.domain.AlertEntity;
import com.msafe.domain.SupervisorNotificationEntity;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.MediaType;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

@Service
public class NotificationService {

    private static final Logger log = LoggerFactory.getLogger(NotificationService.class);

    private final MsafeProperties properties;
    private final JavaMailSender mailSender;
    private final RestClient restClient;

    public NotificationService(MsafeProperties properties, ObjectProvider<JavaMailSender> mailSenderProvider) {
        this.properties = properties;
        this.mailSender = mailSenderProvider.getIfAvailable();
        this.restClient = RestClient.create();
    }

    @Async
    public void dispatchAlertNotification(AlertEntity alert) {
        log.info("[NOTIFY ALERT {}] {} (worker={}, zone={})",
            alert.getSeverity().toUpperCase(), alert.getMessage(), alert.getWorkerId(), alert.getZoneId());

        String webhook = properties.notifications() != null ? properties.notifications().smsWebhookUrl() : null;
        if (webhook != null && !webhook.isBlank()) {
            try {
                restClient.post()
                    .uri(webhook)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of(
                        "event", "ALERT",
                        "id", alert.getId().toString(),
                        "severity", alert.getSeverity(),
                        "type", alert.getType(),
                        "worker_id", alert.getWorkerId() != null ? alert.getWorkerId() : "",
                        "zone_id", alert.getZoneId() != null ? alert.getZoneId() : "",
                        "message", alert.getMessage()
                    ))
                    .retrieve()
                    .toBodilessEntity();
            } catch (Exception ex) {
                log.warn("SMS webhook dispatch failed: {}", ex.getMessage());
            }
        }
    }

    @Async
    public void dispatchSupervisorNotice(SupervisorNotificationEntity notice, String recipientEmail) {
        log.info("[NOTIFY {}] to {} ({}): {}", notice.getType(), notice.getWorkerName(), notice.getWorkerId(), notice.getTitle());

        if (mailSender != null && recipientEmail != null && !recipientEmail.isBlank()) {
            try {
                SimpleMailMessage msg = new SimpleMailMessage();
                msg.setTo(recipientEmail);
                msg.setSubject("M-SAFE: " + notice.getTitle());
                msg.setText(notice.getMessage() + "\n\nIssued by: " + notice.getIssuedBy());
                mailSender.send(msg);
            } catch (Exception ex) {
                log.warn("Email notification skipped/failed: {}", ex.getMessage());
            }
        }
    }
}
