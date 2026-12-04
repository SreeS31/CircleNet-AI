package com.myaaptha.domain.auth;
import static org.assertj.core.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Instant;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
@SpringBootTest(properties={"ADMIN_MFA_ENCRYPTION_KEY=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","security.admin-mfa.required=true"}) @AutoConfigureMockMvc
class AdministratorAccessTest {
 static final String KEY="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",PASSWORD="AdminTestSecret12345";
 @Autowired MockMvc mvc;@Autowired ObjectMapper json;@Autowired JdbcTemplate db;@MockitoBean PhoneVerificationService phone;
 record Account(long id,String name,String email,String token){}
 Account account(boolean admin)throws Exception{
  String name="access-"+UUID.randomUUID(),email=name+"@example.org";
  mvc.perform(post("/api/users").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("username",name,"email",email,"password",PASSWORD,"phoneNumber","+1774"+String.format("%010d",Math.abs(UUID.randomUUID().getLeastSignificantBits()%10000000000L)))))).andExpect(status().isOk());
  long id=db.queryForObject("SELECT id FROM users WHERE username=?",Long.class,name);String otp=null;
  if(admin){byte[] secret=new byte[20];Arrays.fill(secret,(byte)7);db.update("UPDATE users SET role='ADMIN',phone_verified=TRUE WHERE id=?",id);db.update("INSERT INTO admin_mfa(user_id,encrypted_secret,last_counter) VALUES(?,?,-1)",id,AdminMfaService.encrypt(secret,KEY,id));otp=AdminMfaService.totp(secret,Instant.now().getEpochSecond()/30);}
  var payload=new HashMap<String,Object>(Map.of("identifier",name,"password",PASSWORD));if(otp!=null)payload.put("otpCode",otp);
  var response=mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(payload))).andExpect(status().isOk()).andReturn();return new Account(id,name,email,"Bearer "+json.readTree(response.getResponse().getContentAsString()).path("accessToken").asText());
 }
 @Test void invitationsRequireAnAdminAndPromotionRequiresVerifiedPhoneConfirmedMfaAndFreshLogin()throws Exception{
  var admin=account(true);var target=account(false);var other=account(false);String base="/api/account/admin-enrollment";
  mvc.perform(post("/api/admin/access/invite").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("account",other.email())))).andExpect(status().isForbidden());
  mvc.perform(post("/api/admin/access/invite").header("Authorization",admin.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("account",target.email())))).andExpect(status().isOk());
  mvc.perform(get(base).header("Authorization",target.token())).andExpect(status().isOk()).andExpect(jsonPath("$.invited").value(true)).andExpect(jsonPath("$.phoneVerified").value(false));
  mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isForbidden());
  when(phone.verify(anyString(),eq("123456"))).thenReturn(true);
  mvc.perform(post("/api/account/phone/verify").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{\"code\":\"123456\"}")).andExpect(status().isOk());
  mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isOk()).andExpect(header().string("Cache-Control","no-store")).andExpect(jsonPath("$.secret").isNotEmpty());
  var secret=AdminMfaService.decrypt(db.queryForObject("SELECT encrypted_secret FROM administrator_invitations WHERE user_id=?",String.class,target.id()),KEY,target.id());String otp=AdminMfaService.totp(secret,Instant.now().getEpochSecond()/30),wrong=otp.equals("000000")?"000001":"000000";
  mvc.perform(post(base+"/complete").header("Authorization",other.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("code",otp)))).andExpect(status().isForbidden());
  mvc.perform(post(base+"/complete").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("code",wrong)))).andExpect(status().isBadRequest());assertThat(db.queryForObject("SELECT failed_attempts FROM administrator_invitations WHERE user_id=?",Integer.class,target.id())).isEqualTo(1);
  mvc.perform(post(base+"/complete").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("code",otp)))).andExpect(status().isOk());
  assertThat(db.queryForObject("SELECT role FROM users WHERE id=?",String.class,target.id())).isEqualTo("ADMIN");assertThat(db.queryForObject("SELECT COUNT(*) FROM auth_tokens WHERE user_id=?",Long.class,target.id())).isZero();
  mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("identifier",target.name(),"password",PASSWORD)))).andExpect(status().isUnauthorized());
  mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("identifier",target.name(),"password",PASSWORD,"otpCode",otp)))).andExpect(status().isOk());
 }
 @Test void failedPhoneProofCannotPromoteOrVerifyAnAccount()throws Exception{
  var target=account(false);when(phone.verify(anyString(),anyString())).thenReturn(false);
  mvc.perform(post("/api/account/phone/verify").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{\"code\":\"123456\"}")).andExpect(status().isServiceUnavailable());assertThat(db.queryForObject("SELECT phone_verified FROM users WHERE id=?",Boolean.class,target.id())).isFalse();
 }
 @Test void fiveWrongAuthenticatorCodesCannotBeResetByStartingAgain()throws Exception{
  var admin=account(true);var target=account(false);db.update("UPDATE users SET phone_verified=TRUE WHERE id=?",target.id());String base="/api/account/admin-enrollment";
  mvc.perform(post("/api/admin/access/invite").header("Authorization",admin.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("account",target.name())))).andExpect(status().isOk());
  mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isOk());
  var secret=AdminMfaService.decrypt(db.queryForObject("SELECT encrypted_secret FROM administrator_invitations WHERE user_id=?",String.class,target.id()),KEY,target.id());long counter=Instant.now().getEpochSecond()/30;String wrong="000000";for(int candidate=0;candidate<10;candidate++){String code=String.format("%06d",candidate);boolean match=false;for(long step=counter-1;step<=counter+1;step++)if(AdminMfaService.totp(secret,step).equals(code))match=true;if(!match){wrong=code;break;}}
  for(int i=0;i<5;i++)mvc.perform(post(base+"/complete").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("code",wrong)))).andExpect(status().isBadRequest());
  mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isTooManyRequests());assertThat(db.queryForObject("SELECT role FROM users WHERE id=?",String.class,target.id())).isEqualTo("USER");
 }

 @Test void onlyOperatorAuthorizedOwnerCanUseConfirmedMfaWithoutClaimingPhoneVerification()throws Exception{
  var admin=account(true);var target=account(false);var other=account(false);String base="/api/account/admin-enrollment";
  mvc.perform(post("/api/admin/access/invite").header("Authorization",admin.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("account",target.email())))).andExpect(status().isOk());
  mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{\"owner\":true}")).andExpect(status().isForbidden());
  db.update("INSERT INTO owner_administrator_authorization(singleton,user_id,reason) VALUES(1,?,?)",target.id(),"Explicit owner authorization in test");
  try{
   mvc.perform(get(base).header("Authorization",target.token())).andExpect(jsonPath("$.owner").value(false));
   mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isForbidden());
   db.update("INSERT INTO administrator_access_events(target_id,action) VALUES(?,'OWNER_AUTHORIZED')",target.id());
   mvc.perform(get(base).header("Authorization",target.token())).andExpect(status().isOk()).andExpect(jsonPath("$.owner").value(true)).andExpect(jsonPath("$.phoneVerified").value(false)).andExpect(jsonPath("$.admin").value(false));
   db.update("UPDATE administrator_invitations SET expires_at=? WHERE user_id=?",java.sql.Timestamp.from(Instant.now().minusSeconds(60)),target.id());
   mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isForbidden());
   db.update("UPDATE administrator_invitations SET expires_at=? WHERE user_id=?",java.sql.Timestamp.from(Instant.now().plusSeconds(3600)),target.id());
   mvc.perform(post(base+"/start").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isOk()).andExpect(header().string("Cache-Control","no-store"));
   assertThat(db.queryForObject("SELECT role FROM users WHERE id=?",String.class,target.id())).isEqualTo("USER");
   var secret=AdminMfaService.decrypt(db.queryForObject("SELECT encrypted_secret FROM administrator_invitations WHERE user_id=?",String.class,target.id()),KEY,target.id());String otp=AdminMfaService.totp(secret,Instant.now().getEpochSecond()/30);
   mvc.perform(post(base+"/complete").header("Authorization",other.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("code",otp)))).andExpect(status().isForbidden());
   mvc.perform(post(base+"/complete").header("Authorization",target.token()).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("code",otp)))).andExpect(status().isOk());
   assertThat(db.queryForObject("SELECT role FROM users WHERE id=?",String.class,target.id())).isEqualTo("ADMIN");assertThat(db.queryForObject("SELECT phone_verified FROM users WHERE id=?",Boolean.class,target.id())).isFalse();assertThat(db.queryForObject("SELECT COUNT(*) FROM auth_tokens WHERE user_id=?",Long.class,target.id())).isZero();assertThat(db.queryForObject("SELECT COUNT(*) FROM administrator_access_events WHERE target_id=? AND action='OWNER_ENROLLED'",Long.class,target.id())).isEqualTo(1);
   mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("identifier",target.email(),"password",PASSWORD)))).andExpect(status().isUnauthorized());
   var response=mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("identifier",target.email(),"password",PASSWORD,"otpCode",otp)))).andExpect(status().isOk()).andReturn();String token="Bearer "+json.readTree(response.getResponse().getContentAsString()).path("accessToken").asText();
   mvc.perform(get("/api/admin/launch-board").header("Authorization",token)).andExpect(status().isOk());
   mvc.perform(post("/api/admin/access/invite").header("Authorization",token).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("account",other.email(),"owner",true)))).andExpect(status().isBadRequest());
   mvc.perform(post("/api/admin/access/invite").header("Authorization",token).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(Map.of("account",other.email())))).andExpect(status().isOk());
   mvc.perform(get(base).header("Authorization",other.token())).andExpect(jsonPath("$.owner").value(false));mvc.perform(post(base+"/start").header("Authorization",other.token()).contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isForbidden());
  }finally{db.update("DELETE FROM owner_administrator_authorization WHERE user_id=?",target.id());}
 }
}
