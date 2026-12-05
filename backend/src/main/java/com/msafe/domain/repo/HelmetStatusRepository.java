package com.msafe.domain.repo;

import com.msafe.domain.HelmetStatusEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface HelmetStatusRepository extends JpaRepository<HelmetStatusEntity, UUID> {
    Optional<HelmetStatusEntity> findFirstByWorkerIdOrderByRecordedAtDesc(String workerId);
}
