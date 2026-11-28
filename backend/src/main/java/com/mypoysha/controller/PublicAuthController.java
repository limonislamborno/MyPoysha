package com.mypoysha.controller;

import com.mypoysha.repo.ProfileRepository;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/public/auth")
public class PublicAuthController {

    private final ProfileRepository profileRepository;

    @PersistenceContext
    private EntityManager entityManager;

    public PublicAuthController(ProfileRepository profileRepository) {
        this.profileRepository = profileRepository;
    }

    @GetMapping("/check-email")
    public ResponseEntity<Map<String, Object>> checkEmail(@RequestParam("email") String email) {
        if (email == null || email.trim().isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of("error", "Email is required"));
        }
        String cleanEmail = email.trim().toLowerCase();

        boolean existsInProfiles = profileRepository.existsByEmailIgnoreCase(cleanEmail);

        boolean existsInAuth = false;
        try {
            Number count = (Number) entityManager.createNativeQuery(
                "SELECT count(*) FROM auth.users WHERE lower(email) = :email"
            ).setParameter("email", cleanEmail).getSingleResult();
            existsInAuth = count != null && count.longValue() > 0;
        } catch (Exception ignored) {
            // Fallback to profiles if auth.users is restricted
        }

        boolean exists = existsInProfiles || existsInAuth;

        return ResponseEntity.ok(Map.of(
            "email", cleanEmail,
            "exists", exists
        ));
    }
}
