package com.msafe.config;

import java.time.Instant;
import java.util.Map;
import javax.sql.DataSource;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HealthController {

    private final DataSource dataSource;

    public HealthController(DataSource dataSource) {
        this.dataSource = dataSource;
    }

    @GetMapping("/")
    public Map<String, Object> root() {
        return Map.of(
            "system", "M-SAFE v2 (SIH 25182) — Spring Boot API",
            "status", "active",
            "timestamp", Instant.now().toString()
        );
    }

    @GetMapping("/api/health")
    public Map<String, Object> health() {
        String dbEngine = "Unknown";
        try (var conn = dataSource.getConnection()) {
            dbEngine = conn.getMetaData().getDatabaseProductName();
        } catch (Exception ignored) {
        }
        return Map.of(
            "status", "healthy",
            "system", "M-SAFE v2 (SIH 25182) — Mining Safety Automation and Field Evaluation",
            "version", "2.0.0",
            "database_engine", dbEngine,
            "timestamp", Instant.now().toString()
        );
    }
}
