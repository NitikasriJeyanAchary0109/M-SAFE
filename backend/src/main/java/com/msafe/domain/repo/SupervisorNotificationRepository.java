package com.msafe.domain.repo;

import com.msafe.domain.SupervisorNotificationEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SupervisorNotificationRepository extends JpaRepository<SupervisorNotificationEntity, UUID> {
    Optional<SupervisorNotificationEntity> findByClientEventId(String clientEventId);
    List<SupervisorNotificationEntity> findTop20ByOrderByCreatedAtDesc();
    List<SupervisorNotificationEntity> findByWorkerIdOrderByCreatedAtDesc(String workerId);
}
