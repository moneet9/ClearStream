package com.clearstream.booking;
import org.springframework.data.jpa.repository.JpaRepository;import java.util.List;
public interface ProcessedEventRepository extends JpaRepository<ProcessedEvent,String>{List<ProcessedEvent> findByDecision(String decision);}
