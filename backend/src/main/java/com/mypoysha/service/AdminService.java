package com.mypoysha.service;

import com.mypoysha.dto.AdminUserDto;
import com.mypoysha.entity.Loan;
import com.mypoysha.entity.LoanPayment;
import com.mypoysha.entity.Plan;
import com.mypoysha.entity.Profile;
import com.mypoysha.entity.Transaction;
import com.mypoysha.repo.*;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
public class AdminService {

    public static final String ADMIN_EMAIL = "limonislamborno@gmail.com";

    private final ProfileRepository profileRepository;
    private final TransactionRepository transactionRepository;
    private final LoanRepository loanRepository;
    private final LoanPaymentRepository loanPaymentRepository;
    private final PlanRepository planRepository;
    private final MonthlyCarryoverService monthlyCarryoverService;

    @PersistenceContext
    private EntityManager entityManager;

    public AdminService(ProfileRepository profileRepository,
                        TransactionRepository transactionRepository,
                        LoanRepository loanRepository,
                        LoanPaymentRepository loanPaymentRepository,
                        PlanRepository planRepository,
                        MonthlyCarryoverService monthlyCarryoverService) {
        this.profileRepository = profileRepository;
        this.transactionRepository = transactionRepository;
        this.loanRepository = loanRepository;
        this.loanPaymentRepository = loanPaymentRepository;
        this.planRepository = planRepository;
        this.monthlyCarryoverService = monthlyCarryoverService;
    }

    public void verifyAdmin(String callerEmail) {
        if (callerEmail == null || !callerEmail.equalsIgnoreCase(ADMIN_EMAIL)) {
            throw new SecurityException("Access denied: Admin privileges required.");
        }
    }

    @Transactional(readOnly = true)
    public List<AdminUserDto> getAllUsers(String callerEmail) {
        verifyAdmin(callerEmail);

        List<Profile> profiles = profileRepository.findAll();
        List<AdminUserDto> list = new ArrayList<>();
        for (Profile p : profiles) {
            long txnCount = transactionRepository.countByUserId(p.getId());
            long loanCount = loanRepository.countByUserId(p.getId());
            list.add(AdminUserDto.builder()
                    .userId(p.getId())
                    .email(p.getEmail())
                    .displayName(p.getDisplayName())
                    .active(p.isActive())
                    .createdAt(p.getCreatedAt())
                    .transactionCount(txnCount)
                    .loanCount(loanCount)
                    .build());
        }
        return list;
    }

    @Transactional
    public AdminUserDto toggleUserStatus(String callerEmail, UUID targetUserId) {
        verifyAdmin(callerEmail);

        Profile profile = profileRepository.findById(targetUserId)
                .orElseThrow(() -> new IllegalArgumentException("User not found: " + targetUserId));

        profile.setActive(!profile.isActive());
        profile = profileRepository.save(profile);

        long txnCount = transactionRepository.countByUserId(profile.getId());
        long loanCount = loanRepository.countByUserId(profile.getId());

        return AdminUserDto.builder()
                .userId(profile.getId())
                .email(profile.getEmail())
                .displayName(profile.getDisplayName())
                .active(profile.isActive())
                .createdAt(profile.getCreatedAt())
                .transactionCount(txnCount)
                .loanCount(loanCount)
                .build();
    }

    @Transactional
    public void deleteUserData(String callerEmail, UUID targetUserId) {
        deleteUserData(callerEmail, targetUserId, null);
    }

    @Transactional
    public void deleteUserData(String callerEmail, UUID targetUserId, String monthStr) {
        verifyAdmin(callerEmail);

        if (monthStr != null && !monthStr.trim().isEmpty() && !"all".equalsIgnoreCase(monthStr.trim())) {
            YearMonth targetMonth = YearMonth.parse(monthStr.trim());
            deleteUserMonthData(targetUserId, targetMonth);
        } else {
            deleteAllUserData(targetUserId);
        }
        monthlyCarryoverService.syncMonthlyCarryover(targetUserId);
    }

