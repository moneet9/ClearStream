package com.clearstream.booking;
import jakarta.persistence.*;
@Entity @Table(name="positions") public class Position {@EmbeddedId private PositionId id;@Column(name="net_qty",nullable=false)private long netQty;protected Position(){}public Position(PositionId i,long q){id=i;netQty=q;}public PositionId getId(){return id;}public long getNetQty(){return netQty;}public void apply(long q){netQty+=q;}}
