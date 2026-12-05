package com.mypoysha.service;

import com.mypoysha.entity.Loan;
import com.mypoysha.entity.LoanPayment;
import com.mypoysha.entity.Transaction;
import com.mypoysha.repo.LoanPaymentRepository;
import com.mypoysha.repo.LoanRepository;
import com.mypoysha.repo.TransactionRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.YearMonth;
import java.util.*;
import java.util.stream.Collectors;

@Service
@Transactional
public class ReportService {

    private final TransactionRepository transactionRepository;
    private final LoanRepository loanRepository;
    private final LoanPaymentRepository loanPaymentRepository;
    private final MonthlyCarryoverService monthlyCarryoverService;

    public ReportService(TransactionRepository transactionRepository,
                         LoanRepository loanRepository,
                         LoanPaymentRepository loanPaymentRepository,
                         MonthlyCarryoverService monthlyCarryoverService) {
        this.transactionRepository = transactionRepository;
        this.loanRepository = loanRepository;
        this.loanPaymentRepository = loanPaymentRepository;
        this.monthlyCarryoverService = monthlyCarryoverService;
    }

    public List<Map<String, Object>> getMonthlyTrend(UUID userId, int months) {
        monthlyCarryoverService.ensureCarryoverSynced(userId);
        List<Transaction> txns = transactionRepository.findByUserId(userId);
        
        Map<YearMonth, Map<String, BigDecimal>> trendMap = new TreeMap<>();
        YearMonth currentMonth = YearMonth.now(MonthlyCarryoverService.BD_ZONE);
        
        for (int i = 0; i < months; i++) {
            YearMonth ym = currentMonth.minusMonths(i);
            Map<String, BigDecimal> data = new HashMap<>();
            data.put("income", BigDecimal.ZERO);
            data.put("expense", BigDecimal.ZERO);
            trendMap.put(ym, data);
        }

        for (Transaction t : txns) {
            if (t.getTxnDate() == null) continue;
            YearMonth ym = YearMonth.from(t.getTxnDate());
            if (trendMap.containsKey(ym)) {
                Map<String, BigDecimal> data = trendMap.get(ym);
                if ("income".equals(t.getType())) {
                    data.put("income", data.get("income").add(t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO));
                } else if ("expense".equals(t.getType())) {
                    data.put("expense", data.get("expense").add(t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO));
                }
            }
        }

        List<Map<String, Object>> result = new ArrayList<>();
        for (Map.Entry<YearMonth, Map<String, BigDecimal>> entry : trendMap.entrySet()) {
            Map<String, Object> item = new HashMap<>();
            item.put("id", entry.getKey().toString()); // "2026-08"
            item.put("month", entry.getKey().toString());
            item.put("income", entry.getValue().get("income"));
            item.put("expense", entry.getValue().get("expense"));
            result.add(item);
        }

        return result;
    }

    public List<Map<String, Object>> getCategoryBreakdown(UUID userId, String monthStr) {
        return getCategoryBreakdown(userId, monthStr, "expense");
    }

    public List<Map<String, Object>> getCategoryBreakdown(UUID userId, String monthStr, String type) {
        monthlyCarryoverService.ensureCarryoverSynced(userId);
        YearMonth targetMonth = YearMonth.parse(monthStr);
        String filterType = (type != null && type.equalsIgnoreCase("income")) ? "income" : "expense";
        List<Transaction> txns = transactionRepository.findByUserId(userId).stream()
                .filter(t -> t.getTxnDate() != null && YearMonth.from(t.getTxnDate()).equals(targetMonth))
                .filter(t -> filterType.equals(t.getType()))
                .filter(t -> !monthlyCarryoverService.isCarryoverTransaction(t))
                .collect(Collectors.toList());

        Map<String, BigDecimal> categoryMap = new HashMap<>();
        for (Transaction t : txns) {
            String catId = (t.getCategory() != null && t.getCategory().getId() != null) ? t.getCategory().getId() : "other";
            BigDecimal amt = t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO;
            categoryMap.put(catId, categoryMap.getOrDefault(catId, BigDecimal.ZERO).add(amt));
        }

        List<Map<String, Object>> result = new ArrayList<>();
        for (Map.Entry<String, BigDecimal> entry : categoryMap.entrySet()) {
            Map<String, Object> item = new HashMap<>();
            item.put("id", entry.getKey());
            item.put("value", entry.getValue());
            result.add(item);
        }

        result.sort((a, b) -> ((BigDecimal) b.get("value")).compareTo((BigDecimal) a.get("value")));
        return result;
    }

