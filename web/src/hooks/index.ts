import { useEffect } from 'react';
import { useQuery,useQueryClient } from '@tanstack/react-query';
import { api,connectDecisions,connectStats } from '../api/client';
import type { DecisionEventResponse,StatsResponse } from '../types/api';
export function useSse(){
 const client=useQueryClient();
 const statsQuery=useQuery({queryKey:['stats'],queryFn:api.stats,retry:1});
 const historyQuery=useQuery({queryKey:['stats-history'],queryFn:api.history,retry:1});
 const decisionsQuery=useQuery({queryKey:['recent-decisions'],queryFn:api.decisions,retry:1});
 const connectionQuery=useQuery({queryKey:['sse-connection'],queryFn:async()=>true,initialData:false,enabled:false});
 useEffect(()=>{
  const closeStats=connectStats((stats:StatsResponse)=>{client.setQueryData(['stats'],stats);client.setQueryData(['stats-history'],(old:{time:string;throughput:number;latency:number}[]|undefined)=>[...(old??[]),{time:stats.timestamp,throughput:stats.eventsPerSecond,latency:stats.p99LatencyMs}].slice(-300))},(connected:boolean)=>client.setQueryData(['sse-connection'],connected));
  const closeDecisions=connectDecisions((event:DecisionEventResponse)=>client.setQueryData(['recent-decisions'],(old:DecisionEventResponse[]|undefined)=>[event,...(old??[])].slice(0,20)));
  return()=>{closeStats();closeDecisions()}
 },[client]);
 return {stats:statsQuery.data??null,statsError:statsQuery.error?.message??null,statsLoading:statsQuery.isLoading,refreshStats:()=>statsQuery.refetch(),history:historyQuery.data??[],decisions:decisionsQuery.data??[],decisionsError:decisionsQuery.error?.message??null,decisionsLoading:decisionsQuery.isLoading,refreshDecisions:()=>decisionsQuery.refetch(),connected:Boolean(connectionQuery.data),setStats:(data:StatsResponse)=>client.setQueryData(['stats'],data)}
}
export function usePolling<T>(queryKey:readonly unknown[],load:()=>Promise<T>,interval=10000){const client=useQueryClient();const query=useQuery({queryKey,queryFn:load,refetchInterval:interval,retry:1});return {data:query.data??null,loading:query.isLoading,error:query.error instanceof Error?query.error.message:query.error?String(query.error):null,refresh:()=>query.refetch(),setData:(data:T)=>client.setQueryData(queryKey,data)}}
