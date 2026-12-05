package com.mypoysha.service;

import com.mypoysha.dto.LoanDto;
import com.mypoysha.entity.Category;
import com.mypoysha.entity.Loan;
import com.mypoysha.entity.LoanPayment;
import com.mypoysha.entity.Transaction;
import com.mypoysha.repo.CategoryRepository;
import com.mypoysha.repo.LoanPaymentRepository;
import com.mypoysha.repo.LoanRepository;
import com.mypoysha.repo.TransactionRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@Transactional
public class LoanService {

    private final LoanRepository loanRepository;
    private final TransactionRepository transactionRepository;
    private final LoanPaymentRepository loanPaymentRepository;
    private final CategoryRepository categoryRepository;
    private final MonthlyCarryoverService monthlyCarryoverService;

    public LoanService(LoanRepository loanRepository,
                       TransactionRepository transactionRepository,
                       LoanPaymentRepository loanPaymentRepository,
                       CategoryRepository categoryRepository,
                       MonthlyCarryoverService monthlyCarryoverService) {
        this.loanRepository = loanRepository;
        this.transactionRepository = transactionRepository;
        this.loanPaymentRepository = loanPaymentRepository;
        this.categoryRepository = categoryRepository;
        this.monthlyCarryoverService = monthlyCarryoverService;
    }

    public List<LoanDto> getLoans(UUID userId) {
        Set<UUID> loansWithBalanceTxn = transactionRepository.findByUserId(userId).stream()
                .filter(t -> t.getLinkedLoan() != null)
                .filter(t -> {
                    String catId = t.getCategory() != null ? t.getCategory().getId() : null;
                    return "loan_given".equals(catId) || "loan_taken".equals(catId);
                })
                .map(t -> t.getLinkedLoan().getId())
                .collect(Collectors.toSet());

        return loanRepository.findByUserId(userId).stream()
                .map(loan -> mapToDto(loan, loansWithBalanceTxn.contains(loan.getId())))
                .collect(Collectors.toList());
    }

    private Transaction buildInitialLoanTransaction(UUID userId, Loan loan) {
        Transaction txn = new Transaction();
        txn.setUserId(userId);
        txn.setAmount(loan.getAmount());
        txn.setTxnDate(loan.getLoanDate());
        String loanNote = loan.getPersonName();
        if (loan.getNote() != null && !loan.getNote().trim().isEmpty() && !"null".equalsIgnoreCase(loan.getNote().trim())) {
            loanNote += " (" + loan.getNote().trim() + ")";
        }
        txn.setNote(loanNote);
        txn.setLinkedLoan(loan);

        if ("lent".equals(loan.getType())) {
            txn.setType("expense");
            txn.setCategory(categoryRepository.findById("loan_given").orElseThrow());
        } else if ("borrowed".equals(loan.getType())) {
            txn.setType("income");
            txn.setCategory(categoryRepository.findById("loan_taken").orElseThrow());
        }
        return txn;
    }

    @Transactional
    public LoanDto createLoan(UUID userId, LoanDto dto) {
        Loan loan = new Loan();
        loan.setUserId(userId);
        loan.setType(dto.getType());
        loan.setPersonName(dto.getPersonName());
        loan.setAmount(dto.getAmount());
        loan.setPaidAmount(BigDecimal.ZERO);
        loan.setNote(dto.getNote());
        loan.setLoanDate(dto.getLoanDate());
        loan.setDueDate(dto.getDueDate());
        
        Loan savedLoan = loanRepository.save(loan);

        boolean affectBalance = dto.getAffectBalance() == null || dto.getAffectBalance();
        if (affectBalance) {
            Transaction txn = buildInitialLoanTransaction(userId, savedLoan);
            transactionRepository.save(txn);
            monthlyCarryoverService.syncMonthlyCarryover(userId);
        }

        return mapToDto(savedLoan, affectBalance);
    }

