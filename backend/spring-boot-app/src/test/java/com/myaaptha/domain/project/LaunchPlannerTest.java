package com.myaaptha.domain.project;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.http.*;
import java.util.*;
import org.junit.jupiter.api.Test;
class LaunchPlannerTest {
 final ObjectMapper json=new ObjectMapper();
 final List<LaunchBoard.Module> modules=List.of(new LaunchBoard.Module("family","Relationships","Family tree",1));
 final LaunchBoard.Task task=new LaunchBoard.Task("T1","family","Family tree export","Export family tree","Export saved family relationships","","","","BACKLOG","","NORMAL",1,"");
 @Test void unconfiguredPlannerNeverClaimsAiResearchOrChangesTheOriginalRequest(){var http=mock(HttpClient.class);var p=new LaunchPlanner(json,"","model",http).propose("Let me print my family",modules,List.of(),List.of(task));assertThat(p.mode()).isEqualTo("RULES");assertThat(p.draft().originalIdea()).isEqualTo("Let me print my family");assertThat(p.notice()).contains("not configured");verifyNoInteractions(http);}
 @Test @SuppressWarnings("unchecked") void semanticMatchIsAdvisoryAndUnknownProviderModuleFallsBackWithoutLosingIdea()throws Exception{
  var http=mock(HttpClient.class);HttpResponse<String> response=mock(HttpResponse.class);when(http.send(any(HttpRequest.class),any(HttpResponse.BodyHandler.class))).thenReturn(response);when(response.statusCode()).thenReturn(200);
  var answer=new HashMap<String,String>(Map.of("moduleKey","family","title","Accessible tree printing","brief","Provide readable tree printing","acceptance","Verify print output","recommendations","Consider printable labels","questions","Confirm output format","existingTaskKey","T1","relationship","DUPLICATE"));
  when(response.body()).thenReturn(envelope(answer));var planner=new LaunchPlanner(json,"test-key","model",http);var p=planner.propose("Print my ancestors",modules,List.of(),List.of(task));assertThat(p.mode()).isEqualTo("AI_MATCH");assertThat(p.matches().getFirst().task().key()).isEqualTo("T1");assertThat(p.draft().originalIdea()).isEqualTo("Print my ancestors");
  answer.put("moduleKey","invented");when(response.body()).thenReturn(envelope(answer));var fallback=planner.propose("Keep this original idea",modules,List.of(),List.of(task));assertThat(fallback.mode()).isEqualTo("RULES");assertThat(fallback.draft().originalIdea()).isEqualTo("Keep this original idea");
 }
 String envelope(Map<String,String> value)throws Exception{return json.writeValueAsString(Map.of("status","completed","output",List.of(Map.of("content",List.of(Map.of("type","output_text","text",json.writeValueAsString(value)))))));}
}
