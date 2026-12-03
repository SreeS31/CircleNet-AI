package com.myaaptha.domain.project;

import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.security.Principal;
import java.util.*;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/** Admin planning ledger. Ideas never execute code or silently mark work complete. */
@RestController @RequestMapping("/api/admin/launch-board")
public class LaunchBoard {
 public record Module(String key,String name,String summary,long version){}
 public record Task(String key,String moduleKey,String title,String originalIdea,String brief,String acceptance,String recommendations,String questions,String status,String owner,String priority,long version,String updatedAt){}
 public record Board(List<Module> modules,List<Task> tasks,boolean aiConfigured,String baselineDate){}
 public record Idea(@NotBlank @Size(max=8000) String idea){}
 @com.fasterxml.jackson.annotation.JsonIgnoreProperties({"key","updatedAt"})
 public record Draft(@NotBlank @Size(max=80) String moduleKey,@NotBlank @Size(max=240) String title,@NotBlank @Size(max=8000) String originalIdea,@NotBlank @Size(max=12000) String brief,@Size(max=12000) String acceptance,@Size(max=12000) String recommendations,@Size(max=8000) String questions,@NotBlank String status,@Size(max=160) String owner,@NotBlank String priority,long version){}
 public record Match(Task task,double score,String reason){}
 public record Proposal(String mode,Draft draft,List<Match> matches,String notice){}
 public record ModuleInput(@NotBlank @Size(max=160) String name,@Size(max=4000) String summary,long version){}
 private final JdbcTemplate db;private final ObjectMapper json;private final LaunchPlanner planner;
 public LaunchBoard(JdbcTemplate db,ObjectMapper json,LaunchPlanner planner){this.db=db;this.json=json;this.planner=planner;}
 private void lock(){db.queryForObject("SELECT id FROM launch_board_lock WHERE id=1 FOR UPDATE",Integer.class);}
 private static ResponseStatusException bad(String message){return new ResponseStatusException(HttpStatus.BAD_REQUEST,message);}
 @GetMapping @Transactional public Board board(){seed();return new Board(modules(),tasks(),planner.configured(),"2026-11-09");}
 private List<Module> modules(){return db.query("SELECT module_key,name,summary,version FROM launch_modules ORDER BY module_key",(r,n)->new Module(r.getString(1),r.getString(2),r.getString(3),r.getLong(4)));}
 private List<Task> tasks(){return db.query("SELECT * FROM launch_tasks ORDER BY updated_at DESC,task_key",(r,n)->new Task(r.getString("task_key"),r.getString("module_key"),r.getString("title"),r.getString("original_idea"),r.getString("brief"),r.getString("acceptance"),r.getString("recommendations"),r.getString("questions"),r.getString("status"),r.getString("owner_label"),r.getString("priority"),r.getLong("version"),r.getString("updated_at")));}
 private Task task(String key){return tasks().stream().filter(t->t.key().equals(key)).findFirst().orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND,"Task not found"));}
 private void seed(){
  lock();if(db.queryForObject("SELECT COUNT(*) FROM launch_modules",Long.class)>0)return;
  try(var input=new ClassPathResource("launch-board-baseline.json").getInputStream()){
   var data=json.readTree(input);for(var module:data.path("modules")){
    String key=module.path("id").asText();db.update("INSERT INTO launch_modules(module_key,name,summary) VALUES(?,?,?)",key,module.path("name").asText(),module.path("summary").asText());
    for(var t:module.path("tasks")){
     String title=t.path("title").asText(),note=t.path("note").asText();
     String brief=title+"\n\n"+note;
     String evidence="Imported historical checklist (2026-11-09); verify current implementation before marking complete.";
     for(var e:t.path("evidence"))evidence+="\n"+e.path("path").asText();
     db.update("INSERT INTO launch_tasks(task_key,module_key,title,original_idea,brief,acceptance,recommendations,questions,status,owner_label,priority) VALUES(?,?,?,?,?,?,?,?,?,?,?)",t.path("id").asText(),key,title,title,brief,evidence,"","Revalidate historical status against current release.","BASELINE_REVIEW",t.path("owner").asText(),"NORMAL");
    }
   }
  }catch(Exception e){throw new IllegalStateException("Launch checklist could not be imported",e);}
 }
 @PostMapping("/analyze") public Proposal analyze(Principal principal,@Valid @RequestBody Idea input){
  planner.throttle(principal.getName());var modules=modules();if(modules.isEmpty())throw bad("Open the launch board before adding an idea");
  var tasks=tasks();var matches=matches(input.idea(),tasks);String exact=normalize(input.idea());
  if(matches.stream().anyMatch(m->normalize(m.task().originalIdea()).equals(exact)||normalize(m.task().title()).equals(exact))){var existing=matches.stream().filter(m->normalize(m.task().originalIdea()).equals(exact)||normalize(m.task().title()).equals(exact)).findFirst().orElseThrow();return new Proposal("DUPLICATE",draft(existing.task()),matches,"This task is already assigned. Open it to review or add a change.");}
  return planner.propose(input.idea(),modules,matches,tasks);
 }
 @PostMapping("/tasks") @Transactional public Task create(Principal principal,@Valid @RequestBody Draft input){
  lock();validate(input);var duplicate=tasks().stream().filter(t->normalize(t.originalIdea()).equals(normalize(input.originalIdea()))||normalize(t.title()).equals(normalize(input.title()))).findFirst();
  if(duplicate.isPresent())throw new ResponseStatusException(HttpStatus.CONFLICT,"This task is already assigned: "+duplicate.get().key()+". Open the existing task instead.");
  String key="T-"+UUID.randomUUID();db.update("INSERT INTO launch_tasks(task_key,module_key,title,original_idea,brief,acceptance,recommendations,questions,status,owner_label,priority,updated_by) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",key,input.moduleKey(),input.title().trim(),input.originalIdea().trim(),input.brief(),safe(input.acceptance()),safe(input.recommendations()),safe(input.questions()),input.status(),safe(input.owner()),input.priority(),Long.parseLong(principal.getName()));var saved=task(key);history(saved,principal);return saved;
 }
 @PutMapping("/tasks/{key}") @Transactional public Task update(Principal principal,@PathVariable String key,@Valid @RequestBody Draft input){
  lock();validate(input);var before=task(key);if(before.version()!=input.version())throw new ResponseStatusException(HttpStatus.CONFLICT,"Task changed. Refresh and review before saving.");
  if(tasks().stream().anyMatch(t->!t.key().equals(key)&&normalize(t.title()).equals(normalize(input.title()))))throw new ResponseStatusException(HttpStatus.CONFLICT,"Another task already uses this title.");
  history(before,principal);db.update("UPDATE launch_tasks SET module_key=?,title=?,brief=?,acceptance=?,recommendations=?,questions=?,status=?,owner_label=?,priority=?,version=version+1,updated_at=CURRENT_TIMESTAMP,updated_by=? WHERE task_key=?",input.moduleKey(),input.title().trim(),input.brief(),safe(input.acceptance()),safe(input.recommendations()),safe(input.questions()),input.status(),safe(input.owner()),input.priority(),Long.parseLong(principal.getName()),key);return task(key);
 }
 @GetMapping("/tasks/{key}/history") public List<Map<String,Object>> history(@PathVariable String key){task(key);return db.query("SELECT snapshot,changed_at FROM launch_task_history WHERE task_key=? ORDER BY id DESC",(r,n)->Map.of("snapshot",snapshot(r.getString(1)),"changedAt",r.getString(2)),key);}
 private Object snapshot(String value){try{return json.readTree(value);}catch(Exception e){throw new IllegalStateException("Change history could not be read",e);}}
 private void history(Task task,Principal actor){try{db.update("INSERT INTO launch_task_history(task_key,snapshot,changed_by) VALUES(?,?,?)",task.key(),json.writeValueAsString(task),Long.parseLong(actor.getName()));}catch(Exception e){throw new IllegalStateException("Change history could not be saved",e);}}
 @PostMapping("/modules") @Transactional public Module addModule(@Valid @RequestBody ModuleInput input){seed();String key="M-"+UUID.randomUUID();if(modules().stream().anyMatch(m->normalize(m.name()).equals(normalize(input.name()))))throw bad("Module already exists");db.update("INSERT INTO launch_modules(module_key,name,summary) VALUES(?,?,?)",key,input.name().trim(),safe(input.summary()));return modules().stream().filter(m->m.key().equals(key)).findFirst().orElseThrow();}
 @PutMapping("/modules/{key}") @Transactional public Module editModule(@PathVariable String key,@Valid @RequestBody ModuleInput input){lock();if(modules().stream().anyMatch(m->!m.key().equals(key)&&normalize(m.name()).equals(normalize(input.name()))))throw bad("Module already exists");int changed=db.update("UPDATE launch_modules SET name=?,summary=?,version=version+1,updated_at=CURRENT_TIMESTAMP WHERE module_key=? AND version=?",input.name().trim(),safe(input.summary()),key,input.version());if(changed!=1)throw new ResponseStatusException(HttpStatus.CONFLICT,"Module changed. Refresh before saving.");return modules().stream().filter(m->m.key().equals(key)).findFirst().orElseThrow();}
 private void validate(Draft d){if(modules().stream().noneMatch(m->m.key().equals(d.moduleKey())))throw bad("Select an existing module");if(!Set.of("BACKLOG","READY","IN_PROGRESS","BLOCKED","DONE","BASELINE_REVIEW").contains(d.status()))throw bad("Invalid status");if(!Set.of("LOW","NORMAL","HIGH","URGENT").contains(d.priority()))throw bad("Invalid priority");if(d.status().equals("DONE")&&safe(d.acceptance()).isBlank())throw bad("Record verification evidence before marking complete");}
 static String normalize(String text){return safe(text).toLowerCase(Locale.ROOT).replaceAll("[^\\p{L}\\p{N}]+"," ").trim();}
 static String safe(String value){return value==null?"":value;}
 static Set<String> tokens(String text){var result=new HashSet<>(Arrays.asList(normalize(text).split("\\s+")));result.removeAll(Set.of("the","a","an","to","in","on","of","for","and","with","please","add","make","our","it","this","should","be","i","want","need","can","is","as"));return result;}
 static List<Match> matches(String idea,List<Task> tasks){var words=tokens(idea);return tasks.stream().map(t->{var other=tokens(t.title()+" "+t.originalIdea());var shared=new HashSet<>(words);shared.retainAll(other);double score=normalize(idea).equals(normalize(t.title()))||normalize(idea).equals(normalize(t.originalIdea()))?1:shared.size()/(double)Math.max(1,Math.min(words.size(),other.size()));return new Match(t,score,score==1?"Same request or matching wording":"Related wording; review whether this is a change to the existing task");}).filter(m->m.score()>=.45).sorted(Comparator.comparingDouble(Match::score).reversed()).limit(5).toList();}
 static Draft draft(Task t){return new Draft(t.moduleKey(),t.title(),t.originalIdea(),t.brief(),t.acceptance(),t.recommendations(),t.questions(),t.status(),t.owner(),t.priority(),t.version());}
}