    @Transactional
    public LoanDto updateLoan(UUID loanId, UUID userId, LoanDto dto) {
        Loan loan = loanRepository.findById(loanId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Loan not found"));
        if (!loan.getUserId().equals(userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Unauthorized");
        }

        BigDecimal paidAmount = loan.getPaidAmount() != null ? loan.getPaidAmount() : BigDecimal.ZERO;
        List<LoanPayment> existingPayments = loanPaymentRepository.findByLoanId(loanId);
        boolean hasPayments = paidAmount.compareTo(BigDecimal.ZERO) > 0 || !existingPayments.isEmpty();

        if (dto.getAmount() != null && dto.getAmount().compareTo(paidAmount) < 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Loan amount cannot be less than already paid amount");
        }

        if (!hasPayments && dto.getType() != null && !dto.getType().trim().isEmpty()) {
            loan.setType(dto.getType().trim());
        }
        if (dto.getPersonName() != null) {
            loan.setPersonName(dto.getPersonName().trim());
        }
        if (dto.getAmount() != null) {
            loan.setAmount(dto.getAmount());
        }
        loan.setNote(dto.getNote());
        if (dto.getLoanDate() != null) {
            loan.setLoanDate(dto.getLoanDate());
        }
        if (dto.getDueDate() != null) {
            loan.setDueDate(dto.getDueDate());
        }

        Loan savedLoan = loanRepository.save(loan);

        String loanNote = savedLoan.getPersonName();
        if (savedLoan.getNote() != null && !savedLoan.getNote().trim().isEmpty() && !"null".equalsIgnoreCase(savedLoan.getNote().trim())) {
            loanNote += " (" + savedLoan.getNote().trim() + ")";
        }

        Set<UUID> paymentTxnIds = existingPayments.stream()
                .map(LoanPayment::getTransaction)
                .filter(Objects::nonNull)
                .map(Transaction::getId)
                .collect(Collectors.toSet());

        List<Transaction> linkedTxns = transactionRepository.findByLinkedLoanId(loanId);
        List<Transaction> initialTxns = new java.util.ArrayList<>();
        List<Transaction> repaymentTxns = new java.util.ArrayList<>();

        for (Transaction txn : linkedTxns) {
            String catId = txn.getCategory() != null ? txn.getCategory().getId() : null;
            boolean isRepaymentTxn = paymentTxnIds.contains(txn.getId())
                    || "loan_repay_income".equals(catId)
                    || "loan_repay_expense".equals(catId);
            if (isRepaymentTxn) {
                txn.setNote("Repayment: " + savedLoan.getPersonName());
                repaymentTxns.add(txn);
            } else {
                initialTxns.add(txn);
            }
        }

        if (!repaymentTxns.isEmpty()) {
            transactionRepository.saveAll(repaymentTxns);
        }

        boolean wantAffectBalance = dto.getAffectBalance() != null
                ? dto.getAffectBalance()
                : !initialTxns.isEmpty();

        if (wantAffectBalance) {
            if (initialTxns.isEmpty()) {
                transactionRepository.save(buildInitialLoanTransaction(userId, savedLoan));
            } else {
                for (Transaction txn : initialTxns) {
                    txn.setAmount(savedLoan.getAmount());
                    txn.setTxnDate(savedLoan.getLoanDate());
                    txn.setNote(loanNote);
                    if ("lent".equals(savedLoan.getType())) {
                        txn.setType("expense");
                        txn.setCategory(categoryRepository.findById("loan_given").orElseThrow());
                    } else if ("borrowed".equals(savedLoan.getType())) {
                        txn.setType("income");
                        txn.setCategory(categoryRepository.findById("loan_taken").orElseThrow());
                    }
                }
                transactionRepository.saveAll(initialTxns);
            }
        } else if (!initialTxns.isEmpty()) {
            transactionRepository.deleteAll(initialTxns);
        }

        monthlyCarryoverService.syncMonthlyCarryover(userId);
        return mapToDto(savedLoan, wantAffectBalance);
    }

    @Transactional
    public void recordPayment(UUID loanId, UUID userId, BigDecimal amount, LocalDate paymentDate) {
        recordPayment(loanId, userId, amount, paymentDate, true);
    }

    @Transactional
    public void recordPayment(UUID loanId, UUID userId, BigDecimal amount, LocalDate paymentDate, boolean affectBalance) {
        Loan loan = loanRepository.findById(loanId).orElseThrow(() -> new RuntimeException("Loan not found"));
        if (!loan.getUserId().equals(userId)) {
            throw new RuntimeException("Unauthorized");
        }

        BigDecimal remainingDue = loan.getAmount().subtract(loan.getPaidAmount());
        if (amount.compareTo(remainingDue) > 0) {
            amount = remainingDue; // Cap at max due amount
        }

        if (amount.compareTo(BigDecimal.ZERO) <= 0) return;

        loan.setPaidAmount(loan.getPaidAmount().add(amount));
        loanRepository.save(loan);

        Transaction savedTxn = null;
        if (affectBalance) {
            // Atomic Transaction Rule: Create linked payment transaction
            Transaction txn = new Transaction();
            txn.setUserId(userId);
            txn.setAmount(amount);
            txn.setTxnDate(paymentDate);
            txn.setNote("Repayment: " + loan.getPersonName());
            txn.setLinkedLoan(loan);

            if ("lent".equals(loan.getType())) {
                txn.setType("income");
                txn.setCategory(categoryRepository.findById("loan_repay_income").orElseThrow());
            } else if ("borrowed".equals(loan.getType())) {
                txn.setType("expense");
                txn.setCategory(categoryRepository.findById("loan_repay_expense").orElseThrow());
            }

            savedTxn = transactionRepository.save(txn);
        }

        LoanPayment payment = new LoanPayment();
        payment.setLoan(loan);
        payment.setTransaction(savedTxn);
        payment.setAmount(amount);
        payment.setPaymentDate(paymentDate);
        loanPaymentRepository.save(payment);

        if (affectBalance) {
            monthlyCarryoverService.syncMonthlyCarryover(userId);
        }
    }

    private LoanDto mapToDto(Loan loan, boolean affectBalance) {
        LoanDto dto = new LoanDto();
        dto.setId(loan.getId());
        dto.setType(loan.getType());
        dto.setPersonName(loan.getPersonName());
        dto.setAmount(loan.getAmount());
        dto.setPaidAmount(loan.getPaidAmount());
        dto.setNote(loan.getNote());
        dto.setLoanDate(loan.getLoanDate());
        dto.setDueDate(loan.getDueDate());
        dto.setAffectBalance(affectBalance);
        return dto;
    }
}
