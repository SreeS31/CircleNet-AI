package com.myaaptha.domain.auth;

import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.security.Principal;
import java.security.SecureRandom;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/** Invitations bind to an account. Ordinary invitations require phone proof; an operator-authorized owner still must confirm MFA. */
@RestController
public class AdministratorAccess {
 public record Invite(@NotBlank @Size(max=254) String account){}
 public record Confirm(@NotBlank @Pattern(regexp="[0-9]{6}") String code){}
 public record PhoneConfirm(@NotBlank @Pattern(regexp="[0-9]{4,10}") String code){}
 public record Status(boolean invited,boolean phoneVerified,boolean admin,String username,boolean owner){}
 public record Enrollment(String secret,String account,String issuer){}
 public record Member(long userId,String username,String email,String role,boolean phoneVerified,String invitationStatus,String expiresAt){}
 private record User(long id,String username,String email,String role,boolean verified,String state,String identity){}
 private record Pending(String status,Instant expires,String secret,Instant started,int attempts){}
 private final JdbcTemplate db;private final String key;private final PhoneVerificationService phone;
 public AdministratorAccess(JdbcTemplate db,@Value("${ADMIN_MFA_ENCRYPTION_KEY:}") String key,PhoneVerificationService phone){this.db=db;this.key=key;this.phone=phone;}
 private User user(long id){return db.query("SELECT id,username,email,role,phone_verified,account_status,identity_type FROM users WHERE id=?",(r,n)->new User(r.getLong(1),r.getString(2),r.getString(3),r.getString(4),r.getBoolean(5),r.getString(6),r.getString(7)),id).stream().findFirst().orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND,"Account not found"));}
 private long id(Principal p){return Long.parseLong(p.getName());}
 private Pending pending(long id){return db.query("SELECT status,expires_at,encrypted_secret,started_at,failed_attempts FROM administrator_invitations WHERE user_id=?",(r,n)->new Pending(r.getString(1),r.getTimestamp(2).toInstant(),r.getString(3),r.getTimestamp(4)==null?null:r.getTimestamp(4).toInstant(),r.getInt(5)),id).stream().findFirst().orElse(null);}
 private boolean owner(long id){return db.queryForObject("SELECT COUNT(*) FROM owner_administrator_authorization o WHERE o.singleton=1 AND o.user_id=? AND EXISTS(SELECT 1 FROM administrator_access_events e WHERE e.target_id=o.user_id AND e.action='OWNER_AUTHORIZED')",Long.class,id)==1;}
 private void lock(long id){db.queryForObject("SELECT id FROM users WHERE id=? FOR UPDATE",Long.class,id);}
 private static ResponseStatusException bad(String text){return new ResponseStatusException(HttpStatus.BAD_REQUEST,text);}
 private void event(Long actor,long target,String action){db.update("INSERT INTO administrator_access_events(actor_id,target_id,action) VALUES(?,?,?)",actor,target,action);}
 @GetMapping("/api/account/phone") public ResponseEntity<Map<String,Object>> phone(Principal principal){long id=id(principal);return noStore(Map.of("phone",db.queryForObject("SELECT phone_number FROM users WHERE id=?",String.class,id),"verified",user(id).verified(),"configured",phone.configured()));}
 @PostMapping("/api/account/phone/verify") @Transactional public ResponseEntity<Map<String,Boolean>> verifyPhone(Principal principal,@Valid @RequestBody PhoneConfirm input){long id=id(principal);String number=db.queryForObject("SELECT phone_number FROM users WHERE id=?",String.class,id);if(!phone.verify(number,input.code()))throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Phone verification provider is not configured");db.update("UPDATE users SET phone_verified=TRUE WHERE id=? AND phone_number=?",id,number);return noStore(Map.of("verified",true));}
 @GetMapping("/api/admin/access") public List<Member> members(){return db.query("SELECT u.id,u.username,u.email,u.role,u.phone_verified,i.status,i.expires_at FROM users u LEFT JOIN administrator_invitations i ON i.user_id=u.id WHERE u.role='ADMIN' OR i.user_id IS NOT NULL ORDER BY u.username",(r,n)->new Member(r.getLong(1),r.getString(2),r.getString(3),r.getString(4),r.getBoolean(5),r.getString(6),r.getString(7)));}
 @PostMapping("/api/admin/access/invite") @Transactional public Member invite(Principal principal,@Valid @RequestBody Invite input){
  var ids=db.queryForList("SELECT id FROM users WHERE lower(username)=lower(?) OR lower(email)=lower(?)",Long.class,input.account().trim(),input.account().trim());if(ids.size()!=1)throw bad("Enter the exact username or email of one existing account");long target=ids.getFirst();lock(target);var u=user(target);if(!"ACTIVE".equals(u.state())||"MANAGED".equals(u.identity()))throw bad("An active registered account is required");if("ADMIN".equals(u.role()))throw bad("This account is already an administrator");
  var existing=pending(target);if(existing!=null&&"PENDING".equals(existing.status())&&existing.expires().isAfter(Instant.now()))throw new ResponseStatusException(HttpStatus.CONFLICT,"An invitation is already pending for this account");
  if(existing==null)db.update("INSERT INTO administrator_invitations(user_id,approved_by,reason,expires_at) VALUES(?,?,?,?)",target,id(principal),"Administrator invitation",Timestamp.from(Instant.now().plusSeconds(604800)));
  else db.update("UPDATE administrator_invitations SET approved_by=?,reason='Administrator invitation',status='PENDING',expires_at=?,encrypted_secret=NULL,started_at=NULL,failed_attempts=0,updated_at=CURRENT_TIMESTAMP WHERE user_id=?",id(principal),Timestamp.from(Instant.now().plusSeconds(604800)),target);
  event(id(principal),target,"INVITED");return members().stream().filter(m->m.userId()==target).findFirst().orElseThrow();
 }
 @PostMapping("/api/admin/access/{userId}/revoke") @Transactional public void revoke(Principal principal,@PathVariable long userId){lock(userId);if("ADMIN".equals(user(userId).role()))throw bad("This action only cancels pending invitations; it does not remove administrators");db.update("UPDATE administrator_invitations SET status='REVOKED',encrypted_secret=NULL,updated_at=CURRENT_TIMESTAMP WHERE user_id=?",userId);event(id(principal),userId,"INVITATION_REVOKED");}
 @GetMapping("/api/account/admin-enrollment") public ResponseEntity<Status> status(Principal principal){long id=id(principal);var u=user(id);var p=pending(id);return noStore(new Status(p!=null&&"PENDING".equals(p.status())&&p.expires().isAfter(Instant.now()),u.verified(),"ADMIN".equals(u.role()),u.username(),owner(id)));}
 private Pending eligible(long id){var u=user(id);if(!u.verified()&&!owner(id))throw new ResponseStatusException(HttpStatus.FORBIDDEN,"Verify your phone before administrator enrollment");if(!"ACTIVE".equals(u.state())||"MANAGED".equals(u.identity()))throw new ResponseStatusException(HttpStatus.FORBIDDEN,"Active registered account required");var p=pending(id);if(p==null||!"PENDING".equals(p.status())||!p.expires().isAfter(Instant.now()))throw new ResponseStatusException(HttpStatus.FORBIDDEN,"A current administrator invitation is required");return p;}
 @PostMapping("/api/account/admin-enrollment/start") @Transactional public ResponseEntity<Enrollment> start(Principal principal){
  long id=id(principal);lock(id);var p=eligible(id);if(key==null||key.isBlank())throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Administrator MFA key is not configured");
  boolean fresh=p.started()!=null&&p.started().plusSeconds(900).isAfter(Instant.now());if(fresh&&p.attempts()>=5)throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"Too many attempts. Wait 15 minutes before restarting enrollment");
  byte[] secret;if(fresh&&p.secret()!=null)secret=AdminMfaService.decrypt(p.secret(),key,id);else{secret=new byte[20];new SecureRandom().nextBytes(secret);db.update("UPDATE administrator_invitations SET encrypted_secret=?,started_at=CURRENT_TIMESTAMP,failed_attempts=0 WHERE user_id=?",AdminMfaService.encrypt(secret,key,id),id);}
  return noStore(new Enrollment(AdminMfaService.base32(secret),user(id).username(),"MyAaptha"));
 }
 @PostMapping("/api/account/admin-enrollment/complete") @Transactional public ResponseEntity<Map<String,String>> complete(Principal principal,@Valid @RequestBody Confirm input){
  long id=id(principal);lock(id);var p=eligible(id);if(p.started()==null||p.secret()==null||p.started().plusSeconds(900).isBefore(Instant.now()))throw bad("Restart authenticator setup; this enrollment has expired");if(p.attempts()>=5)throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"Too many attempts. Wait 15 minutes before restarting enrollment");
  var secret=AdminMfaService.decrypt(p.secret(),key,id);long counter=Instant.now().getEpochSecond()/30;boolean valid=false;for(long step=counter-1;step<=counter+1;step++)if(java.security.MessageDigest.isEqual(AdminMfaService.totp(secret,step).getBytes(java.nio.charset.StandardCharsets.US_ASCII),input.code().getBytes(java.nio.charset.StandardCharsets.US_ASCII)))valid=true;
  if(!valid){db.update("UPDATE administrator_invitations SET failed_attempts=failed_attempts+1 WHERE user_id=?",id);return ResponseEntity.badRequest().cacheControl(CacheControl.noStore()).body(Map.of("message","Invalid authenticator code"));}
  if(db.queryForObject("SELECT COUNT(*) FROM admin_mfa WHERE user_id=?",Long.class,id)==0)db.update("INSERT INTO admin_mfa(user_id,encrypted_secret,last_counter) VALUES(?,?,-1)",id,p.secret());else db.update("UPDATE admin_mfa SET encrypted_secret=?,last_counter=-1 WHERE user_id=?",p.secret(),id);
  db.update("UPDATE users SET role='ADMIN' WHERE id=?",id);db.update("UPDATE administrator_invitations SET status='ENROLLED',encrypted_secret=NULL,updated_at=CURRENT_TIMESTAMP WHERE user_id=?",id);db.update("DELETE FROM auth_tokens WHERE user_id=?",id);event(id,id,owner(id)?"OWNER_ENROLLED":"ENROLLED");return noStore(Map.of("message","Administrator enrollment complete. Sign in again with your authenticator code."));
 }
 private static <T> ResponseEntity<T> noStore(T value){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(value);}
}
