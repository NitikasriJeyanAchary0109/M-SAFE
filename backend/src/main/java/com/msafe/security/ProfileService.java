package com.msafe.security;

import com.msafe.domain.Role;
import com.msafe.domain.UserRoleEntity;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.UserRoleRepository;
import com.msafe.domain.repo.WorkerRepository;
import java.util.Optional;
import org.springframework.stereotype.Service;

@Service
public class ProfileService {

    public record UserProfileDto(
        String id,
        String role,
        String name,
        String shift,
        String phone,
        String dob,
        String blood_group,
        String address,
        String working_area,
        String designation,
        String assigned_zone,
        String rfid_tag
    ) {}

    private final WorkerRepository workerRepository;
    private final UserRoleRepository userRoleRepository;

    public ProfileService(WorkerRepository workerRepository, UserRoleRepository userRoleRepository) {
        this.workerRepository = workerRepository;
        this.userRoleRepository = userRoleRepository;
    }

    public Optional<UserProfileDto> findProfile(Role role, String rawId) {
        if (rawId == null || rawId.isBlank()) return Optional.empty();
        String nid = rawId.trim();

        if (role == Role.MINE_WORKER) {
            Optional<WorkerEntity> opt = workerRepository.findByWorkerIdIgnoreCase(nid);
            if (opt.isEmpty()) return Optional.empty();
            WorkerEntity w = opt.get();
            if (!"active".equalsIgnoreCase(w.getStatus())) return Optional.empty();
            UserRoleEntity acct = userRoleRepository.findByWorkerIdIgnoreCase(w.getWorkerId()).orElse(null);

            return Optional.of(new UserProfileDto(
                w.getWorkerId(),
                role.code(),
                w.getName(),
                w.getShift(),
                nonBlank(w.getContactNumber(), acct != null ? acct.getPhone() : ""),
                nonBlank(w.getDob(), acct != null ? acct.getDob() : ""),
                nonBlank(w.getBloodGroup(), acct != null ? acct.getBloodGroup() : ""),
                nonBlank(w.getAddress(), acct != null ? acct.getAddress() : ""),
                nonBlank(w.getWorkingArea(), formatZone(w.getAssignedZone())),
                nonBlank(w.getDesignation(), acct != null ? acct.getDesignation() : "Mine Worker"),
                w.getAssignedZone(),
                w.getRfidTag()
            ));
        }

        Optional<UserRoleEntity> staffOpt = userRoleRepository.findByRoleAndStaffIdIgnoreCase(role.code(), nid);
        return staffOpt.map(r -> new UserProfileDto(
            r.getStaffId(),
            role.code(),
            r.getName(),
            nonBlank(r.getShift(), ""),
            nonBlank(r.getPhone(), ""),
            nonBlank(r.getDob(), ""),
            nonBlank(r.getBloodGroup(), ""),
            nonBlank(r.getAddress(), ""),
            nonBlank(r.getWorkingArea(), ""),
            nonBlank(r.getDesignation(), role.displayName()),
            r.getAssignedZone(),
            null
        ));
    }

    private static String nonBlank(String primary, String fallback) {
        if (primary != null && !primary.isBlank()) return primary;
        return fallback != null ? fallback : "";
    }

    private static String formatZone(String zoneId) {
        if (zoneId == null || zoneId.isBlank()) return "";
        return zoneId.toUpperCase().replace("-", " ");
    }
}
