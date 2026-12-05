package com.msafe.security;

import com.msafe.config.MsafeProperties;
import com.msafe.domain.Role;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Date;
import javax.crypto.SecretKey;
import org.springframework.stereotype.Service;

@Service
public class JwtService {

    private final SecretKey key;
    private final long expirationMs;

    public JwtService(MsafeProperties properties) {
        String rawSecret = properties.jwt() != null && properties.jwt().secret() != null
            ? properties.jwt().secret()
            : "msafe-sih25182-dev-secret-key-at-least-32-bytes";
        this.key = Keys.hmacShaKeyFor(sha256(rawSecret));
        this.expirationMs = properties.jwt() != null && properties.jwt().expirationMs() > 0
            ? properties.jwt().expirationMs()
            : 86_400_000L;
    }

    public String issueToken(MsafePrincipal principal) {
        Date now = new Date();
        Date exp = new Date(now.getTime() + expirationMs);
        return Jwts.builder()
            .subject(principal.id())
            .claim("role", principal.role().code())
            .claim("name", principal.name())
            .claim("shift", principal.shift() == null ? "" : principal.shift())
            .claim("zone", principal.assignedZone() == null ? "" : principal.assignedZone())
            .issuedAt(now)
            .expiration(exp)
            .signWith(key)
            .compact();
    }

    public MsafePrincipal parseToken(String token) {
        Claims claims = Jwts.parser()
            .verifyWith(key)
            .build()
            .parseSignedClaims(token)
            .getPayload();

        Role role = Role.fromCode(claims.get("role", String.class))
            .orElseThrow(() -> new IllegalArgumentException("Invalid role claim"));
        String shift = claims.get("shift", String.class);
        String zone = claims.get("zone", String.class);
        return new MsafePrincipal(
            claims.getSubject(),
            role,
            claims.get("name", String.class),
            shift != null && !shift.isBlank() ? shift : null,
            zone != null && !zone.isBlank() ? zone : null
        );
    }

    private static byte[] sha256(String secret) {
        try {
            return MessageDigest.getInstance("SHA-256").digest(secret.getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
