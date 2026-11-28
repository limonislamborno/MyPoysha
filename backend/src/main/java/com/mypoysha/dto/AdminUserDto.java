package com.mypoysha.dto;

import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.AllArgsConstructor;
import lombok.Builder;

import java.time.ZonedDateTime;
import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class AdminUserDto {
    private UUID userId;
    private String email;
    private String displayName;
    private boolean active;
    private ZonedDateTime createdAt;
    private long transactionCount;
    private long loanCount;
}