    private void deleteUserMonthData(UUID targetUserId, YearMonth targetMonth) {
        // 1. Transactions in targetMonth
        List<Transaction> monthTxns = transactionRepository.findByUserId(targetUserId).stream()
                .filter(t -> t.getTxnDate() != null && YearMonth.from(t.getTxnDate()).equals(targetMonth))
                .collect(Collectors.toList());

        for (Transaction t : monthTxns) {
            try {
                entityManager.createNativeQuery(
                    "UPDATE loan_payments SET transaction_id = NULL WHERE transaction_id = :txnId"
                ).setParameter("txnId", t.getId()).executeUpdate();
            } catch (Exception ignored) {
            }
            t.setLinkedLoan(null);
        }
        transactionRepository.saveAllAndFlush(monthTxns);
        transactionRepository.deleteAll(monthTxns);
        transactionRepository.flush();

        // 2. Loan payments in targetMonth
        List<Loan> userLoans = loanRepository.findByUserId(targetUserId);
        for (Loan l : userLoans) {
            List<LoanPayment> payments = loanPaymentRepository.findByLoanId(l.getId()).stream()
                    .filter(p -> p.getPaymentDate() != null && YearMonth.from(p.getPaymentDate()).equals(targetMonth))
                    .collect(Collectors.toList());
            for (LoanPayment p : payments) {
                if (l.getPaidAmount() != null && p.getAmount() != null) {
                    BigDecimal newPaid = l.getPaidAmount().subtract(p.getAmount());
                    l.setPaidAmount(newPaid.compareTo(BigDecimal.ZERO) < 0 ? BigDecimal.ZERO : newPaid);
                }
            }
            loanRepository.saveAndFlush(l);
            loanPaymentRepository.deleteAll(payments);
            loanPaymentRepository.flush();
        }

        // 3. Loans created in targetMonth
        List<Loan> monthLoans = userLoans.stream()
                .filter(l -> l.getLoanDate() != null && YearMonth.from(l.getLoanDate()).equals(targetMonth))
                .collect(Collectors.toList());
        for (Loan l : monthLoans) {
            try {
                entityManager.createNativeQuery(
                    "UPDATE transactions SET linked_loan_id = NULL WHERE linked_loan_id = :loanId"
                ).setParameter("loanId", l.getId()).executeUpdate();
            } catch (Exception ignored) {
            }
            List<LoanPayment> payments = loanPaymentRepository.findByLoanId(l.getId());
            loanPaymentRepository.deleteAll(payments);
        }
        loanPaymentRepository.flush();
        loanRepository.deleteAll(monthLoans);
        loanRepository.flush();

        // 4. Plans in targetMonth
        List<Plan> monthPlans = planRepository.findByUserId(targetUserId).stream()
                .filter(p -> p.getPlanDate() != null && YearMonth.from(p.getPlanDate()).equals(targetMonth))
                .collect(Collectors.toList());
        planRepository.deleteAll(monthPlans);
        planRepository.flush();
    }

    private void deleteAllUserData(UUID targetUserId) {
        // 1. Unlink transactions from loan_payments
        try {
            entityManager.createNativeQuery(
                "UPDATE loan_payments SET transaction_id = NULL WHERE transaction_id IN (SELECT id FROM transactions WHERE user_id = :userId)"
            ).setParameter("userId", targetUserId).executeUpdate();
        } catch (Exception ignored) {
        }

        // 2. Delete loan payments for all loans of this user
        List<Loan> userLoans = loanRepository.findByUserId(targetUserId);
        for (Loan l : userLoans) {
            try {
                List<LoanPayment> payments = loanPaymentRepository.findByLoanId(l.getId());
                loanPaymentRepository.deleteAll(payments);
            } catch (Exception ignored) {
            }
        }
        loanPaymentRepository.flush();

        // 3. Unlink transactions from loans and delete transactions
        List<Transaction> userTxns = transactionRepository.findByUserId(targetUserId);
        for (Transaction t : userTxns) {
            t.setLinkedLoan(null);
        }
        transactionRepository.saveAllAndFlush(userTxns);
        transactionRepository.deleteAll(userTxns);
        transactionRepository.flush();

        // 4. Delete loans
        loanRepository.deleteAll(userLoans);
        loanRepository.flush();

        // 5. Delete plans
        List<Plan> userPlans = planRepository.findByUserId(targetUserId);
        planRepository.deleteAll(userPlans);
        planRepository.flush();
    }

    @Transactional
    public void deleteUser(String callerEmail, UUID targetUserId) {
        verifyAdmin(callerEmail);

        Profile profile = profileRepository.findById(targetUserId).orElse(null);
        if (profile != null && profile.getEmail() != null && profile.getEmail().equalsIgnoreCase(ADMIN_EMAIL)) {
            throw new IllegalArgumentException("Cannot delete the administrator account.");
        }

        // 1. Delete all financial data and plans
        deleteUserData(callerEmail, targetUserId);

        // 2. Delete user profile
        if (profile != null) {
            profileRepository.delete(profile);
        } else {
            profileRepository.deleteById(targetUserId);
        }

        // 3. Attempt to delete from auth.users if accessible
        try {
            entityManager.createNativeQuery("DELETE FROM auth.users WHERE id = :userId")
                    .setParameter("userId", targetUserId)
                    .executeUpdate();
        } catch (Exception e) {
            // If auth schema is isolated or restricted
        }
    }
}
