import type { AuditResponse, CrashResponse, DlqItem, Position, ReconResponse, SimulatorConfig, StatsResponse, StreamPoint, TradeEvent, WindowResponse } from '../types/api';
const mock = import.meta.env.VITE_USE_MOCK === 'true';
const base = import.meta.env.VITE_API_BASE_URL ?? '';
const delay = (ms=250) => new Promise(resolve => setTimeout(resolve, ms));
async function request<T>(path:string, init?:RequestInit):Promise<T> {
  if (mock) { await delay(); return mockRequest<T>(path, init); }
  const response = await fetch(`${base}/api/v1${path}`, { headers:{'Content-Type':'application/json', ...init?.headers}, ...init });
  if (!response.ok) { const body = await response.json().catch(()=>({message:response.statusText})); throw {message:body.message ?? response.statusText,status:response.status}; }
  return response.json() as Promise<T>;
}
const now = Date.now(); const isoAgo=(ms:number)=>new Date(now-ms).toISOString();
const symbols=['AAPL','MSFT','NVDA','AMZN','GOOGL','TSLA'];
function mockRequest<T>(path:string, init?:RequestInit):T {
  if(path==='/stats') return {eventsPerSecond:2847,duplicatePct:2.41,throttledPct:0.18,consumerLag:12,p99LatencyMs:38,bloomFpr:0.0042,status:'HEALTHY',accepted:9420,duplicate:241,throttled:18,conflict:7,late:13,timestamp:new Date().toISOString()} as T;
  if(path==='/stream/stats') return Array.from({length:30},(_,i)=>({time:new Date(now-(29-i)*10000).toISOString(),throughput:2600+Math.round(Math.sin(i/3)*330+Math.random()*140),latency:30+Math.round(Math.random()*18)})) as T;
  if(path==='/positions') return Array.from({length:28},(_,i)=>({accountId:`ACCT-${1001+i%8}`,symbol:symbols[i%symbols.length],netQty:Math.round((Math.random()-.35)*800)})) as T;
  if(path.startsWith('/windows')) return {points:Array.from({length:24},(_,i)=>({time:new Date(now-(23-i)*10000).toISOString(),vwap:188+Math.sin(i/4)*3+Math.random(),volume:180+Math.random()*420})),windows:Array.from({length:8},(_,i)=>({start:isoAgo((7-i)*10000),end:isoAgo((6-i)*10000),count:120+Math.round(Math.random()*200),volume:12000+Math.round(Math.random()*20000),vwap:188+Math.random()*6,p99Size:90+Math.round(Math.random()*40)}))} as T;
  if(path.startsWith('/audit/')) return {eventId:path.split('/').pop(),timeline:['received','fingerprint','dedup verdict','rate-limit result','booked','offset committed'].map((step,i)=>({step,status:'complete',timestamp:isoAgo((5-i)*19),detail:['Order received from trade-events topic','SHA-256 fingerprint: 4f1a…c903','Dedup verdict: NEW','Account rate limit: allowed','Position update committed to database','Kafka offset 184,208 committed'][i]}))} as T;
  if(path==='/dlq') return Array.from({length:5},(_,i)=>({eventId:`evt-conflict-${100+i}`,accountId:`ACCT-${1002+i}`,symbol:symbols[i],receivedAt:isoAgo(i*60000),originalPayload:{qty:100,price:188.25,side:'B'},conflictingPayload:{qty:100+i*10,price:188.25,side:'B'}})) as T;
  if(path==='/recon' || path==='/recon/run') return {lastRun:new Date().toISOString(),breaks:[]} as T;
  if(path==='/sim/crash') return {status:'RECOVERED',outputMatches:true,cleanDigest:'sha256:9f45a8e1…c902',recoveredDigest:'sha256:9f45a8e1…c902',replayOffset:184208} as T;
  if(path.startsWith('/sim/')) return {ok:true} as T;
  if(init?.method==='POST') return {ok:true} as T;
  return {} as T;
}
export const api={stats:()=>request<StatsResponse>('/stats'),history:()=>request<StreamPoint[]>('/stream/stats'),positions:()=>request<Position[]>('/positions'),windows:(symbol:string,kind:string)=>request<WindowResponse>(`/windows?symbol=${encodeURIComponent(symbol)}&kind=${kind}`),audit:(id:string)=>request<AuditResponse>(`/audit/${encodeURIComponent(id)}`),dlq:()=>request<DlqItem[]>('/dlq'),recon:()=>request<ReconResponse>('/recon'),runRecon:()=>request<ReconResponse>('/recon/run',{method:'POST'}),simulator:(action:'start'|'stop'|'config',config?:SimulatorConfig)=>request<{ok:boolean}>(`/sim/${action}`,{method:'POST',body:config?JSON.stringify(config):undefined}),crash:()=>request<CrashResponse>('/sim/crash',{method:'POST'})};
export function connectStats(onEvent:(data:StatsResponse)=>void,onState:(connected:boolean)=>void):()=>void {
 if(mock){onState(true);const tick=()=>{const s=mockRequest<StatsResponse>('/stats');s.eventsPerSecond+=Math.round((Math.random()-.5)*180);s.consumerLag=Math.max(0,s.consumerLag+Math.round((Math.random()-.5)*8));s.timestamp=new Date().toISOString();onEvent(s)};const id=window.setInterval(tick,1100);return()=>{clearInterval(id);onState(false)}}
 const source=new EventSource(`${base}/api/v1/stream/stats`);source.onopen=()=>onState(true);source.onerror=()=>onState(false);source.onmessage=(event)=>{try{onEvent(JSON.parse(event.data) as StatsResponse)}catch{}};return()=>{source.close();onState(false)};
}
