export type Decision = 'ACCEPTED' | 'DUPLICATE' | 'THROTTLED' | 'CONFLICT' | 'LATE';
export interface StatsResponse { eventsPerSecond:number; duplicatePct:number; throttledPct:number; consumerLag:number; p99LatencyMs:number; bloomFpr:number; status:'HEALTHY'|'RECOVERING'|'DEGRADED'; accepted:number; duplicate:number; throttled:number; conflict:number; late:number; timestamp:string }
export interface StreamPoint { time:string; throughput:number; latency:number }
export interface TradeEvent { eventId:string; accountId:string; symbol:string; decision:Decision; qty:number; price:number; timestamp:string; reason:string }
export interface DecisionEventResponse { eventId:string; accountId:string; symbol:string; decision:Decision; qty:number; price:number; timestamp:string; reason:string }
export interface Position { accountId:string; symbol:string; netQty:number }
export interface WindowRow { start:string; end:string; count:number; volume:number; vwap:number; p99Size:number }
export interface WindowResponse { points:{time:string;vwap:number;volume:number}[]; windows:WindowRow[] }
export interface TimelineItem { step:string; status:'complete'|'pending'|'error'; timestamp:string; detail:string }
export interface AuditResponse { eventId:string; timeline:TimelineItem[] }
export interface DlqItem { eventId:string; accountId:string; symbol:string; receivedAt:string; originalPayload:Record<string,unknown>; conflictingPayload:Record<string,unknown> }
export interface ReconBreak { accountId:string; symbol:string; expected:number; actual:number; difference:number }
export interface ReconResponse { lastRun:string; breaks:ReconBreak[] }
export interface SimulatorConfig { duplicatePct:number; jitterMs:number; burstSize:number; eventsPerSec:number; capacity:number; refillPerSec:number }
export interface SimulatorResponse { running?:boolean; config?:SimulatorConfig }
export interface SimulatorStatusResponse { running:boolean; config:SimulatorConfig }
export interface CrashResponse { status:'RECOVERED'; outputMatches:boolean; cleanDigest:string; recoveredDigest:string; replayOffset:number }
export interface CrashScheduleResponse { status:'CRASH_SCHEDULED' }
export interface ApiError { message:string; status:number }
