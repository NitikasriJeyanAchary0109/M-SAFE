package com.msafe.domain.repo;

import com.msafe.domain.PpeEntryLogEntity;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PpeEntryLogRepository extends JpaRepository<PpeEntryLogEntity, UUID> {
    Optional<PpeEntryLogEntity> findByExternalScanId(String externalScanId);
    List<PpeEntryLogEntity> findByWorkerIdOrderByScannedAtDesc(String workerId);
    List<PpeEntryLogEntity> findByWorkerIdAndScannedAtAfterOrderByScannedAtDesc(String workerId, Instant after);
    List<PpeEntryLogEntity> findByScannedAtAfterOrderByScannedAtDesc(Instant after);
    Page<PpeEntryLogEntity> findAllByOrderByScannedAtDesc(Pageable pageable);
    Page<PpeEntryLogEntity> findByWorkerIdOrderByScannedAtDesc(String workerId, Pageable pageable);
    Page<PpeEntryLogEntity> findByCompliantOrderByScannedAtDesc(boolean compliant, Pageable pageable);
    Optional<PpeEntryLogEntity> findFirstByWorkerIdOrderByScannedAtDesc(String workerId);
}
