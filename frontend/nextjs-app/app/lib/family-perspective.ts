import type {FamilyPerson,FamilyTopology} from './family-layout';
/** Display-only kinship. Co-parenthood is not used as evidence of marriage. */
export function familyPerspective(topology:FamilyTopology,people:FamilyPerson[],reference:number){
 const labels=new Map<number,string>(),gender=new Map<number,string>(),links=new Map<number,{id:number;step:string}[]>();
 for(const p of people){let g=(p.gender||'').toLowerCase();if(!g||g==='unspecified'){const role=(p.relationship?.type||'').toLowerCase();g=['father','brother','husband','son','grandfather'].includes(role)?'male':['mother','sister','wife','daughter','grandmother'].includes(role)?'female':'';}gender.set(p.id,g);}
 const link=(a:number,b:number,step:string)=>{if(a!==b&&topology.known.has(a)&&topology.known.has(b)){const list=links.get(a)||[];list.push({id:b,step});links.set(a,list);}};
 for(const [child,parents] of topology.parents)for(const parent of parents){link(child,parent,'U');link(parent,child,'D');}
 for(const edge of topology.ancestry){link(edge.target,edge.source,'UU');link(edge.source,edge.target,'DD');}
 for(const [a,partners] of topology.partners)for(const b of partners)link(a,b,topology.explicitPartners.has([a,b].sort((x,y)=>x-y).join(':'))?'S':'C');
 for(const pair of topology.siblings){link(pair.anchor,pair.person,'B');link(pair.person,pair.anchor,'B');}
 const choose=(id:number,m:string,f:string,n:string)=>gender.get(id)==='male'?m:gender.get(id)==='female'?f:n;
 const name=(id:number,path:string):string=>{
  if(!path)return people.find(p=>p.id===id)?.self?'You':'Selected person';
  if(path==='C')return 'Co-parent';
  if(path==='U')return choose(id,'Father','Mother','Parent');if(path==='D')return choose(id,'Son','Daughter','Child');if(path==='S')return choose(id,'Husband','Wife','Spouse');
  if(path==='B'||path==='UD')return choose(id,'Brother','Sister','Sibling');
  if(/^U{2,}$/.test(path))return 'Great-'.repeat(Math.max(0,path.length-2))+choose(id,'Grandfather','Grandmother','Grandparent');
  if(/^D{2,}$/.test(path))return 'Great-'.repeat(Math.max(0,path.length-2))+choose(id,'Grandson','Granddaughter','Grandchild');
  if(['UB','UUD'].includes(path))return choose(id,'Uncle','Aunt','Parent’s sibling');
  if(['BD','UDD'].includes(path))return choose(id,'Nephew','Niece','Sibling’s child');
  if(['UBD','UUDD'].includes(path))return 'Cousin';
  if(path==='SU')return choose(id,'Father-in-law','Mother-in-law','Parent-in-law');
  if(path==='DS')return choose(id,'Son-in-law','Daughter-in-law','Child’s spouse');
  if(['BS','SB','UDS','SUD'].includes(path))return choose(id,'Brother-in-law','Sister-in-law','Sibling-in-law');
  if(path==='US')return 'Parent’s spouse';if(path==='SD')return 'Spouse’s child';if(path==='DB')return 'Child’s sibling';if(path==='CU')return 'Co-parent’s parent';if(path==='CD')return 'Co-parent’s child';
  if(path==='SUU')return choose(id,'Grandfather-in-law','Grandmother-in-law','Grandparent-in-law');
  return 'Extended family';
 };
 const seen=new Set([reference]),queue=[{id:reference,path:''}];for(let i=0;i<queue.length;i++){const item=queue[i];labels.set(item.id,name(item.id,item.path));for(const next of links.get(item.id)||[])if(!seen.has(next.id)){seen.add(next.id);queue.push({id:next.id,path:item.path+next.step});}}
 for(const person of people)if(!labels.has(person.id))labels.set(person.id,'Connection');return labels;
}
