import { AlertTriangle, RefreshCw } from 'lucide-react';
import { CheckCircle2 } from 'lucide-react';
export function Skeleton({className=''}:{className?:string}){return <div className={`skeleton ${className}`} aria-label="Loading"/>}
export function EmptyState({title,detail='There is nothing to show here yet.'}:{title:string;detail?:string}){return <div className="empty-state"><span className="empty-mark">—</span><strong>{title}</strong><span>{detail}</span></div>}
export function ErrorState({message,onRetry}:{message:string;onRetry:()=>void}){return <div className="error-state"><AlertTriangle size={18}/><span>{message}</span><button className="button quiet" onClick={onRetry}><RefreshCw size={14}/> Retry</button></div>}
export function Toast({message,error=false}:{message:string;error?:boolean}){return <div className={`toast ${error?'toast-error':''}`} role="status"><CheckCircle2 size={16}/>{message}</div>}
