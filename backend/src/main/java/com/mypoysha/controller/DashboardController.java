package com.mypoysha.controller;

import com.mypoysha.dto.DashboardDto;
import com.mypoysha.service.DashboardService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.YearMonth;
import java.util.UUID;

@RestController
@RequestMapping("/api/dashboard")
public class DashboardController {

    private final DashboardService dashboardService;

    public DashboardController(DashboardService dashboardService) {
        this.dashboardService = dashboardService;
    }

    @GetMapping
    public ResponseEntity<DashboardDto> getDashboard(
            Authentication authentication,
            @RequestParam(value = "month", required = false) String monthStr) {
        UUID userId = (UUID) authentication.getPrincipal();
        YearMonth targetMonth = (monthStr != null && !monthStr.isBlank()) ? YearMonth.parse(monthStr) : YearMonth.now();
        return ResponseEntity.ok(dashboardService.getDashboard(userId, targetMonth));
    }
}
