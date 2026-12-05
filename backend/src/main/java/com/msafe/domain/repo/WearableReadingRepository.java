package com.msafe.domain.repo;

import com.msafe.domain.WearableReadingEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface WearableReadingRepository extends JpaRepository<WearableReadingEntity, UUID> {
    Optional<WearableReadingEntity> findByExternalEventId(String externalEventId);
    Optional<WearableReadingEntity> findFirstByWorkerIdOrderByRecordedAtDesc(String workerId);
}
