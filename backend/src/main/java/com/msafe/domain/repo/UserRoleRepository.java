package com.msafe.domain.repo;

import com.msafe.domain.UserRoleEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserRoleRepository extends JpaRepository<UserRoleEntity, UUID> {
    Optional<UserRoleEntity> findByRoleAndStaffIdIgnoreCase(String role, String staffId);
    Optional<UserRoleEntity> findByWorkerIdIgnoreCase(String workerId);
    boolean existsByStaffIdIgnoreCase(String staffId);
    boolean existsByEmailIgnoreCase(String email);
    List<UserRoleEntity> findByRoleNot(String role);
    List<UserRoleEntity> findByRole(String role);
}
