package com.mypoysha.controller;

import com.mypoysha.entity.Profile;
import com.mypoysha.repo.ProfileRepository;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final ProfileRepository profileRepository;

    public AuthController(ProfileRepository profileRepository) {
        this.profileRepository = profileRepository;
    }

    @GetMapping("/status")
    public ResponseEntity<Map<String, Object>> getAuthStatus(Authentication authentication) {
        UUID userId = (UUID) authentication.getPrincipal();
        String email = authentication.getCredentials() != null ? authentication.getCredentials().toString() : "";

        Profile profile = profileRepository.findById(userId).orElse(null);
        boolean isActive = profile == null || profile.isActive();

        return ResponseEntity.ok(Map.of(
                "userId", userId,
                "email", email,
                "active", isActive
        ));
    }
}
