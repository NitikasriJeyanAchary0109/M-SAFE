package com.msafe.domain.repo;

import com.msafe.domain.AlertEntity;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface AlertRepository extends JpaRepository<AlertEntity, UUID> {
    Optional<AlertEntity> findByClientEventId(String clientEventId);
    List<AlertEntity> findTop50ByOrderByCreatedAtDesc();
    Page<AlertEntity> findAllByOrderByCreatedAtDesc(Pageable pageable);
    List<AlertEntity> findByResolvedFalseOrderByCreatedAtDesc();
    List<AlertEntity> findByWorkerIdAndCreatedAtAfterOrderByCreatedAtDesc(String workerId, Instant after);
    List<AlertEntity> findByCreatedAtAfterOrderByCreatedAtDesc(Instant after);
    List<AlertEntity> findBySeverityAndResolvedFalse(String severity);
}