    public Map<String, Object> getMonthlyStatement(UUID userId, String monthStr) {
        monthlyCarryoverService.ensureCarryoverSynced(userId);
        YearMonth targetMonth = YearMonth.parse(monthStr);

        List<Transaction> allTxns = transactionRepository.findByUserId(userId);
        List<Transaction> monthTxns = allTxns.stream()
                .filter(t -> t.getTxnDate() != null && YearMonth.from(t.getTxnDate()).equals(targetMonth))
                .sorted(Comparator.comparing(Transaction::getTxnDate, Comparator.nullsLast(Comparator.reverseOrder())))
                .collect(Collectors.toList());

        BigDecimal totalIncome = monthTxns.stream()
                .filter(t -> "income".equals(t.getType()))
                .map(Transaction::getAmount)
                .filter(Objects::nonNull)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        BigDecimal totalExpense = monthTxns.stream()
                .filter(t -> "expense".equals(t.getType()))
                .map(Transaction::getAmount)
                .filter(Objects::nonNull)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        BigDecimal netBalance = totalIncome.subtract(totalExpense);

        BigDecimal openingBalance = BigDecimal.ZERO;
        for (Transaction t : monthTxns) {
            if (monthlyCarryoverService.isCarryoverTransaction(t)) {
                if ("income".equals(t.getType()) && t.getAmount() != null) {
                    openingBalance = t.getAmount();
                } else if ("expense".equals(t.getType()) && t.getAmount() != null) {
                    openingBalance = t.getAmount().negate();
                }
                break;
            }
        }

        // Income category breakdown
        Map<String, BigDecimal> incomeBreakdown = new HashMap<>();
        for (Transaction t : monthTxns) {
            if ("income".equals(t.getType())) {
                String catId = (t.getCategory() != null && t.getCategory().getId() != null) ? t.getCategory().getId() : "other";
                BigDecimal amt = t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO;
                incomeBreakdown.put(catId, incomeBreakdown.getOrDefault(catId, BigDecimal.ZERO).add(amt));
            }
        }

        List<Map<String, Object>> incomeCatList = new ArrayList<>();
        for (Map.Entry<String, BigDecimal> entry : incomeBreakdown.entrySet()) {
            Map<String, Object> item = new HashMap<>();
            item.put("category", entry.getKey());
            item.put("amount", entry.getValue());
            incomeCatList.add(item);
        }
        incomeCatList.sort((a, b) -> ((BigDecimal) b.get("amount")).compareTo((BigDecimal) a.get("amount")));

        // Expense category breakdown
        Map<String, BigDecimal> expenseBreakdown = new HashMap<>();
        for (Transaction t : monthTxns) {
            if ("expense".equals(t.getType()) && !monthlyCarryoverService.isCarryoverTransaction(t)) {
                String catId = (t.getCategory() != null && t.getCategory().getId() != null) ? t.getCategory().getId() : "other";
                BigDecimal amt = t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO;
                expenseBreakdown.put(catId, expenseBreakdown.getOrDefault(catId, BigDecimal.ZERO).add(amt));
            }
        }

        List<Map<String, Object>> expenseCatList = new ArrayList<>();
        for (Map.Entry<String, BigDecimal> entry : expenseBreakdown.entrySet()) {
            Map<String, Object> item = new HashMap<>();
            item.put("category", entry.getKey());
            item.put("amount", entry.getValue());
            expenseCatList.add(item);
        }
        expenseCatList.sort((a, b) -> ((BigDecimal) b.get("amount")).compareTo((BigDecimal) a.get("amount")));

        // Transaction list
        List<Map<String, Object>> txnList = monthTxns.stream().map(t -> {
            Map<String, Object> map = new HashMap<>();
            map.put("id", t.getId());
            map.put("type", t.getType());
            map.put("category", t.getCategory() != null ? t.getCategory().getId() : "other");
            map.put("categoryNameBn", t.getCategory() != null ? t.getCategory().getLabelBn() : "অন্যান্য");
            map.put("categoryNameEn", t.getCategory() != null ? t.getCategory().getLabelEn() : "Other");
            map.put("amount", t.getAmount());
            map.put("note", t.getNote());
            map.put("date", t.getTxnDate() != null ? t.getTxnDate().toString() : "");
            return map;
        }).collect(Collectors.toList());

        // Outside Main Balance Loans & Repayments for targetMonth
        Set<UUID> loansWithBalanceTxn = allTxns.stream()
                .filter(t -> t.getLinkedLoan() != null)
                .filter(t -> {
                    String catId = t.getCategory() != null ? t.getCategory().getId() : null;
                    return "loan_given".equals(catId) || "loan_taken".equals(catId);
                })
                .map(t -> t.getLinkedLoan().getId())
                .collect(Collectors.toSet());

        List<Map<String, Object>> outsideBalanceLoans = new ArrayList<>();
        List<Loan> userLoans = loanRepository.findByUserId(userId);
        List<UUID> loanIds = userLoans.stream().map(Loan::getId).collect(Collectors.toList());
        Map<UUID, List<LoanPayment>> paymentsByLoanId = loanIds.isEmpty()
                ? Collections.emptyMap()
                : loanPaymentRepository.findByLoanIdIn(loanIds).stream()
                        .filter(p -> p.getLoan() != null)
                        .collect(Collectors.groupingBy(p -> p.getLoan().getId()));

        for (Loan loan : userLoans) {
            BigDecimal loanAmt = loan.getAmount() != null ? loan.getAmount() : BigDecimal.ZERO;
            BigDecimal paidAmt = loan.getPaidAmount() != null ? loan.getPaidAmount() : BigDecimal.ZERO;
            BigDecimal dueAmt = loanAmt.subtract(paidAmt).max(BigDecimal.ZERO);

            if (!loansWithBalanceTxn.contains(loan.getId())
                    && loan.getLoanDate() != null
                    && YearMonth.from(loan.getLoanDate()).equals(targetMonth)) {
                Map<String, Object> item = new HashMap<>();
                item.put("date", loan.getLoanDate().toString());
                item.put("kind", "lent".equals(loan.getType()) ? "loan_given" : "loan_taken");
                item.put("personName", loan.getPersonName() != null ? loan.getPersonName() : "");
                String cleanNote = (loan.getNote() != null && !"null".equalsIgnoreCase(loan.getNote().trim()))
                        ? loan.getNote().trim() : "";
                item.put("note", cleanNote);
                item.put("amount", loanAmt);
                item.put("paidAmount", paidAmt);
                item.put("dueAmount", dueAmt);
                outsideBalanceLoans.add(item);
            }

            List<LoanPayment> payments = paymentsByLoanId.getOrDefault(loan.getId(), Collections.emptyList());
            for (LoanPayment p : payments) {
                if (p.getTransaction() == null
                        && p.getPaymentDate() != null
                        && YearMonth.from(p.getPaymentDate()).equals(targetMonth)) {
                    Map<String, Object> item = new HashMap<>();
                    item.put("date", p.getPaymentDate().toString());
                    item.put("kind", "lent".equals(loan.getType()) ? "loan_repay_income" : "loan_repay_expense");
                    item.put("personName", loan.getPersonName() != null ? loan.getPersonName() : "");
                    item.put("note", "Repayment");
                    item.put("amount", p.getAmount() != null ? p.getAmount() : BigDecimal.ZERO);
                    item.put("paidAmount", paidAmt);
                    item.put("dueAmount", dueAmt);
                    outsideBalanceLoans.add(item);
                }
            }
        }
        outsideBalanceLoans.sort((a, b) -> String.valueOf(b.get("date")).compareTo(String.valueOf(a.get("date"))));

        Map<String, Object> statement = new HashMap<>();
        statement.put("month", targetMonth.toString());
        statement.put("openingBalance", openingBalance);
        statement.put("totalIncome", totalIncome);
        statement.put("totalExpense", totalExpense);
        statement.put("netBalance", netBalance);
        statement.put("incomeCategories", incomeCatList);
        statement.put("expenseCategories", expenseCatList);
        statement.put("transactions", txnList);
        statement.put("outsideBalanceLoans", outsideBalanceLoans);

        return statement;
    }
}
