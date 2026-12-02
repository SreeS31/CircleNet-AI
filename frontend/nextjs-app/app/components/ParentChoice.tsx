'use client';
import {useCallback,useEffect,useState} from 'react';
import {fetchRelationshipParentOptions,type NetworkPerson} from '../lib/api';
export function useParentChoice(active:boolean,parentId?:number,initial='',revision?:unknown){
 const [options,setOptions]=useState<NetworkPerson[]>([]),[value,setValue]=useState(initial),[loading,setLoading]=useState(false),[error,setError]=useState(''),[attempt,setAttempt]=useState(0);
 useEffect(()=>{let valid=true;setValue(initial);setError('');setOptions([]);if(!active){setLoading(false);return;}setLoading(true);
  fetchRelationshipParentOptions(parentId).then(rows=>{if(valid)setOptions(rows);}).catch(e=>{if(valid)setError((e as Error).message);}).finally(()=>{if(valid)setLoading(false);});return()=>{valid=false;};
 },[active,parentId,initial,revision,attempt]);
 const retry=useCallback(()=>setAttempt(n=>n+1),[]);
 const ready=!active||(!loading&&!error&&(options.length<2||value==='unknown'||options.some(person=>String(person.id)===value)));
 const payload=active&&options.length>1&&value?(value==='unknown'?{otherParentUnknown:true}:{coParentUserId:Number(value)}):{};
 return {options,value,setValue,loading,error,retry,ready,payload,active};
}
export default function ParentChoice({choice}:{choice:ReturnType<typeof useParentChoice>}){
 if(!choice.active)return null;
 if(choice.loading)return <p className="parent-choice-status" role="status">Checking parent links…</p>;
 if(choice.error)return <div role="alert" className="parent-choice-status">Parent choices could not be loaded. <button type="button" onClick={choice.retry}>Retry</button></div>;
 if(choice.options.length<2)return null;
 return <label className="parent-choice-field"><span>Other parent</span><select aria-label="Other parent" required value={choice.value} onChange={event=>choice.setValue(event.target.value)}><option value="" disabled>Choose the child other parent</option>{choice.options.map(person=><option key={person.id} value={person.id}>{person.displayName}</option>)}<option value="unknown">Parent not specified</option></select></label>;
}
