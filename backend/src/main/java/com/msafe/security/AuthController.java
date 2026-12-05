package com.msafe.security;

import com.msafe.domain.Role;
import jakarta.validation.constraints.NotBlank;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api")
public class AuthController {

    public record IdLoginRequest(@NotBlank String role, @NotBlank String id) {}

    public record AuthResponse(boolean success, String token, ProfileService.UserProfileDto user) {}

    private final ProfileService profileService;
    private final JwtService jwtService;

    public AuthController(ProfileService profileService, JwtService jwtService) {
        this.profileService = profileService;
        this.jwtService = jwtService;
    }

    @PostMapping("/auth/id-login")
    public AuthResponse idLogin(@RequestBody IdLoginRequest req) {
        Role role = Role.fromCode(req.role())
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Role and ID are required."));

        if (req.id() == null || req.id().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Role and ID are required.");
        }

        ProfileService.UserProfileDto profile = profileService.findProfile(role, req.id())
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.UNAUTHORIZED,
                "ID not recognised for this role. Contact Admin for access."
            ));

        MsafePrincipal principal = new MsafePrincipal(
            profile.id(),
            role,
            profile.name(),
            profile.shift(),
            profile.assigned_zone()
        );
        String token = jwtService.issueToken(principal);
        return new AuthResponse(true, token, profile);
    }

    @GetMapping("/auth/me")
    public ProfileService.UserProfileDto me(@AuthenticationPrincipal MsafePrincipal principal) {
        if (principal == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Not signed in.");
        }
        return profileService.findProfile(principal.role(), principal.id())
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Profile not found."));
    }

    @GetMapping("/profile/{role}/{id}")
    public ProfileService.UserProfileDto profile(
        @PathVariable String role,
        @PathVariable String id,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        Role targetRole = Role.fromCode(role)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Invalid role."));

        if (principal.role() == Role.MINE_WORKER && !principal.id().equalsIgnoreCase(id)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Workers can only view their own profile.");
        }

        return profileService.findProfile(targetRole, id)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Profile not found."));
    }

    @PostMapping("/auth/register")
    public ResponseEntity<Map<String, String>> registerDisabled() {
        return ResponseEntity.status(HttpStatus.FORBIDDEN).body(Map.of(
            "error",
            "Public self-service signup is disabled. Accounts must be provisioned by a Mine Manager or Safety Officer."
        ));
    }
}
