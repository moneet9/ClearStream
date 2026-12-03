package com.clearstream.booking;
import org.springframework.data.jpa.repository.JpaRepository;import java.util.List;
public interface AuditLogRepository extends JpaRepository<AuditLog,Long>{List<AuditLog> findByEventIdOrderByDecidedAtAscIdAsc(String id);}
