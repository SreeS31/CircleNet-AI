package com.myaaptha.domain.project;
import static org.assertj.core.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
@SpringBootTest @AutoConfigureMockMvc class LaunchBoardTest {
 @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired JdbcTemplate db;
 String account(boolean admin)throws Exception{
  String name="board-"+UUID.randomUUID();String body=json.writeValueAsString(Map.of("username",name,"password","BoardSecret12345","phoneNumber","+1774"+String.format("%010d",Math.abs(UUID.randomUUID().getLeastSignificantBits()%10000000000L))));
  mvc.perform(post("/api/users").contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isOk());if(admin)db.update("UPDATE users SET role='ADMIN' WHERE username=?",name);
  var result=mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("identifier",name,"password","BoardSecret12345")))).andExpect(status().isOk()).andReturn();return "Bearer "+json.readTree(result.getResponse().getContentAsString()).path("accessToken").asText();
 }
 @Test void importedChecklistIsAdminOnlyAndIdeasHaveDuplicateMergeAndConflictProtection()throws Exception{
  String user=account(false),admin=account(true),base="/api/admin/launch-board";
  for(String path:List.of(base,base+"/tasks/M01.1/history"))mvc.perform(get(path).header("Authorization",user)).andExpect(status().isForbidden());
  for(String path:List.of(base+"/analyze",base+"/tasks",base+"/modules"))mvc.perform(post(path).header("Authorization",user).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isForbidden());
  var response=mvc.perform(get(base).header("Authorization",admin)).andExpect(status().isOk()).andReturn();var board=json.readTree(response.getResponse().getContentAsString());assertThat(board.path("modules").size()).isGreaterThanOrEqualTo(18);assertThat(board.path("tasks").size()).isGreaterThanOrEqualTo(90);assertThat(board.path("tasks").get(0).path("status").asText()).isEqualTo("BASELINE_REVIEW");
  String idea="Relationship family graph export with accessible print controls "+UUID.randomUUID();
  var proposal=mvc.perform(post(base+"/analyze").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("idea",idea)))).andExpect(status().isOk()).andExpect(jsonPath("$.mode").value("RULES")).andReturn();
  var draft=json.readTree(proposal.getResponse().getContentAsString()).path("draft");assertThat(draft.path("originalIdea").asText()).isEqualTo(idea);
  var created=mvc.perform(post(base+"/tasks").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(draft.toString())).andExpect(status().isOk()).andReturn();var task=json.readTree(created.getResponse().getContentAsString());String key=task.path("key").asText();
  mvc.perform(post(base+"/tasks").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(draft.toString())).andExpect(status().isConflict());
  mvc.perform(post(base+"/analyze").header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("idea",idea)))).andExpect(status().isOk()).andExpect(jsonPath("$.mode").value("DUPLICATE")).andExpect(jsonPath("$.matches[0].task.key").value(key));
  var update=(com.fasterxml.jackson.databind.node.ObjectNode)task;update.put("brief","Additional export scope reviewed by admin");
  mvc.perform(put(base+"/tasks/"+key).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(update.toString())).andExpect(status().isOk()).andExpect(jsonPath("$.version").value(2)).andExpect(jsonPath("$.originalIdea").value(idea));
  mvc.perform(put(base+"/tasks/"+key).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(update.toString())).andExpect(status().isConflict());
  mvc.perform(get(base+"/tasks/"+key+"/history").header("Authorization",admin)).andExpect(status().isOk()).andExpect(jsonPath("$[0].snapshot.originalIdea").value(idea));
  update.put("version",2);update.put("moduleKey","missing");mvc.perform(put(base+"/tasks/"+key).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(update.toString())).andExpect(status().isBadRequest());
 }
 @Test void similarWordsAreSuggestionsNotAutomaticMerges(){
  var task=new LaunchBoard.Task("T1","M1","Family relationship tree","Family tree","","","","","BACKLOG","","NORMAL",1,"");var matches=LaunchBoard.matches("Family relationship tree with export",List.of(task));assertThat(matches).hasSize(1);assertThat(matches.getFirst().reason()).contains("wording");
 }
 @Test void moduleEditingPreservesAssignmentsAndRejectsStaleWrites()throws Exception{
  String admin=account(true),base="/api/admin/launch-board/modules",name="Accessibility "+UUID.randomUUID();
  var created=mvc.perform(post(base).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("name",name,"summary","Inclusive navigation","version",0)))).andExpect(status().isOk()).andReturn();var module=json.readTree(created.getResponse().getContentAsString());
  String path=base+"/"+module.path("key").asText(),body=json.writeValueAsString(Map.of("name",name,"summary","Readable and keyboard-accessible controls","version",1));
  mvc.perform(put(path).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isOk()).andExpect(jsonPath("$.version").value(2));
  mvc.perform(put(path).header("Authorization",admin).contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isConflict());
 }
}
