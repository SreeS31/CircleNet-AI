'use client';
import {useState} from 'react';

type Module={key:string;name:string;summary:string;version:number};
type Task={key:string;moduleKey:string;title:string;originalIdea:string;brief:string;acceptance:string;recommendations:string;questions:string;status:string;owner:string;priority:string;version:number;updatedAt:string};
const label=(value:string)=>value.toLowerCase().replaceAll('_',' ').replace(/^./,c=>c.toUpperCase());
const statuses=['BACKLOG','READY','IN_PROGRESS','BLOCKED','DONE','BASELINE_REVIEW'];
const lanes=[
 {key:'planned',title:'Planned',description:'Ready, backlog & review',status:'READY',includes:['READY','BACKLOG','BASELINE_REVIEW']},
 {key:'progress',title:'In progress',description:'Work underway',status:'IN_PROGRESS',includes:['IN_PROGRESS']},
 {key:'blocked',title:'Needs input',description:'Resolve a dependency',status:'BLOCKED',includes:['BLOCKED']},
 {key:'done',title:'Done',description:'Recorded completion',status:'DONE',includes:['DONE']},
];

export default function LaunchBoardViews({modules,tasks,allTasks,busy,onEdit,onModuleEdit,onMove}:{modules:Module[];tasks:Task[];allTasks:Task[];busy:boolean;onEdit:(task:Task)=>void;onModuleEdit:(module:Module)=>void;onMove:(task:Task,status:string)=>void}){
 const [view,setView]=useState('board'),[dragged,setDragged]=useState<string>(),[dropTarget,setDropTarget]=useState<string>();
 const moduleName=(task:Task)=>modules.find(m=>m.key===task.moduleKey)?.name||task.moduleKey;
 const complete=allTasks.filter(t=>t.status==='DONE').length;
 function moveControl(task:Task){return <label className="launch-move"><span>Move to</span><select aria-label={`Move ${task.title}`} disabled={busy} value={task.status} onChange={event=>onMove(task,event.target.value)}>{statuses.map(status=><option key={status} value={status}>{label(status)}</option>)}</select></label>;}
 return <section className="launch-workspace" aria-label="Delivery workspace">
  <div className="launch-view-toolbar"><div className="launch-view-tabs" role="group" aria-label="Launch board view"><button aria-pressed={view==='board'} onClick={()=>setView('board')}>Board</button><button aria-pressed={view==='modules'} onClick={()=>setView('modules')}>Module status</button></div><div className="launch-overall"><span><strong>{complete}</strong> / {allTasks.length} complete</span><progress aria-label="Overall task completion" value={complete} max={Math.max(allTasks.length,1)}/></div></div>
  {view==='board'?<><p className="launch-board-help">Drag a card to change status, or use its Move to menu. Select a task to review details.</p><div className="launch-kanban">{lanes.map(lane=>{
   const items=tasks.filter(t=>lane.includes.includes(t.status));
   return <section key={lane.key} aria-label={lane.title+' tasks'} className={`launch-lane lane-${lane.key}${dropTarget===lane.key?' is-drop-target':''}`} onDragOver={event=>{if(!busy){event.preventDefault();setDropTarget(lane.key);}}} onDragLeave={event=>{if(!(event.relatedTarget instanceof Node)||!event.currentTarget.contains(event.relatedTarget))setDropTarget(undefined);}} onDrop={event=>{event.preventDefault();const task=tasks.find(t=>t.key===(event.dataTransfer.getData('text/plain')||dragged));setDragged(undefined);setDropTarget(undefined);if(task&&!busy&&task.status!==lane.status)onMove(task,lane.status);}}>
    <header className="launch-lane-heading"><div><h2>{lane.title}</h2><span>{lane.description}</span></div><strong aria-label={`${items.length} tasks`}>{items.length}</strong></header><div className="launch-lane-body">{items.map(task=><article key={task.key} className={`launch-kanban-card priority-${task.priority.toLowerCase()}`} draggable={!busy} onDragStart={event=>{event.dataTransfer.setData('text/plain',task.key);event.dataTransfer.effectAllowed='move';setDragged(task.key);}} onDragEnd={()=>{setDragged(undefined);setDropTarget(undefined);}}>
      <div className="launch-card-top"><span className="launch-task-id">{task.key}</span><span className={`launch-priority priority-${task.priority.toLowerCase()}`}>{label(task.priority)}</span><button className="launch-card-edit" aria-label={`Edit ${task.title}`} disabled={busy} onClick={()=>onEdit(task)}>Edit</button></div>
      <button className="launch-card-title" disabled={busy} onClick={()=>onEdit(task)}>{task.title}</button><p className="launch-card-module">{moduleName(task)}</p><p className="launch-card-description">{(task.status==='BLOCKED'?task.questions:task.brief)||'Open this task to add its scope and acceptance checks.'}</p>
      <div className="launch-card-meta"><span className={`launch-status status-${task.status.toLowerCase()}`}>{label(task.status)}</span><span title={task.owner||'Unassigned'}>{task.owner||'Unassigned'}</span></div>{task.status==='BLOCKED'&&<button className="launch-dependency" disabled={busy} onClick={()=>onEdit(task)}>View required input →</button>}{task.status==='DONE'&&<span className="launch-evidence-note">✓ Completion evidence recorded</span>}{moveControl(task)}
     </article>)}{!items.length&&<p className="launch-lane-empty">No tasks here</p>}</div>
   </section>;
  })}</div></>:<div className="launch-module-status">{modules.map(module=>{
    const items=tasks.filter(t=>t.moduleKey===module.key),all=allTasks.filter(t=>t.moduleKey===module.key),done=all.filter(t=>t.status==='DONE').length,blocked=all.filter(t=>t.status==='BLOCKED').length,working=all.filter(t=>t.status==='IN_PROGRESS').length;
    return <details key={module.key} className="launch-module-summary"><summary><div className="launch-module-name"><span className="launch-module-id">{module.key}</span><strong>{module.name}</strong></div><div className="launch-module-meter"><progress aria-label={`${module.name} completion`} max={Math.max(all.length,1)} value={done}/><span>{done}/{all.length}</span></div><span className="launch-module-indicators">{working>0&&<span>{working} in progress</span>}{blocked>0&&<span>{blocked} blocked</span>}</span></summary><div className="launch-module-detail"><div className="launch-module-description"><p>{module.summary}</p><button disabled={busy} onClick={()=>onModuleEdit(module)}>Edit module</button></div><div className="launch-status-table-wrap"><table className="launch-status-table"><caption className="launch-sr-only">Tasks in {module.name}</caption><thead><tr><th>Task</th><th>Status</th><th>Owner</th><th>Priority</th><th>Actions</th></tr></thead><tbody>{items.map(task=><tr key={task.key}><td><span className="launch-table-key">{task.key}</span><button disabled={busy} onClick={()=>onEdit(task)}>{task.title}</button></td><td><span className={`launch-status status-${task.status.toLowerCase()}`}>{label(task.status)}</span></td><td>{task.owner||'Unassigned'}</td><td><span className={`launch-priority priority-${task.priority.toLowerCase()}`}>{label(task.priority)}</span></td><td>{moveControl(task)}</td></tr>)}</tbody></table></div></div></details>;
   })}</div>}
 </section>;
}
