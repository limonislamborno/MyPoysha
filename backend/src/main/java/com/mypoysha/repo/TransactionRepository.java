package com.mypoysha.repo;

import com.mypoysha.entity.Transaction;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;
import java.util.List;

@Repository
public interface TransactionRepository extends JpaRepository<Transaction, UUID> {
    @EntityGraph(attributePaths = {"category"})
    List<Transaction> findByUserId(UUID userId);
    List<Transaction> findByLinkedLoanId(UUID linkedLoanId);
    long countByUserId(UUID userId);
}

