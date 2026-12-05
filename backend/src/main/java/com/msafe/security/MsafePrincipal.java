package com.msafe.security;

import com.msafe.domain.Role;

public record MsafePrincipal(
    String id,
    Role role,
    String name,
    String shift,
    String assignedZone
) {
    public boolean isStaff() {
        return role != Role.MINE_WORKER;
    }

    public boolean isOfficerOrManager() {
        return role == Role.SAFETY_OFFICER || role == Role.MINE_MANAGER;
    }
}
