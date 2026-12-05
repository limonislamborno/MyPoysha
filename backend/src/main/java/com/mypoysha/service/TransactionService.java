package com.mypoysha.service;

import com.mypoysha.dto.TransactionDto;
import com.mypoysha.entity.Category;
import com.mypoysha.entity.Transaction;
import com.mypoysha.repo.CategoryRepository;
import com.mypoysha.repo.TransactionRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@Transactional
public class TransactionService {

    private final TransactionRepository transactionRepository;
    private final CategoryRepository categoryRepository;
    private final MonthlyCarryoverService monthlyCarryoverService;

    public TransactionService(TransactionRepository transactionRepository,
                              CategoryRepository categoryRepository,
                              MonthlyCarryoverService monthlyCarryoverService) {
        this.transactionRepository = transactionRepository;
        this.categoryRepository = categoryRepository;
        this.monthlyCarryoverService = monthlyCarryoverService;
    }

    public List<TransactionDto> getTransactions(UUID userId) {
        monthlyCarryoverService.ensureCarryoverSynced(userId);
        return transactionRepository.findByUserId(userId).stream()
                .sorted(Comparator.comparing(Transaction::getTxnDate, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(this::mapToDto)
                .collect(Collectors.toList());
    }

    private Category resolveCategory(String categoryId) {
        return categoryRepository.findById(categoryId).orElseGet(() -> {
            Category seeded = switch (categoryId) {
                case "tada" -> new Category("tada", "income", "টিএ/ডিএ", "TA/DA", "Receipt", "#2FBF9F", false);
                case "tuition" -> new Category("tuition", "income", "টিউশন", "Tuition", "BookOpen", "#2FBF9F", false);
                case "family_support" -> new Category("family_support", "expense", "বাড়ি / পরিবার", "Home / Family", "HeartHandshake", "#FB923C", false);
                case "tour" -> new Category("tour", "expense", "ভ্রমণ / বাড়ি যাওয়া", "Tour / Travel", "Compass", "#6366F1", false);
                case "personal" -> new Category("personal", "expense", "টুকিটাকি / ব্যক্তিগত", "Personal / Pocket", "Coins", "#06B6D4", false);
                default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Category not found: " + categoryId);
            };
            return categoryRepository.save(seeded);
        });
    }

    public TransactionDto createTransaction(UUID userId, TransactionDto dto) {
        Transaction txn = new Transaction();
        txn.setUserId(userId);
        txn.setType(dto.getType());
        txn.setCategory(resolveCategory(dto.getCategoryId()));
        txn.setAmount(dto.getAmount());
        txn.setNote(dto.getNote());
        txn.setTxnDate(dto.getTxnDate());

        Transaction saved = transactionRepository.save(txn);
        monthlyCarryoverService.syncMonthlyCarryover(userId);
        return mapToDto(saved);
    }

    public TransactionDto updateTransaction(UUID id, UUID userId, TransactionDto dto) {
        Transaction txn = transactionRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Transaction not found"));
        if (!txn.getUserId().equals(userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Unauthorized");
        }
        if (monthlyCarryoverService.isCarryoverTransaction(txn)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cannot edit automated monthly carryover transaction");
        }
        if (txn.getLinkedLoan() != null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cannot edit loan-linked transaction here. Please edit from the Loans tab.");
        }

        if (dto.getType() != null && !dto.getType().trim().isEmpty()) {
            txn.setType(dto.getType().trim());
        }
        if (dto.getCategoryId() != null && !dto.getCategoryId().trim().isEmpty()) {
            txn.setCategory(resolveCategory(dto.getCategoryId().trim()));
        }
        if (dto.getAmount() != null) {
            txn.setAmount(dto.getAmount());
        }
        txn.setNote(dto.getNote());
        if (dto.getTxnDate() != null) {
            txn.setTxnDate(dto.getTxnDate());
        }

        Transaction saved = transactionRepository.save(txn);
        monthlyCarryoverService.syncMonthlyCarryover(userId);
        return mapToDto(saved);
    }

    public void deleteTransaction(UUID id, UUID userId) {
        Transaction txn = transactionRepository.findById(id).orElseThrow(() -> new RuntimeException("Transaction not found"));
        if (!txn.getUserId().equals(userId)) {
            throw new RuntimeException("Unauthorized");
        }
        if (monthlyCarryoverService.isCarryoverTransaction(txn)) {
            throw new RuntimeException("Cannot delete automated monthly carryover transaction");
        }
        if (txn.getLinkedLoan() != null) {
            throw new RuntimeException("Cannot delete transaction linked to a loan. Please manage payments from the Loans tab.");
        }
        transactionRepository.delete(txn);
        monthlyCarryoverService.syncMonthlyCarryover(userId);
    }

    public TransactionDto mapToDto(Transaction txn) {
        TransactionDto dto = new TransactionDto();
        dto.setId(txn.getId());
        dto.setType(txn.getType());
        dto.setCategoryId(txn.getCategory() != null ? txn.getCategory().getId() : null);
        dto.setAmount(txn.getAmount());
        dto.setNote(txn.getNote());
        dto.setTxnDate(txn.getTxnDate());
        dto.setLinkedLoanId(txn.getLinkedLoan() != null ? txn.getLinkedLoan().getId() : null);
        return dto;
    }
}
