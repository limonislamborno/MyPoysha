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

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
public class AdminService {

    public static final String ADMIN_EMAIL = "limonislamborno@gmail.com";

    private final ProfileRepository profileRepository;
    private final TransactionRepository transactionRepository;
    private final LoanRepository loanRepository;
    private final LoanPaymentRepository loanPaymentRepository;
    private final PlanRepository planRepository;

    @PersistenceContext
    private EntityManager entityManager;

    public AdminService(ProfileRepository profileRepository,
                        TransactionRepository transactionRepository,
                        LoanRepository loanRepository,
                        LoanPaymentRepository loanPaymentRepository,
                        PlanRepository planRepository) {
        this.profileRepository = profileRepository;
        this.transactionRepository = transactionRepository;
        this.loanRepository = loanRepository;
        this.loanPaymentRepository = loanPaymentRepository;
        this.planRepository = planRepository;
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
        verifyAdmin(callerEmail);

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
