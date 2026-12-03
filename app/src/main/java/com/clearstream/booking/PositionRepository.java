package com.clearstream.booking;
import org.springframework.data.jpa.repository.JpaRepository;import java.util.List;
public interface PositionRepository extends JpaRepository<Position,PositionId>{List<Position> findByIdAccountId(String accountId);}
