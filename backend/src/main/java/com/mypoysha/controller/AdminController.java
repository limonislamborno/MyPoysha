package com.mypoysha.controller;

import com.mypoysha.dto.AdminUserDto;
import com.mypoysha.service.AdminService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/admin")
public class AdminController {

    private final AdminService adminService;

    public AdminController(AdminService adminService) {
        this.adminService = adminService;
    }

    private String getCallerEmail(Authentication authentication) {
        return authentication != null && authentication.getCredentials() != null
                ? authentication.getCredentials().toString()
                : null;
    }

    @GetMapping("/users")
    public ResponseEntity<List<AdminUserDto>> getUsers(Authentication authentication) {
        String email = getCallerEmail(authentication);
        return ResponseEntity.ok(adminService.getAllUsers(email));
    }

    @PostMapping("/users/{userId}/toggle-status")
    public ResponseEntity<AdminUserDto> toggleStatus(@PathVariable UUID userId, Authentication authentication) {
        String email = getCallerEmail(authentication);
        return ResponseEntity.ok(adminService.toggleUserStatus(email, userId));
    }

    @DeleteMapping("/users/{userId}/data")
    public ResponseEntity<Map<String, Object>> deleteUserData(
            @PathVariable UUID userId,
            @RequestParam(required = false) String month,
            Authentication authentication) {
        String email = getCallerEmail(authentication);
        adminService.deleteUserData(email, userId, month);
        return ResponseEntity.ok(Map.of("success", true, "message", "User data reset successfully"));
    }

    @DeleteMapping("/users/{userId}")
    public ResponseEntity<Map<String, Object>> deleteUser(@PathVariable UUID userId, Authentication authentication) {
        String email = getCallerEmail(authentication);
        adminService.deleteUser(email, userId);
        return ResponseEntity.ok(Map.of("success", true, "message", "User and all related data deleted successfully"));
    }
}
