package com.msafe.domain.repo;

import com.msafe.domain.WorkerEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface WorkerRepository extends JpaRepository<WorkerEntity, String> {
    Optional<WorkerEntity> findByWorkerIdIgnoreCase(String workerId);
    boolean existsByWorkerIdIgnoreCase(String workerId);
    boolean existsByRfidTagIgnoreCase(String rfidTag);
    List<WorkerEntity> findByAssignedZone(String assignedZone);
    List<WorkerEntity> findByStatus(String status);
}
