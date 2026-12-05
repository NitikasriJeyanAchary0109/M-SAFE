package com.msafe.domain;

import java.util.Arrays;
import java.util.Optional;

public enum Role {
    MINE_WORKER("mine_worker", "Mine Worker"),
    SHIFT_INCHARGE("shift_incharge", "Shift In Charge"),
    SAFETY_OFFICER("safety_officer", "Safety Officer"),
    MINE_MANAGER("mine_manager", "Mine Manager");

    private final String code;
    private final String displayName;

    Role(String code, String displayName) {
        this.code = code;
        this.displayName = displayName;
    }

    public String code() {
        return code;
    }

    public String displayName() {
        return displayName;
    }

    public String authority() {
        return "ROLE_" + name();
    }

    public static Optional<Role> fromCode(String raw) {
        if (raw == null) return Optional.empty();
        String norm = raw.trim().toLowerCase();
        return Arrays.stream(values()).filter(r -> r.code.equals(norm)).findFirst();
    }
}
