package com.msafe.domain.repo;

import com.msafe.domain.EnvironmentReadingEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface EnvironmentReadingRepository extends JpaRepository<EnvironmentReadingEntity, UUID> {
    Optional<EnvironmentReadingEntity> findFirstByZoneIdOrderByRecordedAtDesc(String zoneId);
    List<EnvironmentReadingEntity> findByRecordedAtAfterOrderByRecordedAtDesc(Instant after);
}
