package com.mypoysha.service;

import com.mypoysha.entity.Category;
import com.mypoysha.entity.Transaction;
import com.mypoysha.repo.CategoryRepository;
import com.mypoysha.repo.TransactionRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneId;
import java.util.*;
import java.util.stream.Collectors;

@Service
@Transactional
public class MonthlyCarryoverService {

    public static final ZoneId BD_ZONE = ZoneId.of("Asia/Dhaka");
    public static final String CATEGORY_PREV_MONTH_INCOME = "prev_month_income";
    public static final String CATEGORY_PREV_MONTH_EXPENSE = "prev_month_expense";

    private final TransactionRepository transactionRepository;
    private final CategoryRepository categoryRepository;

    public MonthlyCarryoverService(TransactionRepository transactionRepository, CategoryRepository categoryRepository) {
        this.transactionRepository = transactionRepository;
        this.categoryRepository = categoryRepository;
    }

    public synchronized void syncMonthlyCarryover(UUID userId) {
        List<Transaction> allTxns = transactionRepository.findByUserId(userId);
        if (allTxns == null || allTxns.isEmpty()) {
            return;
        }

        // Separate automated carryovers from normal transactions
        List<Transaction> carryoverTxns = allTxns.stream()
                .filter(this::isCarryoverTransaction)
                .collect(Collectors.toList());

        List<Transaction> normalTxns = allTxns.stream()
                .filter(t -> !this.isCarryoverTransaction(t))
                .collect(Collectors.toList());

        if (normalTxns.isEmpty()) {
            if (!carryoverTxns.isEmpty()) {
                transactionRepository.deleteAll(carryoverTxns);
            }
            return;
        }

        LocalDate minDate = normalTxns.stream()
                .map(Transaction::getTxnDate)
                .filter(Objects::nonNull)
                .min(LocalDate::compareTo)
                .orElse(LocalDate.now(BD_ZONE));

        YearMonth startMonth = YearMonth.from(minDate);
        YearMonth currentMonth = YearMonth.now(BD_ZONE);

        Map<YearMonth, List<Transaction>> carryoversByMonth = carryoverTxns.stream()
                .collect(Collectors.groupingBy(t -> YearMonth.from(t.getTxnDate())));

        Map<YearMonth, List<Transaction>> normalByMonth = normalTxns.stream()
                .collect(Collectors.groupingBy(t -> YearMonth.from(t.getTxnDate())));

        Category incomeCat = getOrCreateCategory(
                CATEGORY_PREV_MONTH_INCOME, "income", "গত মাসের ব্যালেন্স", "Previous Month Balance", "History", "#2FBF9F"
        );
        Category expenseCat = getOrCreateCategory(
                CATEGORY_PREV_MONTH_EXPENSE, "expense", "গত মাসের ঘাটতি", "Previous Month Deficit", "History", "#FF6F61"
        );

        BigDecimal runningBalance = BigDecimal.ZERO;
        YearMonth ym = startMonth;

        while (!ym.isAfter(currentMonth)) {
            if (ym.isAfter(startMonth)) {
                List<Transaction> existingCarryovers = carryoversByMonth.getOrDefault(ym, Collections.emptyList());

                if (runningBalance.compareTo(BigDecimal.ZERO) > 0) {
                    updateOrCreateCarryover(userId, ym, "income", incomeCat, runningBalance, "পূর্ববর্তী মাসের ব্যালেন্স", existingCarryovers);
                } else if (runningBalance.compareTo(BigDecimal.ZERO) < 0) {
                    BigDecimal deficit = runningBalance.abs();
                    updateOrCreateCarryover(userId, ym, "expense", expenseCat, deficit, "পূর্ববর্তী মাসের ঘাটতি", existingCarryovers);
                } else {
                    if (!existingCarryovers.isEmpty()) {
                        transactionRepository.deleteAll(existingCarryovers);
                    }
                }
            }

            List<Transaction> monthNormals = normalByMonth.getOrDefault(ym, Collections.emptyList());
            BigDecimal monthIncome = monthNormals.stream()
                    .filter(t -> "income".equals(t.getType()))
                    .map(Transaction::getAmount)
                    .filter(Objects::nonNull)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);

            BigDecimal monthExpense = monthNormals.stream()
                    .filter(t -> "expense".equals(t.getType()))
                    .map(Transaction::getAmount)
                    .filter(Objects::nonNull)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);

            runningBalance = runningBalance.add(monthIncome).subtract(monthExpense);

            ym = ym.plusMonths(1);
        }

        // Clean up carryovers outside valid range
        for (Map.Entry<YearMonth, List<Transaction>> entry : carryoversByMonth.entrySet()) {
            YearMonth entryYm = entry.getKey();
            if (entryYm.isAfter(currentMonth) || !entryYm.isAfter(startMonth)) {
                transactionRepository.deleteAll(entry.getValue());
            }
        }
    }

    public boolean isCarryoverTransaction(Transaction t) {
        if (t == null || t.getCategory() == null || t.getCategory().getId() == null) {
            return false;
        }
        String catId = t.getCategory().getId();
        return CATEGORY_PREV_MONTH_INCOME.equals(catId) || CATEGORY_PREV_MONTH_EXPENSE.equals(catId);
    }

    private Category getOrCreateCategory(String id, String type, String nameBn, String nameEn, String icon, String color) {
        return categoryRepository.findById(id).orElseGet(() ->
                categoryRepository.save(new Category(id, type, nameBn, nameEn, icon, color, true))
        );
    }

    private void updateOrCreateCarryover(UUID userId, YearMonth ym, String type, Category category,
                                         BigDecimal amount, String note, List<Transaction> existingList) {
        LocalDate txnDate = ym.atDay(1);
        if (existingList == null || existingList.isEmpty()) {
            Transaction txn = new Transaction();
            txn.setUserId(userId);
            txn.setType(type);
            txn.setCategory(category);
            txn.setAmount(amount);
            txn.setTxnDate(txnDate);
            txn.setNote(note);
            transactionRepository.save(txn);
        } else {
            Transaction primary = existingList.get(0);
            boolean modified = false;

            if (!type.equals(primary.getType())) {
                primary.setType(type);
                modified = true;
            }
            if (primary.getCategory() == null || !category.getId().equals(primary.getCategory().getId())) {
                primary.setCategory(category);
                modified = true;
            }
            if (primary.getAmount() == null || primary.getAmount().compareTo(amount) != 0) {
                primary.setAmount(amount);
                modified = true;
            }
            if (!txnDate.equals(primary.getTxnDate())) {
                primary.setTxnDate(txnDate);
                modified = true;
            }
            if (!Objects.equals(note, primary.getNote())) {
                primary.setNote(note);
                modified = true;
            }

            if (modified) {
                transactionRepository.save(primary);
            }

            if (existingList.size() > 1) {
                transactionRepository.deleteAll(existingList.subList(1, existingList.size()));
            }
        }
    }
}
