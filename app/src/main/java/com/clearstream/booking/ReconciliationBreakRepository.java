package com.clearstream.booking;
import org.springframework.data.jpa.repository.JpaRepository;import java.time.Instant;import java.util.List;
public interface ReconciliationBreakRepository extends JpaRepository<ReconciliationBreak,Long>{List<ReconciliationBreak> findByRunAt(Instant at);}
