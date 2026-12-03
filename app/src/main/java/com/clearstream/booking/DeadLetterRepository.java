package com.clearstream.booking;
import org.springframework.data.jpa.repository.JpaRepository;import java.util.List;
public interface DeadLetterRepository extends JpaRepository<DeadLetter,String>{List<DeadLetter> findTop100ByOrderByReceivedAtDesc();}
