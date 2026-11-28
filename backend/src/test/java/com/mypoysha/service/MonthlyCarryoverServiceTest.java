package com.mypoysha.service;

import com.mypoysha.entity.Category;
import com.mypoysha.entity.Transaction;
import com.mypoysha.repo.CategoryRepository;
import com.mypoysha.repo.TransactionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class MonthlyCarryoverServiceTest {

    private TransactionRepository transactionRepository;
    private CategoryRepository categoryRepository;
    private MonthlyCarryoverService service;

    private UUID userId;
    private Category incomeCat;
    private Category expenseCat;

    @BeforeEach
    void setUp() {
        transactionRepository = mock(TransactionRepository.class);
        categoryRepository = mock(CategoryRepository.class);
        service = new MonthlyCarryoverService(transactionRepository, categoryRepository);

        userId = UUID.randomUUID();
        incomeCat = new Category("prev_month_income", "income", "গত মাসের ব্যালেন্স", "Previous Month Balance", "History", "#2FBF9F", true);
        expenseCat = new Category("prev_month_expense", "expense", "গত মাসের ঘাটতি", "Previous Month Deficit", "History", "#FF6F61", true);

        when(categoryRepository.findById("prev_month_income")).thenReturn(Optional.of(incomeCat));
        when(categoryRepository.findById("prev_month_expense")).thenReturn(Optional.of(expenseCat));
    }

    @Test
    void testPositiveBalanceCarriedOverAsIncomeInNewMonth() {
        YearMonth lastMonth = YearMonth.now().minusMonths(1);
        Category salaryCat = new Category("salary", "income", "বেতন", "Salary", "Briefcase", "#2FBF9F", false);
        Category rentCat = new Category("rent", "expense", "বাসাভাড়া", "Rent", "HomeIcon", "#D89A4E", false);

        Transaction t1 = new Transaction();
        t1.setId(UUID.randomUUID());
        t1.setUserId(userId);
        t1.setType("income");
        t1.setCategory(salaryCat);
        t1.setAmount(new BigDecimal("50000"));
        t1.setTxnDate(lastMonth.atDay(5));

        Transaction t2 = new Transaction();
        t2.setId(UUID.randomUUID());
        t2.setUserId(userId);
        t2.setType("expense");
        t2.setCategory(rentCat);
        t2.setAmount(new BigDecimal("30000"));
        t2.setTxnDate(lastMonth.atDay(10));

        when(transactionRepository.findByUserId(userId)).thenReturn(new ArrayList<>(List.of(t1, t2)));

        service.syncMonthlyCarryover(userId);

        ArgumentCaptor<Transaction> captor = ArgumentCaptor.forClass(Transaction.class);
        verify(transactionRepository).save(captor.capture());

        Transaction saved = captor.getValue();
        assertEquals("income", saved.getType());
        assertEquals("prev_month_income", saved.getCategory().getId());
        assertEquals(new BigDecimal("20000"), saved.getAmount());
        assertEquals(YearMonth.now().atDay(1), saved.getTxnDate());
        assertEquals("পূর্ববর্তী মাসের ব্যালেন্স", saved.getNote());
    }

    @Test
    void testNegativeBalanceReversedAndCarriedOverAsExpenseInNewMonth() {
        YearMonth lastMonth = YearMonth.now().minusMonths(1);
        Category salaryCat = new Category("salary", "income", "বেতন", "Salary", "Briefcase", "#2FBF9F", false);
        Category rentCat = new Category("rent", "expense", "বাসাভাড়া", "Rent", "HomeIcon", "#D89A4E", false);

        Transaction t1 = new Transaction();
        t1.setId(UUID.randomUUID());
        t1.setUserId(userId);
        t1.setType("income");
        t1.setCategory(salaryCat);
        t1.setAmount(new BigDecimal("20000"));
        t1.setTxnDate(lastMonth.atDay(5));

        Transaction t2 = new Transaction();
        t2.setId(UUID.randomUUID());
        t2.setUserId(userId);
        t2.setType("expense");
        t2.setCategory(rentCat);
        t2.setAmount(new BigDecimal("35000"));
        t2.setTxnDate(lastMonth.atDay(10));

        when(transactionRepository.findByUserId(userId)).thenReturn(new ArrayList<>(List.of(t1, t2)));

        service.syncMonthlyCarryover(userId);

        ArgumentCaptor<Transaction> captor = ArgumentCaptor.forClass(Transaction.class);
        verify(transactionRepository).save(captor.capture());

        Transaction saved = captor.getValue();
        assertEquals("expense", saved.getType());
        assertEquals("prev_month_expense", saved.getCategory().getId());
        assertEquals(new BigDecimal("15000"), saved.getAmount()); // Deficit 15000 as positive expense
        assertEquals(YearMonth.now().atDay(1), saved.getTxnDate());
        assertEquals("পূর্ববর্তী মাসের ঘাটতি", saved.getNote());
    }

    @Test
    void testZeroBalanceDeletesExistingCarryover() {
        YearMonth lastMonth = YearMonth.now().minusMonths(1);
        Category salaryCat = new Category("salary", "income", "বেতন", "Salary", "Briefcase", "#2FBF9F", false);
        Category rentCat = new Category("rent", "expense", "বাসাভাড়া", "Rent", "HomeIcon", "#D89A4E", false);

        Transaction t1 = new Transaction();
        t1.setId(UUID.randomUUID());
        t1.setUserId(userId);
        t1.setType("income");
        t1.setCategory(salaryCat);
        t1.setAmount(new BigDecimal("30000"));
        t1.setTxnDate(lastMonth.atDay(5));

        Transaction t2 = new Transaction();
        t2.setId(UUID.randomUUID());
        t2.setUserId(userId);
        t2.setType("expense");
        t2.setCategory(rentCat);
        t2.setAmount(new BigDecimal("30000"));
        t2.setTxnDate(lastMonth.atDay(10));

        Transaction existingCarryover = new Transaction();
        existingCarryover.setId(UUID.randomUUID());
        existingCarryover.setUserId(userId);
        existingCarryover.setType("income");
        existingCarryover.setCategory(incomeCat);
        existingCarryover.setAmount(new BigDecimal("5000"));
        existingCarryover.setTxnDate(YearMonth.now().atDay(1));

        when(transactionRepository.findByUserId(userId)).thenReturn(new ArrayList<>(List.of(t1, t2, existingCarryover)));

        service.syncMonthlyCarryover(userId);

        verify(transactionRepository).deleteAll(any());
        verify(transactionRepository, never()).save(any());
    }
}
